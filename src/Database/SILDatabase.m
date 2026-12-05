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
        @"  title TEXT,"
        @"  artist TEXT,"
        @"  album_artist TEXT,"
        @"  album TEXT,"
        @"  genre TEXT,"
        @"  track_number INTEGER DEFAULT 0,"
        @"  disc_number INTEGER DEFAULT 1,"
        @"  year INTEGER DEFAULT 0,"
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
        @");";
    return [self execSQL:schema];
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
        const char *sql =
            "INSERT INTO tracks (file_path, file_size, file_mtime, title, artist, album_artist, album, genre, "
            "track_number, disc_number, year, duration, sample_rate, bits_per_sample, channels, artwork_hash) "
            "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) "
            "ON CONFLICT(file_path) DO UPDATE SET "
            "file_size=excluded.file_size, file_mtime=excluded.file_mtime, title=excluded.title, "
            "artist=excluded.artist, album_artist=excluded.album_artist, album=excluded.album, "
            "genre=excluded.genre, track_number=excluded.track_number, disc_number=excluded.disc_number, "
            "year=excluded.year, duration=excluded.duration, sample_rate=excluded.sample_rate, "
            "bits_per_sample=excluded.bits_per_sample, channels=excluded.channels, artwork_hash=excluded.artwork_hash;";
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(self.db, sql, -1, &stmt, NULL) == SQLITE_OK) {
            SILBindText(stmt, 1, track.filePath);
            sqlite3_bind_int64(stmt, 2, fileSize);
            sqlite3_bind_double(stmt, 3, mtime);
            SILBindText(stmt, 4, track.title);
            SILBindText(stmt, 5, track.artist);
            SILBindText(stmt, 6, track.albumArtist);
            SILBindText(stmt, 7, track.album);
            SILBindText(stmt, 8, track.genre);
            sqlite3_bind_int(stmt, 9, (int)track.trackNumber);
            sqlite3_bind_int(stmt, 10, (int)track.discNumber);
            sqlite3_bind_int(stmt, 11, (int)track.year);
            sqlite3_bind_double(stmt, 12, track.duration);
            sqlite3_bind_int(stmt, 13, (int)track.sampleRate);
            sqlite3_bind_int(stmt, 14, (int)track.bitsPerSample);
            sqlite3_bind_int(stmt, 15, (int)track.channels);
            SILBindText(stmt, 16, track.artworkHash);

            ok = (sqlite3_step(stmt) == SQLITE_DONE);
            sqlite3_finalize(stmt);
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
    t.title = SILColString(stmt, 2);
    t.artist = SILColString(stmt, 3);
    t.albumArtist = SILColString(stmt, 4);
    t.album = SILColString(stmt, 5);
    t.genre = SILColString(stmt, 6);
    t.trackNumber = sqlite3_column_int(stmt, 7);
    t.discNumber = sqlite3_column_int(stmt, 8);
    t.year = sqlite3_column_int(stmt, 9);
    t.duration = sqlite3_column_double(stmt, 10);
    t.sampleRate = sqlite3_column_int(stmt, 11);
    t.bitsPerSample = sqlite3_column_int(stmt, 12);
    t.channels = sqlite3_column_int(stmt, 13);
    t.artworkHash = SILColString(stmt, 14);
    t.playCount = sqlite3_column_int(stmt, 15);
    t.lastPlayedTimestamp = sqlite3_column_double(stmt, 16);
    return t;
}

- (NSArray<SILTrack *> *)fetchAllTracks {
    NSMutableArray<SILTrack *> *out = [NSMutableArray array];
    dispatch_sync(self.dbQueue, ^{
        if (!self.db) return;
        const char *sql =
            "SELECT id, file_path, title, artist, album_artist, album, genre, "
            "track_number, disc_number, year, duration, sample_rate, bits_per_sample, "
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
            "SELECT id, file_path, title, artist, album_artist, album, genre, "
            "track_number, disc_number, year, duration, sample_rate, bits_per_sample, "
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

- (void)addTrackId:(int64_t)trackId toPlaylistId:(int64_t)playlistId {
    if (trackId <= 0 || playlistId <= 0) return;
    dispatch_async(self.dbQueue, ^{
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

- (NSArray<SILTrack *> *)fetchTracksForPlaylistId:(int64_t)playlistId {
    NSMutableArray<SILTrack *> *out = [NSMutableArray array];
    dispatch_sync(self.dbQueue, ^{
        if (!self.db) return;
        const char *sql =
            "SELECT t.id, t.file_path, t.title, t.artist, t.album_artist, t.album, t.genre, "
            "t.track_number, t.disc_number, t.year, t.duration, t.sample_rate, t.bits_per_sample, "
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

@end
