#import <Foundation/Foundation.h>
#import "Library/SILModels.h"

@interface SILFLACMetadataResult : NSObject
@property (strong, nonatomic) SILTrack *track;
@property (strong, nonatomic) NSData *embeddedArtworkData;
@end

@interface SILFLACMetadataReader : NSObject
+ (NSSet<NSString *> *)supportedAudioExtensions;
+ (BOOL)isSupportedAudioExtension:(NSString *)extension;
+ (SILFLACMetadataResult *)readMetadataFromFileAtPath:(NSString *)filePath;
@end
