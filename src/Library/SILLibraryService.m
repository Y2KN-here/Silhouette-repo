#import "SILLibraryService.h"
#import "App/SILTheme.h"
#import "Database/SILDatabase.h"
#import "Artwork/SILArtworkManager.h"
#import "Importer/SILFileImporter.h"

NSString *const SILLibraryDidChangeNotification = @"SILLibraryDidChangeNotification";
NSString *const SILPlaybackStateDidChangeNotification = @"SILPlaybackStateDidChangeNotification";

@interface SILLibraryService ()
@property (strong, nonatomic) NSMutableArray<SILTrack *> *mutableTracks;
@property (strong, nonatomic) NSMutableArray<SILAlbum *> *mutableAlbums;
@property (strong, nonatomic) NSMutableArray<SILArtist *> *mutableArtists;
@property (strong, nonatomic) NSMutableArray<SILPlaylist *> *mutablePlaylists;
@property (strong, nonatomic) NSMutableArray<SILTrack *> *mutableQueue;
@property (assign, nonatomic) BOOL demoModeActive;
@property (assign, nonatomic) BOOL storageInitialized;
@end

@implementation SILLibraryService

+ (instancetype)sharedService {
    static SILLibraryService *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SILLibraryService alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _mutableTracks = [NSMutableArray array];
        _mutableAlbums = [NSMutableArray array];
        _mutableArtists = [NSMutableArray array];
        _mutablePlaylists = [NSMutableArray array];
        _mutableQueue = [NSMutableArray array];
        _currentQueueIndex = NSNotFound;
    }
    return self;
}

- (void)initializeStorageAndReload {
    if (self.storageInitialized) return;
    self.storageInitialized = YES;

    NSString *appSupport = NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES).firstObject;
    NSString *caches = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject;

    NSString *dbPath = [appSupport stringByAppendingPathComponent:@"Silhouette/silhouette.sqlite"];
    NSString *artCache = [caches stringByAppendingPathComponent:@"SilhouetteArtwork"];

    [[SILDatabase sharedDatabase] openAtPath:dbPath];
    [[SILArtworkManager sharedManager] configureCacheDirectory:artCache];
    [[SILFileImporter sharedImporter] ensureImportDirectoriesExist];

    [self reloadFromDatabase];
}

- (void)reloadFromDatabase {
    if (self.demoModeActive) return;

    NSArray<SILTrack *> *dbTracks = [[SILDatabase sharedDatabase] fetchAllTracks];
    NSArray<SILPlaylist *> *dbPlaylists = [[SILDatabase sharedDatabase] fetchAllPlaylists];

    [self.mutableTracks setArray:dbTracks];
    [self.mutablePlaylists setArray:dbPlaylists];
    [self rebuildAlbumsAndArtistsFromTracks:dbTracks];

    [[NSNotificationCenter defaultCenter] postNotificationName:SILLibraryDidChangeNotification object:self];
}

- (void)rebuildAlbumsAndArtistsFromTracks:(NSArray<SILTrack *> *)tracks {
    [self.mutableAlbums removeAllObjects];
    [self.mutableArtists removeAllObjects];

    NSMutableDictionary<NSString *, SILAlbum *> *albumMap = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSString *, NSMutableSet *> *artistAlbumSets = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSString *, NSNumber *> *artistTrackCounts = [NSMutableDictionary dictionary];

    for (SILTrack *t in tracks) {
        NSString *albName = t.album.length > 0 ? t.album : @"Unknown Album";
        NSString *artName = t.albumArtist.length > 0 ? t.albumArtist : (t.artist.length > 0 ? t.artist : @"Unknown Artist");

        SILAlbum *alb = albumMap[albName];
        if (!alb) {
            alb = [[SILAlbum alloc] init];
            alb.albumId = albName;
            alb.title = albName;
            alb.artist = artName;
            alb.year = t.year;
            alb.trackCount = 0;
            alb.artworkHash = t.artworkHash;
            albumMap[albName] = alb;
        }
        alb.trackCount += 1;
        if (alb.artworkHash.length == 0 && t.artworkHash.length > 0) {
            alb.artworkHash = t.artworkHash;
        }
        if (alb.year == 0 && t.year > 0) {
            alb.year = t.year;
        }

        if (!artistAlbumSets[artName]) artistAlbumSets[artName] = [NSMutableSet set];
        [artistAlbumSets[artName] addObject:albName];
        artistTrackCounts[artName] = @([artistTrackCounts[artName] integerValue] + 1);
    }

    NSArray *sortedAlbums = [[albumMap allValues] sortedArrayUsingComparator:^NSComparisonResult(SILAlbum *a, SILAlbum *b) {
        return [a.title localizedCaseInsensitiveCompare:b.title];
    }];
    [self.mutableAlbums setArray:sortedAlbums];

    NSArray *sortedArtists = [[artistAlbumSets allKeys] sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
    for (NSString *name in sortedArtists) {
        SILArtist *art = [[SILArtist alloc] init];
        art.name = name;
        art.albumCount = artistAlbumSets[name].count;
        art.trackCount = [artistTrackCounts[name] integerValue];
        [self.mutableArtists addObject:art];
    }
}

- (void)rescanLibraryWithProgress:(void (^)(NSInteger processed, NSInteger total, NSString *currentFile))progressBlock
                       completion:(void (^)(SILImportSummary *summary))completionBlock {
    self.demoModeActive = NO;
    [[SILFileImporter sharedImporter] scanLibraryWithProgress:progressBlock completion:^(SILImportSummary *summary) {
        [self reloadFromDatabase];
        if (completionBlock) {
            completionBlock(summary);
        }
    }];
}

- (NSArray<SILAlbum *> *)albums { return [self.mutableAlbums copy]; }
- (NSArray<SILArtist *> *)artists { return [self.mutableArtists copy]; }
- (NSArray<SILTrack *> *)tracks { return [self.mutableTracks copy]; }
- (NSArray<SILPlaylist *> *)playlists { return [self.mutablePlaylists copy]; }
- (NSMutableArray<SILTrack *> *)queueTracks { return self.mutableQueue; }

- (NSArray<SILTrack *> *)recentlyPlayedTracks {
    if (!self.demoModeActive && self.storageInitialized) {
        return [[SILDatabase sharedDatabase] fetchRecentlyPlayedTracksWithLimit:50];
    }

    NSMutableArray<SILTrack *> *played = [NSMutableArray array];
    for (SILTrack *t in self.mutableTracks) {
        if (t.playCount > 0 || t.lastPlayedTimestamp > 0) {
            [played addObject:t];
        }
    }
    [played sortUsingComparator:^NSComparisonResult(SILTrack *a, SILTrack *b) {
        if (a.lastPlayedTimestamp > b.lastPlayedTimestamp) return NSOrderedAscending;
        if (a.lastPlayedTimestamp < b.lastPlayedTimestamp) return NSOrderedDescending;
        return NSOrderedSame;
    }];
    return played;
}

- (SILTrack *)currentTrack {
    if (self.currentQueueIndex >= 0 && self.currentQueueIndex < (NSInteger)self.mutableQueue.count) {
        return self.mutableQueue[self.currentQueueIndex];
    }
    return nil;
}

- (NSArray<SILTrack *> *)tracksForAlbum:(SILAlbum *)album {
    NSMutableArray *result = [NSMutableArray array];
    for (SILTrack *t in self.mutableTracks) {
        if ([t.album isEqualToString:album.title]) {
            [result addObject:t];
        }
    }
    [result sortUsingComparator:^NSComparisonResult(SILTrack *a, SILTrack *b) {
        if (a.discNumber != b.discNumber) return a.discNumber < b.discNumber ? NSOrderedAscending : NSOrderedDescending;
        if (a.trackNumber != b.trackNumber) return a.trackNumber < b.trackNumber ? NSOrderedAscending : NSOrderedDescending;
        return [a.title localizedCaseInsensitiveCompare:b.title];
    }];
    return result;
}

- (NSArray<SILAlbum *> *)albumsForArtist:(SILArtist *)artist {
    NSMutableArray *result = [NSMutableArray array];
    for (SILAlbum *a in self.mutableAlbums) {
        if ([a.artist isEqualToString:artist.name]) {
            [result addObject:a];
        }
    }
    return result;
}

- (UIImage *)artworkForHash:(NSString *)artworkHash title:(NSString *)fallbackTitle size:(CGSize)size {
    if (!self.demoModeActive && artworkHash.length > 0) {
        return [[SILArtworkManager sharedManager] artworkForHash:artworkHash fallbackTitle:fallbackTitle size:size];
    }
    return [SILTheme placeholderArtworkForTitle:fallbackTitle size:size];
}

- (void)toggleDemoPreviewTracks:(BOOL)enabled {
    self.demoModeActive = enabled;
    [self.mutableQueue removeAllObjects];
    self.currentQueueIndex = NSNotFound;
    self.isPlaying = NO;
    self.currentTime = 0.0;

    if (!enabled) {
        [self reloadFromDatabase];
        [[NSNotificationCenter defaultCenter] postNotificationName:SILPlaybackStateDidChangeNotification object:self];
        return;
    }

    [self.mutableTracks removeAllObjects];
    [self.mutableAlbums removeAllObjects];
    [self.mutableArtists removeAllObjects];
    [self.mutablePlaylists removeAllObjects];

    NSArray *seedAlbums = @[
        @{@"title": @"Silver Lining", @"artist": @"Glass Horizon", @"year": @2014, @"rate": @44100, @"bits": @16},
        @{@"title": @"Analog Sessions", @"artist": @"Clara Vance", @"year": @2016, @"rate": @96000, @"bits": @24},
        @{@"title": @"Cupertino Rain", @"artist": @"Night Ferry", @"year": @2011, @"rate": @44100, @"bits": @16},
        @{@"title": @"Monochrome Suite", @"artist": @"Glass Horizon", @"year": @2015, @"rate": @48000, @"bits": @24},
        @{@"title": @"Late Night AUX", @"artist": @"Soren Bell", @"year": @2013, @"rate": @44100, @"bits": @16},
        @{@"title": @"Aluminum Dreams", @"artist": @"Clara Vance", @"year": @2012, @"rate": @88200, @"bits": @24}
    ];

    int64_t tid = 1;
    for (NSDictionary *info in seedAlbums) {
        for (NSInteger i = 1; i <= 4; i++) {
            SILTrack *t = [[SILTrack alloc] init];
            t.trackId = tid++;
            t.title = [NSString stringWithFormat:@"%@ - Movement %ld", info[@"title"], (long)i];
            t.artist = info[@"artist"];
            t.albumArtist = info[@"artist"];
            t.album = info[@"title"];
            t.genre = @"Instrumental";
            t.trackNumber = i;
            t.discNumber = 1;
            t.year = [info[@"year"] integerValue];
            t.duration = 210.0 + (i * 19.0);
            t.sampleRate = [info[@"rate"] integerValue];
            t.bitsPerSample = [info[@"bits"] integerValue];
            t.channels = 2;
            t.playCount = (i == 1) ? 3 : 0;
            t.lastPlayedTimestamp = (i == 1) ? ([[NSDate date] timeIntervalSince1970] - tid * 120) : 0;
            [self.mutableTracks addObject:t];
        }
    }
    [self rebuildAlbumsAndArtistsFromTracks:self.mutableTracks];

    SILPlaylist *p1 = [[SILPlaylist alloc] init];
    p1.playlistId = 1;
    p1.name = @"Late Night 24-bit";
    p1.trackCount = 6;
    [self.mutablePlaylists addObject:p1];

    if (self.mutableAlbums.count > 0) {
        [self.mutableQueue addObjectsFromArray:[self tracksForAlbum:self.mutableAlbums.firstObject]];
        self.currentQueueIndex = 0;
        self.currentTime = 48.0;
    }

    [[NSNotificationCenter defaultCenter] postNotificationName:SILLibraryDidChangeNotification object:self];
    [[NSNotificationCenter defaultCenter] postNotificationName:SILPlaybackStateDidChangeNotification object:self];
}

- (void)playTrackAtQueueIndex:(NSInteger)index {
    if (index < 0 || index >= (NSInteger)self.mutableQueue.count) return;
    self.currentQueueIndex = index;
    self.currentTime = 0.0;
    self.isPlaying = YES;
    SILTrack *t = self.mutableQueue[index];
    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
    t.playCount += 1;
    t.lastPlayedTimestamp = now;
    if (!self.demoModeActive && t.trackId > 0) {
        [[SILDatabase sharedDatabase] incrementPlayCountForTrackId:t.trackId atTimestamp:now];
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:SILPlaybackStateDidChangeNotification object:self];
}

- (void)playAlbum:(SILAlbum *)album startingAtIndex:(NSInteger)index {
    NSArray<SILTrack *> *albumTracks = [self tracksForAlbum:album];
    if (albumTracks.count == 0) return;
    [self.mutableQueue removeAllObjects];
    [self.mutableQueue addObjectsFromArray:albumTracks];
    NSInteger clamped = MAX(0, MIN(index, (NSInteger)albumTracks.count - 1));
    [self playTrackAtQueueIndex:clamped];
}

- (void)togglePlayPause {
    if (![self currentTrack]) return;
    self.isPlaying = !self.isPlaying;
    [[NSNotificationCenter defaultCenter] postNotificationName:SILPlaybackStateDidChangeNotification object:self];
}

- (void)nextTrack {
    if (self.mutableQueue.count == 0) return;
    NSInteger next = self.currentQueueIndex + 1;
    if (next >= (NSInteger)self.mutableQueue.count) {
        next = (self.repeatMode == 1) ? 0 : (NSInteger)self.mutableQueue.count - 1;
    }
    [self playTrackAtQueueIndex:next];
}

- (void)previousTrack {
    if (self.mutableQueue.count == 0) return;
    NSInteger prev = MAX(0, self.currentQueueIndex - 1);
    [self playTrackAtQueueIndex:prev];
}

- (void)moveQueueTrackFromIndex:(NSInteger)fromIndex toIndex:(NSInteger)toIndex {
    if (fromIndex == toIndex) return;
    if (fromIndex < 0 || fromIndex >= (NSInteger)self.mutableQueue.count) return;
    if (toIndex < 0 || toIndex >= (NSInteger)self.mutableQueue.count) return;

    SILTrack *moved = self.mutableQueue[fromIndex];
    [self.mutableQueue removeObjectAtIndex:fromIndex];
    [self.mutableQueue insertObject:moved atIndex:toIndex];

    if (self.currentQueueIndex == fromIndex) {
        self.currentQueueIndex = toIndex;
    } else if (fromIndex < self.currentQueueIndex && toIndex >= self.currentQueueIndex) {
        self.currentQueueIndex -= 1;
    } else if (fromIndex > self.currentQueueIndex && toIndex <= self.currentQueueIndex) {
        self.currentQueueIndex += 1;
    }
    [[NSNotificationCenter defaultCenter] postNotificationName:SILPlaybackStateDidChangeNotification object:self];
}

- (void)createPlaylistNamed:(NSString *)name {
    NSString *trimmed = [name stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) return;

    if (!self.demoModeActive && self.storageInitialized) {
        SILPlaylist *created = [[SILDatabase sharedDatabase] createPlaylistNamed:trimmed];
        if (created) {
            [self reloadFromDatabase];
        }
        return;
    }

    SILPlaylist *pl = [[SILPlaylist alloc] init];
    pl.playlistId = (int64_t)(self.mutablePlaylists.count + 1);
    pl.name = trimmed;
    pl.trackCount = 0;
    pl.createdAt = [[NSDate date] timeIntervalSince1970];
    [self.mutablePlaylists addObject:pl];
    [[NSNotificationCenter defaultCenter] postNotificationName:SILLibraryDidChangeNotification object:self];
}

@end
