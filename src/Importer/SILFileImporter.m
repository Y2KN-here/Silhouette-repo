#import "SILFileImporter.h"
#import "Database/SILDatabase.h"
#import "Metadata/SILFLACMetadataReader.h"
#import "Artwork/SILArtworkManager.h"

@implementation SILImportSummary
@end

@interface SILFileImporter ()
@property (strong, nonatomic) dispatch_queue_t importQueue;
@property (assign, nonatomic) BOOL scanning;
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

- (void)ensureImportDirectoriesExist {
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm createDirectoryAtPath:[SILFileImporter primaryUSBMusicDirectory] withIntermediateDirectories:YES attributes:nil error:nil];
    [fm createDirectoryAtPath:[SILFileImporter documentsMusicDirectory] withIntermediateDirectories:YES attributes:nil error:nil];
}

- (void)moveInboxFLACsToDocumentsMusic {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *inbox = [docs stringByAppendingPathComponent:@"Inbox"];
    if (![fm fileExistsAtPath:inbox]) return;

    NSString *destDir = [[SILFileImporter documentsMusicDirectory] stringByAppendingPathComponent:@"Inbox"];
    [fm createDirectoryAtPath:destDir withIntermediateDirectories:YES attributes:nil error:nil];

    NSArray<NSString *> *items = [fm contentsOfDirectoryAtPath:inbox error:nil];
    for (NSString *name in items) {
        if ([[name.pathExtension lowercaseString] isEqualToString:@"flac"]) {
            NSString *src = [inbox stringByAppendingPathComponent:name];
            NSString *dst = [destDir stringByAppendingPathComponent:name];
            if ([fm fileExistsAtPath:dst]) {
                [fm removeItemAtPath:dst error:nil];
            }
            [fm moveItemAtPath:src toPath:dst error:nil];
        }
    }
}

- (NSArray<NSString *> *)collectFLACFilesInRoots:(NSArray<NSString *> *)roots {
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
            if ([[rel.pathExtension lowercaseString] isEqualToString:@"flac"]) {
                NSString *full = [[root stringByAppendingPathComponent:rel] stringByStandardizingPath];
                if (![seen containsObject:full]) {
                    [seen addObject:full];
                    [files addObject:full];
                }
            }
        }
    }
    return files;
}

- (void)scanLibraryWithProgress:(void (^)(NSInteger processed, NSInteger total, NSString *currentFile))progressBlock
                     completion:(void (^)(SILImportSummary *summary))completionBlock {
    dispatch_async(self.importQueue, ^{
        if (self.scanning) return;
        self.scanning = YES;

        [self ensureImportDirectoriesExist];
        [self moveInboxFLACsToDocumentsMusic];

        NSArray<NSString *> *roots = @[
            [SILFileImporter primaryUSBMusicDirectory],
            [SILFileImporter documentsMusicDirectory]
        ];
        NSArray<NSString *> *flacPaths = [self collectFLACFilesInRoots:roots];
        NSDictionary<NSString *, NSArray<NSNumber *> *> *existing = [[SILDatabase sharedDatabase] indexedFileSignatures];

        NSFileManager *fm = [NSFileManager defaultManager];
        NSMutableSet<NSString *> *validSet = [NSMutableSet setWithArray:flacPaths];
        SILImportSummary *summary = [[SILImportSummary alloc] init];
        summary.scannedFiles = flacPaths.count;

        NSInteger total = flacPaths.count;
        for (NSInteger i = 0; i < total; i++) {
            @autoreleasepool {
                NSString *path = flacPaths[i];
                NSDictionary *attrs = [fm attributesOfItemAtPath:path error:nil];
                int64_t fsize = [attrs[NSFileSize] longLongValue];
                NSTimeInterval fmtime = [attrs[NSFileModificationDate] timeIntervalSince1970];

                NSArray<NSNumber *> *sig = existing[path];
                if (sig && sig.count == 2 &&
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
                        }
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

        [[SILDatabase sharedDatabase] removeTracksNotInPathSet:validSet];
        self.scanning = NO;

        if (completionBlock) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completionBlock(summary);
            });
        }
    });
}

@end
