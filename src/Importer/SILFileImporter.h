#import <Foundation/Foundation.h>

@interface SILImportSummary : NSObject
@property (assign, nonatomic) NSInteger scannedFiles;
@property (assign, nonatomic) NSInteger addedOrUpdatedFiles;
@property (assign, nonatomic) NSInteger skippedUnchangedFiles;
@property (assign, nonatomic) NSInteger failedFiles;
@end

@interface SILFileImporter : NSObject

+ (instancetype)sharedImporter;
+ (NSString *)primaryUSBMusicDirectory;
+ (NSString *)documentsMusicDirectory;
+ (NSString *)writableWiFiImportDirectory;

- (void)ensureImportDirectoriesExist;
- (NSArray<NSString *> *)discoverImportableDirectories;
- (NSArray<NSString *> *)discoverM3UPlaylists;

- (void)scanLibraryWithProgress:(void (^)(NSInteger processed, NSInteger total, NSString *currentFile))progressBlock
                     completion:(void (^)(SILImportSummary *summary))completionBlock;

- (void)importAlbumPaths:(NSArray<NSString *> *)audioPaths
               albumName:(NSString *)albumName
              artistName:(NSString *)artistName
                    year:(NSInteger)year
                  rating:(NSInteger)rating
           coverFilePath:(NSString *)coverFilePath
              completion:(void (^)(SILImportSummary *summary))completionBlock;

- (void)importPlaylistPaths:(NSArray<NSString *> *)audioPaths
               playlistName:(NSString *)playlistName
                 artistName:(NSString *)artistName
                     rating:(NSInteger)rating
              coverFilePath:(NSString *)coverFilePath
                 completion:(void (^)(SILImportSummary *summary, NSInteger playlistTrackCount))completionBlock;

- (void)importAlbumDirectory:(NSString *)dirPath
                   albumName:(NSString *)albumName
                  artistName:(NSString *)artistName
                        year:(NSInteger)year
                      rating:(NSInteger)rating
                  completion:(void (^)(SILImportSummary *summary))completionBlock;

- (void)importPlaylistFromPath:(NSString *)dirOrM3UPath
                  playlistName:(NSString *)playlistName
                        rating:(NSInteger)rating
                    completion:(void (^)(SILImportSummary *summary, NSInteger playlistTrackCount))completionBlock;

@end
