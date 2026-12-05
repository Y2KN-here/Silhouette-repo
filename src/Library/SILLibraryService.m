#import "SILLibraryService.h"
#import "App/SILTheme.h"

NSString *const SILLibraryDidChangeNotification = @"SILLibraryDidChangeNotification";
NSString *const SILPlaybackStateDidChangeNotification = @"SILPlaybackStateDidChangeNotification";

@interface SILLibraryService ()
@property (strong, nonatomic) NSMutableArray<SILTrack *> *mutableTracks;
@property (strong, nonatomic) NSMutableArray<SILAlbum *> *mutableAlbums;
@property (strong, nonatomic) NSMutableArray<SILArtist *> *mutableArtists;
@property (strong, nonatomic) NSMutableArray<SILPlaylist *> *mutablePlaylists;
@property (strong, nonatomic) NSMutableArray<SILTrack *> *mutableQueue;
@property (assign, nonatomic) BOOL demoModeActive;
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

- (NSArray<SILAlbum *> *)albums { return [self.mutableAlbums copy]; }
- (NSArray<SILArtist *> *)artists { return [self.mutableArtists copy]; }
- (NSArray<SILTrack *> *)tracks { return [self.mutableTracks copy]; }
- (NSArray<SILPlaylist *> *)playlists { return [self.mutablePlaylists copy]; }
- (NSMutableArray<SILTrack *> *)queueTracks { return self.mutableQueue; }

- (NSArray<SILTrack *> *)recentlyPlayedTracks {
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
    return [SILTheme placeholderArtworkForTitle:fallbackTitle size:size];
}

- (void)toggleDemoPreviewTracks:(BOOL)enabled {
    [self.mutableTracks removeAllObjects];
    [self.mutableAlbums removeAllObjects];
    [self.mutableArtists removeAllObjects];
    [self.mutablePlaylists removeAllObjects];
    [self.mutableQueue removeAllObjects];
    self.currentQueueIndex = NSNotFound;
    self.isPlaying = NO;
    self.currentTime = 0.0;
    self.demoModeActive = enabled;

    if (enabled) {
        NSArray *seedAlbums = @[
            @{@"title": @"Silver Lining", @"artist": @"Glass Horizon", @"year": @2014, @"rate": @44100, @"bits": @16},
            @{@"title": @"Analog Sessions", @"artist": @"Clara Vance", @"year": @2016, @"rate": @96000, @"bits": @24},
            @{@"title": @"Cupertino Rain", @"artist": @"Night Ferry", @"year": @2011, @"rate": @44100, @"bits": @16},
            @{@"title": @"Monochrome Suite", @"artist": @"Glass Horizon", @"year": @2015, @"rate": @48000, @"bits": @24},
            @{@"title": @"Late Night AUX", @"artist": @"Soren Bell", @"year": @2013, @"rate": @44100, @"bits": @16},
            @{@"title": @"Aluminum Dreams", @"artist": @"Clara Vance", @"year": @2012, @"rate": @88200, @"bits": @24}
        ];

        int64_t tid = 1;
        NSMutableDictionary<NSString *, NSMutableSet *> *artistAlbumSets = [NSMutableDictionary dictionary];
        NSMutableDictionary<NSString *, NSNumber *> *artistTrackCounts = [NSMutableDictionary dictionary];

        for (NSDictionary *info in seedAlbums) {
            SILAlbum *alb = [[SILAlbum alloc] init];
            alb.albumId = info[@"title"];
            alb.title = info[@"title"];
            alb.artist = info[@"artist"];
            alb.year = [info[@"year"] integerValue];
            alb.trackCount = 4;
            alb.artworkHash = info[@"title"];
            [self.mutableAlbums addObject:alb];

            if (!artistAlbumSets[alb.artist]) artistAlbumSets[alb.artist] = [NSMutableSet set];
            [artistAlbumSets[alb.artist] addObject:alb.title];

            for (NSInteger i = 1; i <= 4; i++) {
                SILTrack *t = [[SILTrack alloc] init];
                t.trackId = tid++;
                t.title = [NSString stringWithFormat:@"%@ — Movement %ld", alb.title, (long)i];
                t.artist = alb.artist;
                t.albumArtist = alb.artist;
                t.album = alb.title;
                t.genre = @"Instrumental";
                t.trackNumber = i;
                t.discNumber = 1;
                t.year = alb.year;
                t.duration = 210.0 + (i * 19.0);
                t.sampleRate = [info[@"rate"] integerValue];
                t.bitsPerSample = [info[@"bits"] integerValue];
                t.channels = 2;
                t.playCount = (i == 1) ? 3 : 0;
                t.lastPlayedTimestamp = (i == 1) ? ([[NSDate date] timeIntervalSince1970] - tid * 120) : 0;
                t.artworkHash = alb.artworkHash;
                [self.mutableTracks addObject:t];
                artistTrackCounts[alb.artist] = @([artistTrackCounts[alb.artist] integerValue] + 1);
            }
        }

        for (NSString *artistName in [[artistAlbumSets allKeys] sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)]) {
            SILArtist *art = [[SILArtist alloc] init];
            art.name = artistName;
            art.albumCount = artistAlbumSets[artistName].count;
            art.trackCount = [artistTrackCounts[artistName] integerValue];
            art.artworkHash = artistName;
            [self.mutableArtists addObject:art];
        }

        SILPlaylist *p1 = [[SILPlaylist alloc] init];
        p1.playlistId = 1;
        p1.name = @"Late Night 24-bit";
        p1.trackCount = 6;
        [self.mutablePlaylists addObject:p1];

        SILPlaylist *p2 = [[SILPlaylist alloc] init];
        p2.playlistId = 2;
        p2.name = @"Reference AUX Mix";
        p2.trackCount = 4;
        [self.mutablePlaylists addObject:p2];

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
    t.playCount += 1;
    t.lastPlayedTimestamp = [[NSDate date] timeIntervalSince1970];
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
    SILPlaylist *pl = [[SILPlaylist alloc] init];
    pl.playlistId = (int64_t)(self.mutablePlaylists.count + 1);
    pl.name = trimmed;
    pl.trackCount = 0;
    pl.createdAt = [[NSDate date] timeIntervalSince1970];
    [self.mutablePlaylists addObject:pl];
    [[NSNotificationCenter defaultCenter] postNotificationName:SILLibraryDidChangeNotification object:self];
}

@end
