#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "Library/SILModels.h"

extern NSString *const SILLibraryDidChangeNotification;
extern NSString *const SILPlaybackStateDidChangeNotification;
extern NSString *const SILPlaybackTimeDidChangeNotification;

@class SILImportSummary;

@interface SILLibraryService : NSObject

+ (instancetype)sharedService;

@property (readonly, nonatomic) NSArray<SILAlbum *> *albums;
@property (readonly, nonatomic) NSArray<SILArtist *> *artists;
@property (readonly, nonatomic) NSArray<SILTrack *> *tracks;
@property (readonly, nonatomic) NSArray<SILTrack *> *recentlyPlayedTracks;
@property (readonly, nonatomic) NSArray<SILAlbum *> *recentlyPlayedAlbums;
@property (readonly, nonatomic) NSArray<SILPlaylist *> *playlists;
@property (readonly, nonatomic) NSMutableArray<SILTrack *> *queueTracks;

@property (assign, nonatomic) NSInteger currentQueueIndex;
@property (assign, nonatomic) BOOL isPlaying;
@property (assign, nonatomic) NSTimeInterval currentTime;
@property (assign, nonatomic) BOOL shuffleEnabled;
@property (assign, nonatomic) NSInteger repeatMode; // 0=Off, 1=All, 2=One
@property (assign, nonatomic) BOOL alwaysOnScreen;
@property (readonly, nonatomic) BOOL demoModeActive;

- (void)initializeStorageAndReload;
- (void)reloadLibraryFromDisk;
- (void)rescanLibraryWithProgress:(void (^)(NSInteger processed, NSInteger total, NSString *currentFile))progressBlock
                       completion:(void (^)(SILImportSummary *summary))completionBlock;
- (void)setRating:(NSInteger)rating forTrack:(SILTrack *)track;

- (SILTrack *)currentTrack;
- (NSArray<SILTrack *> *)tracksForAlbum:(SILAlbum *)album;
- (NSArray<SILAlbum *> *)albumsForArtist:(SILArtist *)artist;
- (UIImage *)artworkForHash:(NSString *)artworkHash title:(NSString *)fallbackTitle size:(CGSize)size;

- (void)toggleDemoPreviewTracks:(BOOL)enabled;
- (void)playTrackAtQueueIndex:(NSInteger)index;
- (void)playAlbum:(SILAlbum *)album startingAtIndex:(NSInteger)index;
- (void)shuffleAlbum:(SILAlbum *)album;
- (void)playTracks:(NSArray<SILTrack *> *)tracks startingAtIndex:(NSInteger)index;
- (void)enqueueTrackNext:(SILTrack *)track;
- (void)enqueueTrackAtEnd:(SILTrack *)track;
- (void)removeQueueTrackAtIndex:(NSInteger)index;
- (void)clearQueue;

- (void)togglePlayPause;
- (void)seekToTime:(NSTimeInterval)seconds;
- (void)nextTrack;
- (void)previousTrack;
- (void)moveQueueTrackFromIndex:(NSInteger)fromIndex toIndex:(NSInteger)toIndex;

- (void)createPlaylistNamed:(NSString *)name;
- (void)renamePlaylist:(SILPlaylist *)playlist toName:(NSString *)name;
- (void)deletePlaylist:(SILPlaylist *)playlist;
- (NSArray<SILTrack *> *)tracksForPlaylist:(SILPlaylist *)playlist;
- (void)updateTracks:(NSArray<SILTrack *> *)tracks forPlaylist:(SILPlaylist *)playlist;

@end
