#import "SILModels.h"

@implementation SILTrack

- (NSString *)formattedDuration {
    NSInteger totalSeconds = (NSInteger)llround(MAX(0.0, self.duration));
    NSInteger minutes = totalSeconds / 60;
    NSInteger seconds = totalSeconds % 60;
    return [NSString stringWithFormat:@"%ld:%02ld", (long)minutes, (long)seconds];
}

- (NSString *)audioFormatBadge {
    if (self.sampleRate <= 0 || self.bitsPerSample <= 0) {
        return @"FLAC";
    }
    double khz = (double)self.sampleRate / 1000.0;
    if (fmod(khz, 1.0) == 0.0) {
        return [NSString stringWithFormat:@"FLAC %ld/%ld", (long)self.bitsPerSample, (long)khz];
    }
    return [NSString stringWithFormat:@"FLAC %ld/%.1f", (long)self.bitsPerSample, khz];
}

@end

@implementation SILAlbum
@end

@implementation SILArtist
@end

@implementation SILPlaylist
@end
