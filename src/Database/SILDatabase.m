#import "SILDatabase.h"
#import <sqlite3.h>

@interface SILDatabase ()
@property (assign, nonatomic) sqlite3 *db;
@property (strong, nonatomic) dispatch_queue_t dbQueue;
@end

@implementation SILDatabase

+ (instancetype)sharedDatabase {
    static SILDatabase *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SILDatabase alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _dbQueue = dispatch_queue_create("com.silhouette.database", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

- (void)dealloc {
    if (_db) {
        sqlite3_close(_db);
        _db = NULL;
    }
}

- (BOOL)openAtPath:(NSString *)dbPath {
    __block BOOL ok = NO;
    dispatch_sync(self.dbQueue, ^{
        if (self.db) {
            ok = YES;
            return;
        }
        NSString *dir = [dbPath stringByDeletingLastPathComponent];
        [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];

        if (sqlite3_open(dbPath.UTF8String, &self->_db) != SQLITE_OK) {
            self->_db = NULL;
            return;
        }
        [self execSQL:@"PRAGMA journal_mode=WAL;"];
        [self execSQL:@"PRAGMA synchronous=NORMAL;"];
        [self execSQL:@"PRAGMA foreign_keys=ON;"];
        ok = [self createSchema];
    });
    return ok;
}

- (BOOL)execSQL:(NSString *)sql {
    char *err = NULL;
    int rc = sqlite3_exec(self.db, sql.UTF8String, NULL, NULL, &err);
    if (err) {
        sqlite3_free(err);
    }
    return (rc == SQLITE_OK);
}

- (BOOL)createSchema {
    NSString *schema =
        @"CREATE TABLE IF NOT EXISTS tracks ("
        @"  id INTEGER PRIMARY KEY AUTOINCREMENT,"
        @"  file_path TEXT UNIQUE NOT NULL,"
        @"  file_size INTEGER DEFAULT 0,"
        @"  file_mtime REAL DEFAULT 0,"
        @"  codec TEXT DEFAULT 'FLAC',"
        @"  title TEXT,"
        @"  artist TEXT,"
        @"  album_artist TEXT,"
        @"  album TEXT,"
        @"  genre TEXT,"
        @"  track_number INTEGER DEFAULT 0,"
        @"  disc_number INTEGER DEFAULT 1,"
        @"  year INTEGER DEFAULT 0,"
        @"  rating INTEGER DEFAULT 0,"
        @"  duration REAL DEFAULT 0,"
        @"  sample_rate INTEGER DEFAULT 44100,"
        @"  bits_per_sample INTEGER DEFAULT 16,"
        @"  channels INTEGER DEFAULT 2,"
        @"  artwork_hash TEXT,"
        @"  play_count INTEGER DEFAULT 0,"
        @"  last_played REAL DEFAULT 0"
        @");"
        @"CREATE INDEX IF NOT EXISTS idx_tracks_album ON tracks(album);"
        @"CREATE INDEX IF NOT EXISTS idx_tracks_artist ON tracks(artist);"
        @"CREATE INDEX IF NOT EXISTS idx_tracks_recent ON tracks(last_played DESC);"
        @"CREATE TABLE IF NOT EXISTS playlists ("
        @"  id INTEGER PRIMARY KEY AUTOINCREMENT,"
        @"  name TEXT NOT NULL,"
        @"  created_at REAL DEFAULT 0"
        @");"
        @"CREATE TABLE IF NOT EXISTS playlist_items ("
        @"  playlist_id INTEGER NOT NULL,"
        @"  position INTEGER NOT NULL,"
        @"  track_id INTEGER NOT NULL,"
        @"  FOREIGN KEY(playlist_id) REFERENCES playlists(id) ON DELETE CASCADE,"
        @"  FOREIGN KEY(track_id) REFERENCES tracks(id) ON DELETE CASCADE"
        @");"
        @"CREATE TABLE IF NOT EXISTS queue_state ("
        @"  position INTEGER PRIMARY KEY,"
        @"  track_id INTEGER NOT NULL,"
        @"  FOREIGN KEY(track_id) REFERENCES tracks(id) ON DELETE CASCADE"
        @");"
        @"CREATE TABLE IF NOT EXISTS kv_meta ("
        @"  key TEXT PRIMARY KEY,"
        @"  value TEXT"
        @");";
    BOOL ok = [self execSQL:schema];
    // Safe forward migrations for existing databases from earlier versions
    [self execSQL:@"ALTER TABLE tracks ADD COLUMN codec TEXT DEFAULT 'FLAC';"];
    [self execSQL:@"ALTER TABLE tracks ADD COLUMN rating INTEGER DEFAULT 0;"];
    return ok;
}

static NSString *SILColString(sqlite3_stmt *stmt, int col) {
    const unsigned char *txt = sqlite3_column_text(stmt, col);
    return txt ? [NSString stringWithUTF8String:(const char *)txt] : @"";
}

static void SILBindText(sqlite3_stmt *stmt, int idx, NSString *val) {
    if (val) {
        sqlite3_bind_text(stmt, idx, val.UTF8String, -1, SQLITE_TRANSIENT);
    } else {
        sqlite3_bind_text(stmt, idx, "", -1, SQLITE_STATIC);
    }
}

- (NSDictionary<NSString *, NSArray<NSNumber *> *> *)indexedFileSignatures {
    NSMutableDictionary *result = [NSMutableDictionary dictionary];
    dispatch_sync(self.dbQueue, ^{
        if (!self.db) return;
        const char *sql = "SELECT file_path, file_size, file_mtime FROM tracks;";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(self.db, sql, -1, &stmt, NULL) == SQLITE_OK) {
            while (sqlite3_step(stmt) == SQLITE_ROW) {
                NSString *path = SILColString(stmt, 0);
                int64_t sz = sqlite3_column_int64(stmt, 1);
                double mt = sqlite3_column_double(stmt, 2);
                if (path.length > 0) {
                    result[path] = @[@(sz), @(mt)];
                }
            }
            sqlite3_finalize(stmt);
        }
    });
    return result;
}

- (BOOL)upsertTrack:(SILTrack *)track fileSize:(int64_t)fileSize fileMtime:(NSTimeInterval)mtime {
    __block BOOL ok = NO;
    dispatch_sync(self.dbQueue, ^{
        if (!self.db || track.filePath.length == 0) return;

        // SQLite 3.8 (iOS 9.3.5) does not support ON CONFLICT(...) DO UPDATE (added in 3.24).
        // Update in place first to preserve id, play_count, last_played, and playlist/queue foreign keys.
        const char *updSql =
            "UPDATE tracks SET "
            "file_size = ?, file_mtime = ?, codec = ?, title = ?, artist = ?, album_artist = ?, "
            "album = ?, genre = ?, track_number = ?, disc_number = ?, year = ?, "
            "rating = CASE WHEN ? > 0 THEN ? ELSE rating END, "
            "duration = ?, sample_rate = ?, bits_per_sample = ?, channels = ?, artwork_hash = ? "
            "WHERE file_path = ?;";
        sqlite3_stmt *ustmt = NULL;
        BOOL updated = NO;
        if (sqlite3_prepare_v2(self.db, updSql, -1, &ustmt, NULL) == SQLITE_OK) {
            sqlite3_bind_int64(ustmt, 1, fileSize);
            sqlite3_bind_double(ustmt, 2, mtime);
            SILBindText(ustmt, 3, track.codec ?: @"FLAC");
            SILBindText(ustmt, 4, track.title);
            SILBindText(ustmt, 5, track.artist);
            SILBindText(ustmt, 6, track.albumArtist);
            SILBindText(ustmt, 7, track.album);
            SILBindText(ustmt, 8, track.genre);
            sqlite3_bind_int(ustmt, 9, (int)track.trackNumber);
            sqlite3_bind_int(ustmt, 10, (int)track.discNumber);
            sqlite3_bind_int(ustmt, 11, (int)track.year);
            sqlite3_bind_int(ustmt, 12, (int)track.rating);
            sqlite3_bind_int(ustmt, 13, (int)track.rating);
            sqlite3_bind_double(ustmt, 14, track.duration);
            sqlite3_bind_int(ustmt, 15, (int)track.sampleRate);
            sqlite3_bind_int(ustmt, 16, (int)track.bitsPerSample);
            sqlite3_bind_int(ustmt, 17, (int)track.channels);
            SILBindText(ustmt, 18, track.artworkHash);
            SILBindText(ustmt, 19, track.filePath);

            if (sqlite3_step(ustmt) == SQLITE_DONE && sqlite3_changes(self.db) > 0) {
                updated = YES;
                ok = YES;
            }
            sqlite3_finalize(ustmt);
        }
        if (updated) return;

        const char *insSql =
            "INSERT INTO tracks (file_path, file_size, file_mtime, codec, title, artist, album_artist, album, genre, "
            "track_number, disc_number, year, rating, duration, sample_rate, bits_per_sample, channels, artwork_hash) "
            "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);";
        sqlite3_stmt *istmt = NULL;
        if (sqlite3_prepare_v2(self.db, insSql, -1, &istmt, NULL) == SQLITE_OK) {
            SILBindText(istmt, 1, track.filePath);
            sqlite3_bind_int64(istmt, 2, fileSize);
            sqlite3_bind_double(istmt, 3, mtime);
            SILBindText(istmt, 4, track.codec ?: @"FLAC");
            SILBindText(istmt, 5, track.title);
            SILBindText(istmt, 6, track.artist);
            SILBindText(istmt, 7, track.albumArtist);
            SILBindText(istmt, 8, track.album);
            SILBindText(istmt, 9, track.genre);
            sqlite3_bind_int(istmt, 10, (int)track.trackNumber);
            sqlite3_bind_int(istmt, 11, (int)track.discNumber);
            sqlite3_bind_int(istmt, 12, (int)track.year);
            sqlite3_bind_int(istmt, 13, (int)track.rating);
            sqlite3_bind_double(istmt, 14, track.duration);
            sqlite3_bind_int(istmt, 15, (int)track.sampleRate);
            sqlite3_bind_int(istmt, 16, (int)track.bitsPerSample);
            sqlite3_bind_int(istmt, 17, (int)track.channels);
            SILBindText(istmt, 18, track.artworkHash);

            ok = (sqlite3_step(istmt) == SQLITE_DONE);
            sqlite3_finalize(istmt);
        }
    });
    return ok;
}

- (void)removeTracksNotInPathSet:(NSSet<NSString *> *)validPaths {
    dispatch_sync(self.dbQueue, ^{
        if (!self.db) return;
        NSMutableArray<NSString *> *toDelete = [NSMutableArray array];
        const char *q = "SELECT file_path FROM tracks;";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(self.db, q, -1, &stmt, NULL) == SQLITE_OK) {
            while (sqlite3_step(stmt) == SQLITE_ROW) {
                NSString *p = SILColString(stmt, 0);
                if (![validPaths containsObject:p]) {
                    [toDelete addObject:p];
                }
            }
            sqlite3_finalize(stmt);
        }
        if (toDelete.count == 0) return;

        [self execSQL:@"BEGIN TRANSACTION;"];
        const char *del = "DELETE FROM tracks WHERE file_path = ?;";
        sqlite3_stmt *dstmt = NULL;
        if (sqlite3_prepare_v2(self.db, del, -1, &dstmt, NULL) == SQLITE_OK) {
            for (NSString *p in toDelete) {
                SILBindText(dstmt, 1, p);
                sqlite3_step(dstmt);
                sqlite3_reset(dstmt);
            }
            sqlite3_finalize(dstmt);
        }
        [self execSQL:@"COMMIT;"];
    });
}

- (SILTrack *)trackFromStmt:(sqlite3_stmt *)stmt {
    SILTrack *t = [[SILTrack alloc] init];
    t.trackId = sqlite3_column_int64(stmt, 0);
    t.filePath = SILColString(stmt, 1);
    t.codec = SILColString(stmt, 2);
    t.title = SILColString(stmt, 3);
    t.artist = SILColString(stmt, 4);
    t.albumArtist = SILColString(stmt, 5);
    t.album = SILColString(stmt, 6);
    t.genre = SILColString(stmt, 7);
    t.trackNumber = sqlite3_column_int(stmt, 8);
    t.discNumber = sqlite3_column_int(stmt, 9);
    t.year = sqlite3_column_int(stmt, 10);
    t.rating = sqlite3_column_int(stmt, 11);
    t.duration = sqlite3_column_double(stmt, 12);
    t.sampleRate = sqlite3_column_int(stmt, 13);
    t.bitsPerSample = sqlite3_column_int(stmt, 14);
    t.channels = sqlite3_column_int(stmt, 15);
    t.artworkHash = SILColString(stmt, 16);
    t.playCount = sqlite3_column_int(stmt, 17);
    t.lastPlayedTimestamp = sqlite3_column_double(stmt, 18);
    return t;
}

- (NSArray<SILTrack *> *)fetchAllTracks {
    NSMutableArray<SILTrack *> *out = [NSMutableArray array];
    dispatch_sync(self.dbQueue, ^{
        if (!self.db) return;
        const char *sql =
            "SELECT id, file_path, codec, title, artist, album_artist, album, genre, "
            "track_number, disc_number, year, rating, duration, sample_rate, bits_per_sample, "
            "channels, artwork_hash, play_count, last_played "
            "FROM tracks ORDER BY album COLLATE NOCASE, disc_number, track_number, title COLLATE NOCASE;";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(self.db, sql, -1, &stmt, NULL) == SQLITE_OK) {
            while (sqlite3_step(stmt) == SQLITE_ROW) {
                [out addObject:[self trackFromStmt:stmt]];
            }
            sqlite3_finalize(stmt);
        }
    });
    return out;
}

- (NSArray<SILTrack *> *)fetchRecentlyPlayedTracksWithLimit:(NSInteger)limit {
    NSMutableArray<SILTrack *> *out = [NSMutableArray array];
    dispatch_sync(self.dbQueue, ^{
        if (!self.db) return;
        const char *sql =
            "SELECT id, file_path, codec, title, artist, album_artist, album, genre, "
            "track_number, disc_number, year, rating, duration, sample_rate, bits_per_sample, "
            "channels, artwork_hash, play_count, last_played "
            "FROM tracks WHERE play_count > 0 OR last_played > 0 "
            "ORDER BY last_played DESC LIMIT ?;";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(self.db, sql, -1, &stmt, NULL) == SQLITE_OK) {
            sqlite3_bind_int(stmt, 1, (int)limit);
            while (sqlite3_step(stmt) == SQLITE_ROW) {
                [out addObject:[self trackFromStmt:stmt]];
            }
            sqlite3_finalize(stmt);
        }
    });
    return out;
}

- (void)incrementPlayCountForTrackId:(int64_t)trackId atTimestamp:(NSTimeInterval)ts {
    if (trackId <= 0) return;
    dispatch_async(self.dbQueue, ^{
        if (!self.db) return;
        const char *sql = "UPDATE tracks SET play_count = play_count + 1, last_played = ? WHERE id = ?;";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(self.db, sql, -1, &stmt, NULL) == SQLITE_OK) {
            sqlite3_bind_double(stmt, 1, ts);
            sqlite3_bind_int64(stmt, 2, trackId);
            sqlite3_step(stmt);
            sqlite3_finalize(stmt);
        }
    });
}

- (void)updateRating:(NSInteger)rating forTrackId:(int64_t)trackId {
    if (trackId <= 0) return;
    NSInteger clamped = MAX(0, MIN(5, rating));
    dispatch_async(self.dbQueue, ^{
        if (!self.db) return;
        const char *sql = "UPDATE tracks SET rating = ? WHERE id = ?;";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(self.db, sql, -1, &stmt, NULL) == SQLITE_OK) {
            sqlite3_bind_int(stmt, 1, (int)clamped);
            sqlite3_bind_int64(stmt, 2, trackId);
            sqlite3_step(stmt);
            sqlite3_finalize(stmt);
        }
    });
}

- (void)applyBatchMetadataForPaths:(NSArray<NSString *> *)filePaths
                             album:(NSString *)album
                            artist:(NSString *)artist
                              year:(NSInteger)year
                            rating:(NSInteger)rating
                       artworkHash:(NSString *)artworkHash {
    if (filePaths.count == 0) return;
    dispatch_sync(self.dbQueue, ^{
        if (!self.db) return;
        [self execSQL:@"BEGIN TRANSACTION;"];
        for (NSString *path in filePaths) {
            if (album.length > 0) {
                const char *s = "UPDATE tracks SET album = ? WHERE file_path = ?;";
                sqlite3_stmt *st = NULL;
                if (sqlite3_prepare_v2(self.db, s, -1, &st, NULL) == SQLITE_OK) {
                    SILBindText(st, 1, album);
                    SILBindText(st, 2, path);
                    sqlite3_step(st);
                    sqlite3_finalize(st);
                }
            }
            if (artist.length > 0) {
                const char *s = "UPDATE tracks SET artist = ?, album_artist = ? WHERE file_path = ?;";
                sqlite3_stmt *st = NULL;
                if (sqlite3_prepare_v2(self.db, s, -1, &st, NULL) == SQLITE_OK) {
                    SILBindText(st, 1, artist);
                    SILBindText(st, 2, artist);
                    SILBindText(st, 3, path);
                    sqlite3_step(st);
                    sqlite3_finalize(st);
                }
            }
            if (year > 0) {
                const char *s = "UPDATE tracks SET year = ? WHERE file_path = ?;";
                sqlite3_stmt *st = NULL;
                if (sqlite3_prepare_v2(self.db, s, -1, &st, NULL) == SQLITE_OK) {
                    sqlite3_bind_int(st, 1, (int)year);
                    SILBindText(st, 2, path);
                    sqlite3_step(st);
                    sqlite3_finalize(st);
                }
            }
            if (rating > 0) {
                const char *s = "UPDATE tracks SET rating = ? WHERE file_path = ?;";
                sqlite3_stmt *st = NULL;
                if (sqlite3_prepare_v2(self.db, s, -1, &st, NULL) == SQLITE_OK) {
                    sqlite3_bind_int(st, 1, (int)MAX(0, MIN(5, rating)));
                    SILBindText(st, 2, path);
                    sqlite3_step(st);
                    sqlite3_finalize(st);
                }
            }
            if (artworkHash.length > 0) {
                const char *s = "UPDATE tracks SET artwork_hash = ? WHERE file_path = ?;";
                sqlite3_stmt *st = NULL;
                if (sqlite3_prepare_v2(self.db, s, -1, &st, NULL) == SQLITE_OK) {
                    SILBindText(st, 1, artworkHash);
                    SILBindText(st, 2, path);
                    sqlite3_step(st);
                    sqlite3_finalize(st);
                }
            }
        }
        [self execSQL:@"COMMIT;"];
    });
}

- (NSArray<SILTrack *> *)fetchTracksForFilePaths:(NSArray<NSString *> *)filePaths {
    NSMutableArray<SILTrack *> *out = [NSMutableArray array];
    if (filePaths.count == 0) return out;
    dispatch_sync(self.dbQueue, ^{
        if (!self.db) return;
        const char *sql =
            "SELECT id, file_path, codec, title, artist, album_artist, album, genre, "
            "track_number, disc_number, year, rating, duration, sample_rate, bits_per_sample, "
            "channels, artwork_hash, play_count, last_played "
            "FROM tracks WHERE file_path = ?;";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(self.db, sql, -1, &stmt, NULL) == SQLITE_OK) {
            for (NSString *path in filePaths) {
                SILBindText(stmt, 1, path);
                if (sqlite3_step(stmt) == SQLITE_ROW) {
                    [out addObject:[self trackFromStmt:stmt]];
                }
                sqlite3_reset(stmt);
            }
            sqlite3_finalize(stmt);
        }
    });
    return out;
}

- (NSArray<SILPlaylist *> *)fetchAllPlaylists {
    NSMutableArray<SILPlaylist *> *out = [NSMutableArray array];
    dispatch_sync(self.dbQueue, ^{
        if (!self.db) return;
        const char *sql =
            "SELECT p.id, p.name, p.created_at, COUNT(pi.track_id) "
            "FROM playlists p LEFT JOIN playlist_items pi ON p.id = pi.playlist_id "
            "GROUP BY p.id ORDER BY p.name COLLATE NOCASE;";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(self.db, sql, -1, &stmt, NULL) == SQLITE_OK) {
            while (sqlite3_step(stmt) == SQLITE_ROW) {
                SILPlaylist *pl = [[SILPlaylist alloc] init];
                pl.playlistId = sqlite3_column_int64(stmt, 0);
                pl.name = SILColString(stmt, 1);
                pl.createdAt = sqlite3_column_double(stmt, 2);
                pl.trackCount = sqlite3_column_int(stmt, 3);
                [out addObject:pl];
            }
            sqlite3_finalize(stmt);
        }
    });
    return out;
}

- (SILPlaylist *)createPlaylistNamed:(NSString *)name {
    __block SILPlaylist *pl = nil;
    dispatch_sync(self.dbQueue, ^{
        if (!self.db || name.length == 0) return;
        NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
        const char *sql = "INSERT INTO playlists (name, created_at) VALUES (?, ?);";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(self.db, sql, -1, &stmt, NULL) == SQLITE_OK) {
            SILBindText(stmt, 1, name);
            sqlite3_bind_double(stmt, 2, now);
            if (sqlite3_step(stmt) == SQLITE_DONE) {
                pl = [[SILPlaylist alloc] init];
                pl.playlistId = sqlite3_last_insert_rowid(self.db);
                pl.name = name;
                pl.createdAt = now;
                pl.trackCount = 0;
            }
            sqlite3_finalize(stmt);
        }
    });
    return pl;
}

- (void)renamePlaylistId:(int64_t)playlistId toName:(NSString *)name {
    if (playlistId <= 0 || name.length == 0) return;
    dispatch_sync(self.dbQueue, ^{
        if (!self.db) return;
        const char *sql = "UPDATE playlists SET name = ? WHERE id = ?;";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(self.db, sql, -1, &stmt, NULL) == SQLITE_OK) {
            SILBindText(stmt, 1, name);
            sqlite3_bind_int64(stmt, 2, playlistId);
            sqlite3_step(stmt);
            sqlite3_finalize(stmt);
        }
    });
}

- (void)deletePlaylistId:(int64_t)playlistId {
    if (playlistId <= 0) return;
    dispatch_sync(self.dbQueue, ^{
        if (!self.db) return;
        const char *sql = "DELETE FROM playlists WHERE id = ?;";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(self.db, sql, -1, &stmt, NULL) == SQLITE_OK) {
            sqlite3_bind_int64(stmt, 1, playlistId);
            sqlite3_step(stmt);
            sqlite3_finalize(stmt);
        }
    });
}

- (void)addTrackId:(int64_t)trackId toPlaylistId:(int64_t)playlistId {
    if (trackId <= 0 || playlistId <= 0) return;
    dispatch_sync(self.dbQueue, ^{
        if (!self.db) return;
        const char *sql =
            "INSERT INTO playlist_items (playlist_id, position, track_id) "
            "VALUES (?, COALESCE((SELECT MAX(position) + 1 FROM playlist_items WHERE playlist_id = ?), 0), ?);";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(self.db, sql, -1, &stmt, NULL) == SQLITE_OK) {
            sqlite3_bind_int64(stmt, 1, playlistId);
            sqlite3_bind_int64(stmt, 2, playlistId);
            sqlite3_bind_int64(stmt, 3, trackId);
            sqlite3_step(stmt);
            sqlite3_finalize(stmt);
        }
    });
}

- (void)replaceTracks:(NSArray<SILTrack *> *)tracks forPlaylistId:(int64_t)playlistId {
    if (playlistId <= 0) return;
    dispatch_sync(self.dbQueue, ^{
        if (!self.db) return;
        [self execSQL:@"BEGIN TRANSACTION;"];
        const char *del = "DELETE FROM playlist_items WHERE playlist_id = ?;";
        sqlite3_stmt *dstmt = NULL;
        if (sqlite3_prepare_v2(self.db, del, -1, &dstmt, NULL) == SQLITE_OK) {
            sqlite3_bind_int64(dstmt, 1, playlistId);
            sqlite3_step(dstmt);
            sqlite3_finalize(dstmt);
        }

        const char *ins = "INSERT INTO playlist_items (playlist_id, position, track_id) VALUES (?, ?, ?);";
        sqlite3_stmt *istmt = NULL;
        if (sqlite3_prepare_v2(self.db, ins, -1, &istmt, NULL) == SQLITE_OK) {
            for (NSInteger i = 0; i < (NSInteger)tracks.count; i++) {
                SILTrack *t = tracks[i];
                if (t.trackId <= 0) continue;
                sqlite3_bind_int64(istmt, 1, playlistId);
                sqlite3_bind_int(istmt, 2, (int)i);
                sqlite3_bind_int64(istmt, 3, t.trackId);
                sqlite3_step(istmt);
                sqlite3_reset(istmt);
            }
            sqlite3_finalize(istmt);
        }
        [self execSQL:@"COMMIT;"];
    });
}

- (NSArray<SILTrack *> *)fetchTracksForPlaylistId:(int64_t)playlistId {
    NSMutableArray<SILTrack *> *out = [NSMutableArray array];
    dispatch_sync(self.dbQueue, ^{
        if (!self.db) return;
        const char *sql =
            "SELECT t.id, t.file_path, t.codec, t.title, t.artist, t.album_artist, t.album, t.genre, "
            "t.track_number, t.disc_number, t.year, t.rating, t.duration, t.sample_rate, t.bits_per_sample, "
            "t.channels, t.artwork_hash, t.play_count, t.last_played "
            "FROM playlist_items pi JOIN tracks t ON pi.track_id = t.id "
            "WHERE pi.playlist_id = ? ORDER BY pi.position ASC;";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(self.db, sql, -1, &stmt, NULL) == SQLITE_OK) {
            sqlite3_bind_int64(stmt, 1, playlistId);
            while (sqlite3_step(stmt) == SQLITE_ROW) {
                [out addObject:[self trackFromStmt:stmt]];
            }
            sqlite3_finalize(stmt);
        }
    });
    return out;
}

- (void)saveQueueTracks:(NSArray<SILTrack *> *)tracks currentIndex:(NSInteger)currentIndex {
    NSArray<SILTrack *> *snapshot = [tracks copy];
    dispatch_async(self.dbQueue, ^{
        if (!self.db) return;
        [self execSQL:@"BEGIN TRANSACTION;"];
        [self execSQL:@"DELETE FROM queue_state;"];
        const char *ins = "INSERT INTO queue_state (position, track_id) VALUES (?, ?);";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(self.db, ins, -1, &stmt, NULL) == SQLITE_OK) {
            for (NSInteger i = 0; i < (NSInteger)snapshot.count; i++) {
                SILTrack *t = snapshot[i];
                if (t.trackId <= 0) continue;
                sqlite3_bind_int(stmt, 1, (int)i);
                sqlite3_bind_int64(stmt, 2, t.trackId);
                sqlite3_step(stmt);
                sqlite3_reset(stmt);
            }
            sqlite3_finalize(stmt);
        }
        NSString *idxStr = [NSString stringWithFormat:@"%ld", (long)currentIndex];
        [self upsertMetaKeyUnlocked:@"current_queue_index" value:idxStr];
        [self execSQL:@"COMMIT;"];
    });
}

- (NSArray<SILTrack *> *)fetchSavedQueueTracksWithCurrentIndex:(NSInteger *)outCurrentIndex {
    NSMutableArray<SILTrack *> *out = [NSMutableArray array];
    dispatch_sync(self.dbQueue, ^{
        if (!self.db) return;
        const char *sql =
            "SELECT t.id, t.file_path, t.codec, t.title, t.artist, t.album_artist, t.album, t.genre, "
            "t.track_number, t.disc_number, t.year, t.rating, t.duration, t.sample_rate, t.bits_per_sample, "
            "t.channels, t.artwork_hash, t.play_count, t.last_played "
            "FROM queue_state qs JOIN tracks t ON qs.track_id = t.id "
            "ORDER BY qs.position ASC;";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(self.db, sql, -1, &stmt, NULL) == SQLITE_OK) {
            while (sqlite3_step(stmt) == SQLITE_ROW) {
                [out addObject:[self trackFromStmt:stmt]];
            }
            sqlite3_finalize(stmt);
        }
        if (outCurrentIndex) {
            NSString *val = [self fetchMetaKeyUnlocked:@"current_queue_index"];
            *outCurrentIndex = val.length > 0 ? [val integerValue] : NSNotFound;
        }
    });
    return out;
}

- (void)upsertMetaKeyUnlocked:(NSString *)key value:(NSString *)value {
    const char *sql = "INSERT OR REPLACE INTO kv_meta (key, value) VALUES (?, ?);";
    sqlite3_stmt *stmt = NULL;
    if (sqlite3_prepare_v2(self.db, sql, -1, &stmt, NULL) == SQLITE_OK) {
        SILBindText(stmt, 1, key);
        SILBindText(stmt, 2, value ?: @"");
        sqlite3_step(stmt);
        sqlite3_finalize(stmt);
    }
}

- (NSString *)fetchMetaKeyUnlocked:(NSString *)key {
    const char *sql = "SELECT value FROM kv_meta WHERE key = ?;";
    sqlite3_stmt *stmt = NULL;
    NSString *res = nil;
    if (sqlite3_prepare_v2(self.db, sql, -1, &stmt, NULL) == SQLITE_OK) {
        SILBindText(stmt, 1, key);
        if (sqlite3_step(stmt) == SQLITE_ROW) {
            res = SILColString(stmt, 0);
        }
        sqlite3_finalize(stmt);
    }
    return res;
}

- (void)setStringValue:(NSString *)value forMetaKey:(NSString *)key {
    if (key.length == 0) return;
    dispatch_async(self.dbQueue, ^{
        if (!self.db) return;
        [self upsertMetaKeyUnlocked:key value:value];
    });
}

- (NSString *)stringValueForMetaKey:(NSString *)key {
    if (key.length == 0) return nil;
    __block NSString *res = nil;
    dispatch_sync(self.dbQueue, ^{
        if (!self.db) return;
        res = [self fetchMetaKeyUnlocked:key];
    });
    return res;
}

@end
