#import "SILFLACMetadataReader.h"

#ifdef SIL_HAS_LIBFLAC
#import <FLAC/metadata.h>
#endif

@implementation SILFLACMetadataResult
@end

@implementation SILFLACMetadataReader

+ (NSInteger)parseLeadingInteger:(NSString *)str {
    if (str.length == 0) return 0;
    return [str integerValue];
}

+ (NSInteger)parseYearFromString:(NSString *)str {
    if (str.length < 4) return 0;
    return [[str substringToIndex:4] integerValue];
}

+ (SILFLACMetadataResult *)readMetadataFromFileAtPath:(NSString *)filePath {
    if (filePath.length == 0) return nil;

    SILTrack *track = [[SILTrack alloc] init];
    track.filePath = filePath;
    track.discNumber = 1;
    track.channels = 2;
    track.sampleRate = 44100;
    track.bitsPerSample = 16;

    NSData *artData = nil;

#ifdef SIL_HAS_LIBFLAC
    FLAC__Metadata_Chain *chain = FLAC__metadata_chain_new();
    if (!chain) return nil;

    if (!FLAC__metadata_chain_read(chain, filePath.fileSystemRepresentation)) {
        FLAC__metadata_chain_delete(chain);
        return nil;
    }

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
                if (si->bits_per_sample > 0) {
                    track.bitsPerSample = (NSInteger)si->bits_per_sample;
                }
                if (si->channels > 0) {
                    track.channels = (NSInteger)si->channels;
                }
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

        if (!artData) {
            artData = fallbackPicture;
        }
        FLAC__metadata_iterator_delete(iter);
    }
    FLAC__metadata_chain_delete(chain);
#endif

    // Sensible fallbacks for untagged FLAC files
    if (track.title.length == 0) {
        track.title = [[filePath lastPathComponent] stringByDeletingPathExtension];
    }
    if (track.album.length == 0) {
        NSString *parent = [[filePath stringByDeletingLastPathComponent] lastPathComponent];
        track.album = (parent.length > 0 && ![parent isEqualToString:@"Music"]) ? parent : @"Unknown Album";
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

@end
