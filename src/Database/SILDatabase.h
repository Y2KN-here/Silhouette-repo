#import <Foundation/Foundation.h>
#import "Library/SILModels.h"

@interface SILDatabase : NSObject

+ (instancetype)sharedDatabase;
- (BOOL)openAtPath:(NSString *)dbPath;

- (NSDictionary<NSString *, NSArray<NSNumber *> *> *)indexedFileSignatures;
- (BOOL)upsertTrack:(SILTrack *)track fileSize:(int64_t)fileSize fileMtime:(NSTimeInterval)mtime;
- (void)removeTracksNotInPathSet:(NSSet<NSString *> *)validPaths;

- (NSArray<SILTrack *> *)fetchAllTracks;
- (NSArray<SILTrack *> *)fetchRecentlyPlayedTracksWithLimit:(NSInteger)limit;
- (void)incrementPlayCountForTrackId:(int64_t)trackId atTimestamp:(NSTimeInterval)ts;

- (NSArray<SILPlaylist *> *)fetchAllPlaylists;
- (SILPlaylist *)createPlaylistNamed:(NSString *)name;
- (void)addTrackId:(int64_t)trackId toPlaylistId:(int64_t)playlistId;
- (NSArray<SILTrack *> *)fetchTracksForPlaylistId:(int64_t)playlistId;

@end
