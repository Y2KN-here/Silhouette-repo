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
- (void)updateRating:(NSInteger)rating forTrackId:(int64_t)trackId;
- (void)applyBatchMetadataForPaths:(NSArray<NSString *> *)filePaths
                             album:(NSString *)album
                            artist:(NSString *)artist
                              year:(NSInteger)year
                            rating:(NSInteger)rating
                       artworkHash:(NSString *)artworkHash;
- (NSArray<SILTrack *> *)fetchTracksForFilePaths:(NSArray<NSString *> *)filePaths;

- (NSArray<SILPlaylist *> *)fetchAllPlaylists;
- (SILPlaylist *)createPlaylistNamed:(NSString *)name;
- (void)renamePlaylistId:(int64_t)playlistId toName:(NSString *)name;
- (void)deletePlaylistId:(int64_t)playlistId;
- (void)addTrackId:(int64_t)trackId toPlaylistId:(int64_t)playlistId;
- (void)replaceTracks:(NSArray<SILTrack *> *)tracks forPlaylistId:(int64_t)playlistId;
- (NSArray<SILTrack *> *)fetchTracksForPlaylistId:(int64_t)playlistId;

- (void)saveQueueTracks:(NSArray<SILTrack *> *)tracks currentIndex:(NSInteger)currentIndex;
- (NSArray<SILTrack *> *)fetchSavedQueueTracksWithCurrentIndex:(NSInteger *)outCurrentIndex;

- (void)setStringValue:(NSString *)value forMetaKey:(NSString *)key;
- (NSString *)stringValueForMetaKey:(NSString *)key;

@end
