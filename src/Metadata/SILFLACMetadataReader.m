#import "SILFLACMetadataReader.h"
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <CoreMedia/CoreMedia.h>

#ifdef SIL_HAS_LIBFLAC
#import <FLAC/metadata.h>
#endif

@implementation SILFLACMetadataResult
@end

@implementation SILFLACMetadataReader

+ (NSSet<NSString *> *)supportedAudioExtensions {
    static NSSet<NSString *> *exts = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        exts = [NSSet setWithObjects:@"flac", @"mp3", @"aac", @"m4a", @"alac", @"wav", nil];
    });
    return exts;
}

+ (BOOL)isSupportedAudioExtension:(NSString *)extension {
    if (extension.length == 0) return NO;
    return [[self supportedAudioExtensions] containsObject:[extension lowercaseString]];
}

+ (NSInteger)parseLeadingInteger:(NSString *)str {
    if (str.length == 0) return 0;
    return [str integerValue];
}

+ (NSInteger)parseYearFromString:(NSString *)str {
    if (str.length < 4) return 0;
    return [[str substringToIndex:4] integerValue];
}

+ (NSInteger)parseRatingFromString:(NSString *)str {
    if (str.length == 0) return 0;
    double val = [str doubleValue];
    if (val > 0.0 && val <= 1.0 && [str rangeOfString:@"."].location != NSNotFound) {
        return MAX(1, MIN(5, (NSInteger)llround(val * 5.0)));
    }
    if (val > 5.0 && val <= 100.0) {
        return MAX(1, MIN(5, (NSInteger)llround(val / 20.0)));
    }
    return MAX(0, MIN(5, (NSInteger)llround(val)));
}

+ (NSData *)findFolderArtworkDataNearFile:(NSString *)filePath {
    NSString *dir = [filePath stringByDeletingLastPathComponent];
    if (dir.length == 0) return nil;
    NSFileManager *fm = [NSFileManager defaultManager];

    NSArray<NSString *> *preferred = @[
        @"cover.jpg", @"cover.jpeg", @"cover.png",
        @"folder.jpg", @"folder.jpeg", @"folder.png",
        @"front.jpg", @"front.jpeg", @"front.png",
        @"artwork.jpg", @"artwork.jpeg", @"artwork.png"
    ];
    for (NSString *name in preferred) {
        NSString *p = [dir stringByAppendingPathComponent:name];
        if ([fm fileExistsAtPath:p]) {
            NSData *d = [NSData dataWithContentsOfFile:p];
            if (d.length > 0) return d;
        }
    }

    NSArray<NSString *> *items = [fm contentsOfDirectoryAtPath:dir error:nil];
    for (NSString *item in items) {
        NSString *ext = [item.pathExtension lowercaseString];
        if ([ext isEqualToString:@"jpg"] || [ext isEqualToString:@"jpeg"] || [ext isEqualToString:@"png"]) {
            NSData *d = [NSData dataWithContentsOfFile:[dir stringByAppendingPathComponent:item]];
            if (d.length > 0) return d;
        }
    }
    return nil;
}

+ (SILFLACMetadataResult *)readMetadataFromFileAtPath:(NSString *)filePath {
    if (filePath.length == 0) return nil;
    NSString *ext = [filePath.pathExtension lowercaseString];
    if (![self isSupportedAudioExtension:ext]) return nil;

    SILTrack *track = [[SILTrack alloc] init];
    track.filePath = filePath;
    track.discNumber = 1;
    track.channels = 2;
    track.sampleRate = 44100;
    track.bitsPerSample = 0;

    NSData *artData = nil;

    if ([ext isEqualToString:@"flac"]) {
        track.codec = @"FLAC";
        track.bitsPerSample = 16;
        artData = [self populateFLACTrack:track fromPath:filePath];
    } else {
        artData = [self populateAVAndExtAudioTrack:track fromPath:filePath extension:ext];
    }

    if (!artData || artData.length == 0) {
        artData = [self findFolderArtworkDataNearFile:filePath];
    }

    // Sensible fallbacks for untagged audio files
    if (track.title.length == 0) {
        track.title = [[filePath lastPathComponent] stringByDeletingPathExtension];
    }
    if (track.album.length == 0) {
        NSString *parent = [[filePath stringByDeletingLastPathComponent] lastPathComponent];
        track.album = (parent.length > 0 && ![parent isEqualToString:@"Music"] && ![parent isEqualToString:@"WiFi-Import"])
            ? parent
            : @"Unknown Album";
    }
    if (track.artist.length == 0) {
        track.artist = track.albumArtist.length > 0 ? track.albumArtist : @"Unknown Artist";
    }
    if (track.albumArtist.length == 0) {
        track.albumArtist = track.artist;
    }

    SILFLACMetadataResult *res = [[SILFLACMetadataResult alloc] init];
    res.track = track;
    res.embeddedArtworkData = artData;
    return res;
}

+ (NSData *)populateFLACTrack:(SILTrack *)track fromPath:(NSString *)filePath {
    NSData *artData = nil;
#ifdef SIL_HAS_LIBFLAC
    FLAC__Metadata_Chain *chain = FLAC__metadata_chain_new();
    if (!chain) return nil;

    if (FLAC__metadata_chain_read(chain, filePath.fileSystemRepresentation)) {
        FLAC__Metadata_Iterator *iter = FLAC__metadata_iterator_new();
        if (iter) {
            FLAC__metadata_iterator_init(iter, chain);
            NSData *fallbackPicture = nil;

            do {
                FLAC__StreamMetadata *block = FLAC__metadata_iterator_get_block(iter);
                if (!block) continue;

                if (block->type == FLAC__METADATA_TYPE_STREAMINFO) {
                    const FLAC__StreamMetadata_StreamInfo *si = &block->data.stream_info;
                    if (si->sample_rate > 0) {
                        track.sampleRate = (NSInteger)si->sample_rate;
                        track.duration = (double)si->total_samples / (double)si->sample_rate;
                    }
                    if (si->bits_per_sample > 0) track.bitsPerSample = (NSInteger)si->bits_per_sample;
                    if (si->channels > 0) track.channels = (NSInteger)si->channels;
                } else if (block->type == FLAC__METADATA_TYPE_VORBIS_COMMENT) {
                    const FLAC__StreamMetadata_VorbisComment *vc = &block->data.vorbis_comment;
                    for (FLAC__uint32 i = 0; i < vc->num_comments; i++) {
                        const FLAC__StreamMetadata_VorbisComment_Entry *entry = &vc->comments[i];
                        if (!entry->entry || entry->length == 0) continue;
                        NSString *raw = [[NSString alloc] initWithBytes:entry->entry
                                                                 length:entry->length
                                                               encoding:NSUTF8StringEncoding];
                        if (!raw) continue;
                        NSRange eq = [raw rangeOfString:@"="];
                        if (eq.location == NSNotFound) continue;

                        NSString *key = [[raw substringToIndex:eq.location] uppercaseString];
                        NSString *val = [[raw substringFromIndex:eq.location + 1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                        if (val.length == 0) continue;

                        if ([key isEqualToString:@"TITLE"]) track.title = val;
                        else if ([key isEqualToString:@"ARTIST"]) track.artist = val;
                        else if ([key isEqualToString:@"ALBUMARTIST"] || [key isEqualToString:@"ALBUM ARTIST"]) track.albumArtist = val;
                        else if ([key isEqualToString:@"ALBUM"]) track.album = val;
                        else if ([key isEqualToString:@"GENRE"]) track.genre = val;
                        else if ([key isEqualToString:@"TRACKNUMBER"]) track.trackNumber = [self parseLeadingInteger:val];
                        else if ([key isEqualToString:@"DISCNUMBER"]) track.discNumber = MAX(1, [self parseLeadingInteger:val]);
                        else if ([key isEqualToString:@"DATE"] || [key isEqualToString:@"YEAR"]) track.year = [self parseYearFromString:val];
                        else if ([key isEqualToString:@"RATING"] || [key isEqualToString:@"FMPS_RATING"]) track.rating = [self parseRatingFromString:val];
                    }
                } else if (block->type == FLAC__METADATA_TYPE_PICTURE) {
                    const FLAC__StreamMetadata_Picture *pic = &block->data.picture;
                    if (pic->data && pic->data_length > 0) {
                        if (pic->type == FLAC__STREAM_METADATA_PICTURE_TYPE_FRONT_COVER && !artData) {
                            artData = [NSData dataWithBytes:pic->data length:pic->data_length];
                        } else if (!fallbackPicture) {
                            fallbackPicture = [NSData dataWithBytes:pic->data length:pic->data_length];
                        }
                    }
                }
            } while (FLAC__metadata_iterator_next(iter));

            if (!artData) artData = fallbackPicture;
            FLAC__metadata_iterator_delete(iter);
        }
    }
    FLAC__metadata_chain_delete(chain);
#endif
    return artData;
}

+ (NSData *)populateAVAndExtAudioTrack:(SILTrack *)track fromPath:(NSString *)filePath extension:(NSString *)ext {
    NSURL *url = [NSURL fileURLWithPath:filePath];

    // 1. Inspect audio stream format & length via ExtAudioFile
    ExtAudioFileRef extFile = NULL;
    if (ExtAudioFileOpenURL((__bridge CFURLRef)url, &extFile) == noErr && extFile) {
        AudioStreamBasicDescription fmt = {0};
        UInt32 sz = sizeof(fmt);
        if (ExtAudioFileGetProperty(extFile, kExtAudioFileProperty_FileDataFormat, &sz, &fmt) == noErr) {
            if (fmt.mSampleRate > 0) track.sampleRate = (NSInteger)fmt.mSampleRate;
            if (fmt.mChannelsPerFrame > 0) track.channels = (NSInteger)fmt.mChannelsPerFrame;
            if (fmt.mBitsPerChannel > 0) track.bitsPerSample = (NSInteger)fmt.mBitsPerChannel;

            if (fmt.mFormatID == kAudioFormatAppleLossless) track.codec = @"ALAC";
            else if (fmt.mFormatID == kAudioFormatMPEGLayer3) track.codec = @"MP3";
            else if (fmt.mFormatID == kAudioFormatMPEG4AAC || fmt.mFormatID == kAudioFormatMPEG4AAC_HE) track.codec = @"AAC";
            else if (fmt.mFormatID == kAudioFormatLinearPCM) track.codec = @"WAV";
            else track.codec = [ext uppercaseString];

            SInt64 totalFrames = 0;
            UInt32 fsz = sizeof(totalFrames);
            if (ExtAudioFileGetProperty(extFile, kExtAudioFileProperty_FileLengthFrames, &fsz, &totalFrames) == noErr &&
                totalFrames > 0 && fmt.mSampleRate > 0) {
                track.duration = (double)totalFrames / fmt.mSampleRate;
            }
        }
        ExtAudioFileDispose(extFile);
    }

    if (track.codec.length == 0) {
        if ([ext isEqualToString:@"m4a"]) track.codec = @"AAC";
        else track.codec = [ext uppercaseString];
    }

    // 2. Inspect ID3 / MP4 / WAV tags + artwork via AVURLAsset
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:url options:nil];
    if (track.duration <= 0.0) {
        double d = CMTimeGetSeconds(asset.duration);
        if (!isnan(d) && d > 0.0) track.duration = d;
    }

    NSData *artData = nil;
    for (AVMetadataItem *item in asset.commonMetadata) {
        NSString *ck = item.commonKey;
        if ([ck isEqualToString:AVMetadataCommonKeyTitle] && track.title.length == 0) {
            track.title = item.stringValue;
        } else if ([ck isEqualToString:AVMetadataCommonKeyArtist] && track.artist.length == 0) {
            track.artist = item.stringValue;
        } else if ([ck isEqualToString:AVMetadataCommonKeyAuthor] && track.albumArtist.length == 0) {
            track.albumArtist = item.stringValue;
        } else if ([ck isEqualToString:AVMetadataCommonKeyAlbumName] && track.album.length == 0) {
            track.album = item.stringValue;
        } else if ([ck isEqualToString:AVMetadataCommonKeyCreationDate] && track.year == 0) {
            track.year = [self parseYearFromString:item.stringValue];
        } else if ([ck isEqualToString:AVMetadataCommonKeyArtwork] && !artData) {
            artData = item.dataValue;
        }
    }

    // Read format-specific tags (track number, disc number, album artist, genre, rating)
    for (NSString *fmt in asset.availableMetadataFormats) {
        NSArray<AVMetadataItem *> *items = [asset metadataForFormat:fmt];
        for (AVMetadataItem *item in items) {
            NSString *keyStr = [item.key isKindOfClass:[NSString class]] ? (NSString *)item.key : [item.key description];
            if (!keyStr) continue;
            NSString *upper = [keyStr uppercaseString];

            if ([upper isEqualToString:@"TRCK"] || [upper rangeOfString:@"TRKN"].location != NSNotFound) {
                if (item.numberValue && item.numberValue.integerValue > 0) {
                    track.trackNumber = item.numberValue.integerValue;
                } else if (item.stringValue.length > 0) {
                    track.trackNumber = [self parseLeadingInteger:item.stringValue];
                } else if (item.dataValue.length >= 4) {
                    const uint8_t *b = (const uint8_t *)item.dataValue.bytes;
                    uint16_t tn = ((uint16_t)b[2] << 8) | b[3];
                    if (tn > 0) track.trackNumber = tn;
                }
            } else if ([upper isEqualToString:@"TPOS"] || [upper rangeOfString:@"DISK"].location != NSNotFound) {
                if (item.numberValue && item.numberValue.integerValue > 0) {
                    track.discNumber = item.numberValue.integerValue;
                } else if (item.stringValue.length > 0) {
                    track.discNumber = MAX(1, [self parseLeadingInteger:item.stringValue]);
                } else if (item.dataValue.length >= 4) {
                    const uint8_t *b = (const uint8_t *)item.dataValue.bytes;
                    uint16_t dn = ((uint16_t)b[2] << 8) | b[3];
                    if (dn > 0) track.discNumber = dn;
                }
            } else if ([upper isEqualToString:@"TPE2"] || [upper rangeOfString:@"AART"].location != NSNotFound) {
                if (item.stringValue.length > 0) track.albumArtist = item.stringValue;
            } else if ([upper isEqualToString:@"TCON"] || [upper rangeOfString:@"GEN"].location != NSNotFound) {
                if (item.stringValue.length > 0 && track.genre.length == 0) track.genre = item.stringValue;
            } else if ([upper isEqualToString:@"TYER"] || [upper isEqualToString:@"TDRC"] || [upper rangeOfString:@"DAY"].location != NSNotFound) {
                if (track.year == 0 && item.stringValue.length >= 4) track.year = [self parseYearFromString:item.stringValue];
            }
        }
    }

    return artData;
}

@end
