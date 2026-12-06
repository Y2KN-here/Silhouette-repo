#import <Foundation/Foundation.h>

@interface SILTrack : NSObject
@property (assign, nonatomic) int64_t trackId;
@property (copy, nonatomic) NSString *filePath;
@property (copy, nonatomic) NSString *codec;
@property (copy, nonatomic) NSString *title;
@property (copy, nonatomic) NSString *artist;
@property (copy, nonatomic) NSString *albumArtist;
@property (copy, nonatomic) NSString *album;
@property (copy, nonatomic) NSString *genre;
@property (assign, nonatomic) NSInteger trackNumber;
@property (assign, nonatomic) NSInteger discNumber;
@property (assign, nonatomic) NSInteger year;
@property (assign, nonatomic) NSInteger rating; // 0..5
@property (assign, nonatomic) NSTimeInterval duration;
@property (assign, nonatomic) NSInteger sampleRate;
@property (assign, nonatomic) NSInteger bitsPerSample;
@property (assign, nonatomic) NSInteger channels;
@property (assign, nonatomic) NSInteger playCount;
@property (assign, nonatomic) NSTimeInterval lastPlayedTimestamp;
@property (copy, nonatomic) NSString *artworkHash;

- (NSString *)formattedDuration;
- (NSString *)audioFormatBadge;
@end

@interface SILAlbum : NSObject
@property (copy, nonatomic) NSString *albumId;
@property (copy, nonatomic) NSString *title;
@property (copy, nonatomic) NSString *artist;
@property (assign, nonatomic) NSInteger year;
@property (assign, nonatomic) NSInteger trackCount;
@property (copy, nonatomic) NSString *artworkHash;
@end

@interface SILArtist : NSObject
@property (copy, nonatomic) NSString *name;
@property (assign, nonatomic) NSInteger albumCount;
@property (assign, nonatomic) NSInteger trackCount;
@property (copy, nonatomic) NSString *artworkHash;
@end

@interface SILPlaylist : NSObject
@property (assign, nonatomic) int64_t playlistId;
@property (copy, nonatomic) NSString *name;
@property (assign, nonatomic) NSInteger trackCount;
@property (assign, nonatomic) NSTimeInterval createdAt;
@end
