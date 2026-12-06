#import "SILFileImporter.h"
#import "Database/SILDatabase.h"
#import "Metadata/SILFLACMetadataReader.h"
#import "Artwork/SILArtworkManager.h"

@implementation SILImportSummary
@end

@interface SILFileImporter ()
@property (strong, nonatomic) dispatch_queue_t importQueue;
@property (assign, nonatomic) BOOL scanning;
@property (assign, nonatomic) BOOL rescanRequested;
@property (strong, nonatomic) NSMutableArray *pendingCompletions;
@end

@implementation SILFileImporter

+ (instancetype)sharedImporter {
    static SILFileImporter *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SILFileImporter alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _importQueue = dispatch_queue_create("com.silhouette.importer", DISPATCH_QUEUE_SERIAL);
        _pendingCompletions = [NSMutableArray array];
    }
    return self;
}

+ (NSString *)primaryUSBMusicDirectory {
    return @"/var/mobile/Media/Silhouette/Music";
}

+ (NSString *)documentsMusicDirectory {
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    return [docs stringByAppendingPathComponent:@"Silhouette/Music"];
}

+ (NSString *)writableWiFiImportDirectory {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *primary = [[self primaryUSBMusicDirectory] stringByAppendingPathComponent:@"WiFi-Import"];
    if ([fm createDirectoryAtPath:primary withIntermediateDirectories:YES attributes:nil error:nil] &&
        [fm isWritableFileAtPath:primary]) {
        return primary;
    }
    NSString *fallback = [[self documentsMusicDirectory] stringByAppendingPathComponent:@"WiFi-Import"];
    [fm createDirectoryAtPath:fallback withIntermediateDirectories:YES attributes:nil error:nil];
    return fallback;
}

- (void)ensureImportDirectoriesExist {
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm createDirectoryAtPath:[SILFileImporter primaryUSBMusicDirectory] withIntermediateDirectories:YES attributes:nil error:nil];
    [fm createDirectoryAtPath:[SILFileImporter documentsMusicDirectory] withIntermediateDirectories:YES attributes:nil error:nil];
}

- (void)moveInboxAudioToDocumentsMusic {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *inbox = [docs stringByAppendingPathComponent:@"Inbox"];
    if (![fm fileExistsAtPath:inbox]) return;

    NSString *destDir = [[SILFileImporter documentsMusicDirectory] stringByAppendingPathComponent:@"Inbox"];
    [fm createDirectoryAtPath:destDir withIntermediateDirectories:YES attributes:nil error:nil];

    NSArray<NSString *> *items = [fm contentsOfDirectoryAtPath:inbox error:nil];
    for (NSString *name in items) {
        if ([SILFLACMetadataReader isSupportedAudioExtension:name.pathExtension]) {
            NSString *src = [inbox stringByAppendingPathComponent:name];
            NSString *dst = [destDir stringByAppendingPathComponent:name];
            if ([fm fileExistsAtPath:dst]) {
                [fm removeItemAtPath:dst error:nil];
            }
            [fm moveItemAtPath:src toPath:dst error:nil];
        }
    }
}

- (NSArray<NSString *> *)collectAudioFilesInRoots:(NSArray<NSString *> *)roots {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSMutableArray<NSString *> *files = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];

    for (NSString *root in roots) {
        BOOL isDir = NO;
        if (![fm fileExistsAtPath:root isDirectory:&isDir] || !isDir) continue;

        NSDirectoryEnumerator *en = [fm enumeratorAtPath:root];
        NSString *rel = nil;
        while ((rel = [en nextObject])) {
            if ([[rel lastPathComponent] hasPrefix:@"."]) continue;
            if ([SILFLACMetadataReader isSupportedAudioExtension:rel.pathExtension]) {
                NSString *full = [[root stringByAppendingPathComponent:rel] stringByStandardizingPath];
                if (![seen containsObject:full]) {
                    [seen addObject:full];
                    [files addObject:full];
                }
            }
        }
    }
    [files sortUsingSelector:@selector(localizedStandardCompare:)];
    return files;
}

- (NSArray<NSString *> *)discoverImportableDirectories {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSMutableArray<NSString *> *dirs = [NSMutableArray array];
    NSArray<NSString *> *roots = @[[SILFileImporter primaryUSBMusicDirectory], [SILFileImporter documentsMusicDirectory]];
    for (NSString *root in roots) {
        NSDirectoryEnumerator *en = [fm enumeratorAtPath:root];
        NSString *rel = nil;
        while ((rel = [en nextObject])) {
            if ([[rel lastPathComponent] hasPrefix:@"."]) continue;
            NSString *full = [root stringByAppendingPathComponent:rel];
            BOOL isDir = NO;
            if ([fm fileExistsAtPath:full isDirectory:&isDir] && isDir) {
                [dirs addObject:full];
            }
        }
    }
    return dirs;
}

- (NSArray<NSString *> *)discoverM3UPlaylists {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSMutableArray<NSString *> *m3us = [NSMutableArray array];
    NSArray<NSString *> *roots = @[[SILFileImporter primaryUSBMusicDirectory], [SILFileImporter documentsMusicDirectory]];
    for (NSString *root in roots) {
        NSDirectoryEnumerator *en = [fm enumeratorAtPath:root];
        NSString *rel = nil;
        while ((rel = [en nextObject])) {
            NSString *ext = [rel.pathExtension lowercaseString];
            if ([ext isEqualToString:@"m3u"] || [ext isEqualToString:@"m3u8"]) {
                [m3us addObject:[root stringByAppendingPathComponent:rel]];
            }
        }
    }
    return m3us;
}

- (SILImportSummary *)indexAudioPaths:(NSArray<NSString *> *)audioPaths
                        forceReindex:(BOOL)forceReindex
                       progressBlock:(void (^)(NSInteger processed, NSInteger total, NSString *currentFile))progressBlock {
    NSDictionary<NSString *, NSArray<NSNumber *> *> *existing = [[SILDatabase sharedDatabase] indexedFileSignatures];
    NSFileManager *fm = [NSFileManager defaultManager];
    SILImportSummary *summary = [[SILImportSummary alloc] init];
    summary.scannedFiles = audioPaths.count;

    NSInteger total = audioPaths.count;
    for (NSInteger i = 0; i < total; i++) {
        @autoreleasepool {
            NSString *path = audioPaths[i];
            NSDictionary *attrs = [fm attributesOfItemAtPath:path error:nil];
            int64_t fsize = [attrs[NSFileSize] longLongValue];
            NSTimeInterval fmtime = [attrs[NSFileModificationDate] timeIntervalSince1970];

            NSArray<NSNumber *> *sig = existing[path];
            if (!forceReindex && sig && sig.count == 2 &&
                sig[0].longLongValue == fsize &&
                fabs(sig[1].doubleValue - fmtime) < 0.5) {
                summary.skippedUnchangedFiles += 1;
            } else {
                SILFLACMetadataResult *meta = [SILFLACMetadataReader readMetadataFromFileAtPath:path];
                if (meta && meta.track) {
                    if (meta.embeddedArtworkData.length > 0) {
                        meta.track.artworkHash = [[SILArtworkManager sharedManager] storeArtworkDataIfNeeded:meta.embeddedArtworkData];
                    }
                    if ([[SILDatabase sharedDatabase] upsertTrack:meta.track fileSize:fsize fileMtime:fmtime]) {
                        summary.addedOrUpdatedFiles += 1;
                    } else {
                        summary.failedFiles += 1;
                    }
                } else {
                    summary.failedFiles += 1;
                }
            }

            if (progressBlock) {
                NSString *name = [path lastPathComponent];
                dispatch_async(dispatch_get_main_queue(), ^{
                    progressBlock(i + 1, total, name);
                });
            }
        }
    }
    return summary;
}

- (void)scanLibraryWithProgress:(void (^)(NSInteger processed, NSInteger total, NSString *currentFile))progressBlock
                     completion:(void (^)(SILImportSummary *summary))completionBlock {
    dispatch_async(self.importQueue, ^{
        if (completionBlock) {
            [self.pendingCompletions addObject:[completionBlock copy]];
        }
        if (self.scanning) {
            self.rescanRequested = YES;
            return;
        }
        self.scanning = YES;

        SILImportSummary *finalSummary = nil;
        do {
            self.rescanRequested = NO;
            [self ensureImportDirectoriesExist];
            [self moveInboxAudioToDocumentsMusic];

            NSArray<NSString *> *roots = @[
                [SILFileImporter primaryUSBMusicDirectory],
                [SILFileImporter documentsMusicDirectory]
            ];
            NSArray<NSString *> *audioPaths = [self collectAudioFilesInRoots:roots];
            finalSummary = [self indexAudioPaths:audioPaths forceReindex:NO progressBlock:progressBlock];
            [[SILDatabase sharedDatabase] removeTracksNotInPathSet:[NSSet setWithArray:audioPaths]];
        } while (self.rescanRequested);

        self.scanning = NO;
        NSArray *callbacks = [self.pendingCompletions copy];
        [self.pendingCompletions removeAllObjects];

        dispatch_async(dispatch_get_main_queue(), ^{
            for (void (^cb)(SILImportSummary *) in callbacks) {
                cb(finalSummary);
            }
        });
    });
}

- (NSString *)storeArtworkFromFile:(NSString *)coverPath {
    if (coverPath.length == 0) return nil;
    NSData *data = [NSData dataWithContentsOfFile:coverPath];
    if (data.length == 0) return nil;
    return [[SILArtworkManager sharedManager] storeArtworkDataIfNeeded:data];
}

- (void)importAlbumPaths:(NSArray<NSString *> *)audioPaths
               albumName:(NSString *)albumName
              artistName:(NSString *)artistName
                    year:(NSInteger)year
                  rating:(NSInteger)rating
           coverFilePath:(NSString *)coverFilePath
              completion:(void (^)(SILImportSummary *summary))completionBlock {
    dispatch_async(self.importQueue, ^{
        NSMutableArray<NSString *> *cleanPaths = [NSMutableArray array];
        for (NSString *p in audioPaths) {
            [cleanPaths addObject:[p stringByStandardizingPath]];
        }
        SILImportSummary *summary = [self indexAudioPaths:cleanPaths forceReindex:YES progressBlock:nil];
        NSString *artHash = [self storeArtworkFromFile:coverFilePath];
        [[SILDatabase sharedDatabase] applyBatchMetadataForPaths:cleanPaths
                                                           album:albumName
                                                          artist:artistName
                                                            year:year
                                                          rating:rating
                                                     artworkHash:artHash];
        if (completionBlock) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completionBlock(summary);
            });
        }
    });
}

- (void)importPlaylistPaths:(NSArray<NSString *> *)audioPaths
               playlistName:(NSString *)playlistName
                 artistName:(NSString *)artistName
                     rating:(NSInteger)rating
              coverFilePath:(NSString *)coverFilePath
                 completion:(void (^)(SILImportSummary *summary, NSInteger playlistTrackCount))completionBlock {
    dispatch_async(self.importQueue, ^{
        NSMutableArray<NSString *> *cleanPaths = [NSMutableArray array];
        for (NSString *p in audioPaths) {
            [cleanPaths addObject:[p stringByStandardizingPath]];
        }
        SILImportSummary *summary = [self indexAudioPaths:cleanPaths forceReindex:YES progressBlock:nil];
        NSString *artHash = [self storeArtworkFromFile:coverFilePath];
        if (artistName.length > 0 || rating > 0 || artHash.length > 0) {
            [[SILDatabase sharedDatabase] applyBatchMetadataForPaths:cleanPaths
                                                               album:nil
                                                              artist:artistName
                                                                year:0
                                                              rating:rating
                                                         artworkHash:artHash];
        }

        NSString *plName = playlistName.length > 0 ? playlistName : @"Imported Playlist";
        SILPlaylist *pl = [[SILDatabase sharedDatabase] createPlaylistNamed:plName];
        NSArray<SILTrack *> *tracks = [[SILDatabase sharedDatabase] fetchTracksForFilePaths:cleanPaths];
        if (pl && tracks.count > 0) {
            [[SILDatabase sharedDatabase] replaceTracks:tracks forPlaylistId:pl.playlistId];
        }

        if (completionBlock) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completionBlock(summary, tracks.count);
            });
        }
    });
}

- (void)importAlbumDirectory:(NSString *)dirPath
                   albumName:(NSString *)albumName
                  artistName:(NSString *)artistName
                        year:(NSInteger)year
                      rating:(NSInteger)rating
                  completion:(void (^)(SILImportSummary *summary))completionBlock {
    NSArray<NSString *> *paths = [self collectAudioFilesInRoots:@[dirPath]];
    NSString *resolvedAlbum = albumName.length > 0 ? albumName : [dirPath lastPathComponent];
    [self importAlbumPaths:paths
                 albumName:resolvedAlbum
                artistName:artistName
                      year:year
                    rating:rating
             coverFilePath:nil
                completion:completionBlock];
}

- (NSArray<NSString *> *)parseM3UAtPath:(NSString *)m3uPath {
    NSString *raw = [NSString stringWithContentsOfFile:m3uPath encoding:NSUTF8StringEncoding error:nil];
    if (!raw) {
        raw = [NSString stringWithContentsOfFile:m3uPath encoding:NSISOLatin1StringEncoding error:nil];
    }
    if (!raw) return @[];

    NSString *baseDir = [m3uPath stringByDeletingLastPathComponent];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSMutableArray<NSString *> *paths = [NSMutableArray array];

    for (NSString *line in [raw componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]]) {
        NSString *trimmed = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (trimmed.length == 0 || [trimmed hasPrefix:@"#"]) continue;
        NSString *normalized = [trimmed stringByReplacingOccurrencesOfString:@"\\" withString:@"/"];
        NSString *candidate = [normalized hasPrefix:@"/"] ? normalized : [baseDir stringByAppendingPathComponent:normalized];
        if ([fm fileExistsAtPath:candidate] && [SILFLACMetadataReader isSupportedAudioExtension:candidate.pathExtension]) {
            [paths addObject:[candidate stringByStandardizingPath]];
        }
    }
    return paths;
}

- (void)importPlaylistFromPath:(NSString *)dirOrM3UPath
                  playlistName:(NSString *)playlistName
                        rating:(NSInteger)rating
                    completion:(void (^)(SILImportSummary *summary, NSInteger playlistTrackCount))completionBlock {
    NSString *ext = [dirOrM3UPath.pathExtension lowercaseString];
    NSArray<NSString *> *paths = ([ext isEqualToString:@"m3u"] || [ext isEqualToString:@"m3u8"])
        ? [self parseM3UAtPath:dirOrM3UPath]
        : [self collectAudioFilesInRoots:@[dirOrM3UPath]];
    NSString *resolvedName = playlistName.length > 0 ? playlistName : [[dirOrM3UPath lastPathComponent] stringByDeletingPathExtension];
    [self importPlaylistPaths:paths
                 playlistName:resolvedName
                   artistName:nil
                       rating:rating
                coverFilePath:nil
                   completion:completionBlock];
}

@end
