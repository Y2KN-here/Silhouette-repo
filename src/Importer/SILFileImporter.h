#import <Foundation/Foundation.h>

@interface SILImportSummary : NSObject
@property (assign, nonatomic) NSInteger scannedFiles;
@property (assign, nonatomic) NSInteger addedOrUpdatedFiles;
@property (assign, nonatomic) NSInteger skippedUnchangedFiles;
@end

@interface SILFileImporter : NSObject

+ (instancetype)sharedImporter;
+ (NSString *)primaryUSBMusicDirectory;
+ (NSString *)documentsMusicDirectory;

- (void)ensureImportDirectoriesExist;
- (void)scanLibraryWithProgress:(void (^)(NSInteger processed, NSInteger total, NSString *currentFile))progressBlock
                     completion:(void (^)(SILImportSummary *summary))completionBlock;

@end
