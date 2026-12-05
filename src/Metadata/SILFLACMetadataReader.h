#import <Foundation/Foundation.h>
#import "Library/SILModels.h"

@interface SILFLACMetadataResult : NSObject
@property (strong, nonatomic) SILTrack *track;
@property (strong, nonatomic) NSData *embeddedArtworkData;
@end

@interface SILFLACMetadataReader : NSObject
+ (SILFLACMetadataResult *)readMetadataFromFileAtPath:(NSString *)filePath;
@end
