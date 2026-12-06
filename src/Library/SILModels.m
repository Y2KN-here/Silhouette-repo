#import "SILModels.h"

@implementation SILTrack

- (NSString *)formattedDuration {
    NSInteger totalSeconds = (NSInteger)llround(MAX(0.0, self.duration));
    NSInteger minutes = totalSeconds / 60;
    NSInteger seconds = totalSeconds % 60;
    return [NSString stringWithFormat:@"%ld:%02ld", (long)minutes, (long)seconds];
}

- (NSString *)audioFormatBadge {
    NSString *fmt = self.codec.length > 0 ? self.codec : @"AUDIO";
    if (self.sampleRate <= 0) {
        return fmt;
    }
    double khz = (double)self.sampleRate / 1000.0;
    NSString *khzStr = (fmod(khz, 1.0) == 0.0)
        ? [NSString stringWithFormat:@"%ld", (long)khz]
        : [NSString stringWithFormat:@"%.1f", khz];
    if (self.bitsPerSample > 0) {
        return [NSString stringWithFormat:@"%@ %ld/%@", fmt, (long)self.bitsPerSample, khzStr];
    }
    return [NSString stringWithFormat:@"%@ %@k", fmt, khzStr];
}

@end

@implementation SILAlbum
@end

@implementation SILArtist
@end

@implementation SILPlaylist
@end
