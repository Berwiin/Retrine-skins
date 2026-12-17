// BiniLyrics, the widest of the sources that serve Apple Music's own TTML: over a million recordings,
// word timed, and no key to ask for. Ask lrc.red directly: cross-host redirects are not followed.
// It files each TTML under the
// recording's ISRC: with Spotify's ISRC for the track, that file is asked for first, the exact recording.
// Else, or when it has none, the search by title, artist and length, so it needs a source before it in
// the order — or the player — to have named the track. The search answers with metadata and a link; the
// TTML itself is a second request, to a plain file host.
#import "Core/SGCore.h"
#import "Shared/Haptics/Haptics.h"
#import "LyricsSources.h"
#import "LyricsHosts.h"

static NSString *const kAPI = @"https://lrc.red/api/v1";
static NSURL *recordingURL(NSString *isrc, NSString *suffix) {
    return [NSURL URLWithString:[NSString stringWithFormat:@"https://lrc.red/s/%@%@", isrc, suffix]];
}
// A recording is only taken when its length is this close to the track's, so the words fall on the
// same beat. The search is by name, and a live or sped up cut of the same song is a different take.
static const NSInteger kLengthSlack = 4;

// The best of what the search found: word timing wins over line timing, then the closest length.
static NSDictionary *bestOf(id results, SGLyricsQuery *query) {
    NSInteger seconds = query.seconds;
    NSDictionary *best = nil;
    BOOL bestWordTimed = NO;
    NSInteger bestOff = NSIntegerMax;
    for (NSDictionary *found in [results isKindOfClass:NSArray.class] ? results : @[]) {
        if (![found isKindOfClass:NSDictionary.class] || ![found[@"lyricsUrl"] isKindOfClass:NSString.class]) continue;
        NSString *title = found[@"track"] ?: found[@"trackName"] ?: found[@"title"];
        NSString *artist = found[@"artist"] ?: found[@"artistName"];
        if ((title && !SGLyricsSameTitle(query.title, title)) || (artist && !SGLyricsSameArtist(artist, query.artist))) continue;
        // A length of null, or one that is not a number, is none to go on.
        double duration;
        NSInteger length = SGLyricsNumber(found[@"duration"], &duration) ? (NSInteger)duration : 0;
        NSInteger off = seconds > 0 ? (length > 0 ? labs(length - seconds) : NSIntegerMax) : 0;
        if (length > 0 && off > kLengthSlack) continue;
        BOOL wordTimed = [found[@"timing_type"] isEqual:@"word"];
        if (best && !(wordTimed && !bestWordTimed) && (bestWordTimed != wordTimed || off >= bestOff)) continue;
        best = found;
        bestWordTimed = wordTimed;
        bestOff = off;
    }
    return best;
}

static void searchByName(SGLyricsQuery *query, void (^done)(SGLyricsResult *result)) {
    if (!query.title.length || !query.artist.length) {
        SGLog(@"binilyrics: no names to search");
        done(nil);
        return;
    }
    NSMutableDictionary<NSString *, NSString *> *search = [NSMutableDictionary dictionaryWithDictionary:@{
        @"track": query.title,
        @"artist": query.artist,
    }];
    if (query.seconds > 0) search[@"duration"] = @(query.seconds).stringValue;
    if (query.album.length) search[@"album"] = query.album;
    SGLyricsGetJSONTransformIn(query.requestContext, SGLyricsURL(kAPI, search), nil, ^id(id root) {
        id results = [root isKindOfClass:NSArray.class] ? nil : ([root isKindOfClass:NSDictionary.class] ? root[@"results"] : nil);
        if (root && ![results isKindOfClass:NSArray.class]) [query.requestContext noteFailure:YES];
        if ([results isKindOfClass:NSArray.class] && ![results count])
            query.requestContext.emptyNameSearch = ^(SGLyricsQuery *again, void (^answer)(SGLyricsResult *)) { searchByName(again, answer); };
        NSDictionary *best = bestOf(results, query);
        if ([results isKindOfClass:NSArray.class] && [results count] && !best) query.requestContext.definiteMiss = YES;
        return best;
    }, ^(NSDictionary *found) {
        if (!found) {
            SGLog(@"binilyrics: no recording within %lds", (long)kLengthSlack);
            done(nil);
            return;
        }
        BOOL wordTimed = [found[@"timing_type"] isEqual:@"word"];
        NSURL *fileURL = [NSURL URLWithString:found[@"lyricsUrl"]];
        if (!SGLyricsBiniFileURLAllowed(fileURL)) {
            [query.requestContext noteFailure:YES];
            done(nil);
            return;
        }
        SGLyricsGetTextTransformIn(query.requestContext, fileURL, ^id(NSString *ttml) {
            SGLyricsResult *result = SGTTMLResult(ttml, wordTimed);
            if (ttml && !result) [query.requestContext noteFailure:YES];
            return result;
        }, ^(SGLyricsResult *result) {
            if (!result) SGLog(@"binilyrics: nothing the page could show");
            else SGLog(@"binilyrics: %lu %@ lines",
                       (unsigned long)result.karaokeLines.count, result.wordTimed ? @"word timed" : @"line timed");
            done(result);
        });
    });
}

static void recordingFile(SGLyricsRequestContext *context, NSString *isrc, BOOL lrc, void (^done)(SGLyricsResult *)) {
    NSURL *url = recordingURL(isrc, lrc ? @".lrc" : @".ttml");
    SGLyricsSourceRequestIn(context, url, nil, nil, ^(NSData *data, NSInteger status) {
        if (context.cancelled) return;
        if (!lrc && status == 404 && !context.failed) {
            recordingFile(context, isrc, YES, done);
            return;
        }
        SGLyricsTransform(^id {
            if (context.cancelled) return nil;
            NSString *text = status == 200 && data.length ? [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] : nil;
            SGLyricsResult *result = lrc ? SGLyricsStrictLRCResult(text) : SGTTMLResult(text, [text containsString:@"timing=\"Word\""]);
            if (status != 404 && !result) [context noteFailure:YES];
            return result;
        }, done);
    });
}

static SGLyricsResult *generatedLyrics(NSData *data, NSString *isrc) {
    NSDictionary *root = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![root isKindOfClass:NSDictionary.class] || root[@"error"] || [root[@"success"] isEqual:@NO]) return nil;
    id status = root[@"status"];
    if (status && ![@[@"ok", @"success", @"completed", @"ready", @200] containsObject:status]) return nil;
    if (root[@"isrc"] && ![root[@"isrc"] isEqual:isrc]) return nil;
    id xml = root[@"ttml"] ?: root[@"lyrics"];
    if (![xml isKindOfClass:NSString.class]) return nil;
    SGLyricsResult *result = SGTTMLResult(xml, YES);
    return SGKaraokeLinesTiming(result.karaokeLines) == SGKaraokeTimingWords ? result : nil;
}

BOOL SGBiniRequestSync(NSString *track, NSString *isrc, void (^done)(SGLyricsResult *)) {
    static BOOL busy;
    static NSMutableSet<NSString *> *submitted;
    if (!NSThread.isMainThread || busy || !track.length || !isrc.length ||
        [submitted containsObject:track] || [submitted containsObject:isrc] || SGLyricsRemotePathBlocked()) return NO;
    NSURL *url = recordingURL(isrc, @"/sync");
    if (!SGLyricsBiniFileURLAllowed(url) || SGLyricsHostCooldownActive(url.host, NO)) return NO;
    busy = YES;
    if (!submitted) submitted = [NSMutableSet set];
    [submitted addObject:track];
    [submitted addObject:isrc];
    SGLyricsRequestContext *context = [SGLyricsRequestContext new];
    SGLyricsSourceRequestIn(context, url, @{@"Accept": @"application/json"}, NSData.data, ^(NSData *data, NSInteger status) {
        [context finishRequests];
        // An accepted job needs no polling: a later normal lookup can pick up its TTML.
        SGLyricsTransform(^id {
            return status == 200 && !context.failed && data.length ? generatedLyrics(data, isrc) : nil;
        }, ^(SGLyricsResult *result) {
            busy = NO;
            done(result);
        });
    });
    return YES;
}

SGLyricsAsk SGBiniLyricsAsk = ^(SGLyricsQuery *query, void (^done)(SGLyricsResult *result)) {
    if (!NSThread.isMainThread) { dispatch_async(dispatch_get_main_queue(), ^{ SGBiniLyricsAsk(query, done); }); return; }
    // ISRC lookup and its search fallback must describe the same recording even if the walk learns
    // new metadata while either request is outstanding.
    SGLyricsQuery *captured = [SGLyricsQuery new];
    captured.trackID = query.trackID; captured.title = query.title; captured.artist = query.artist;
    captured.album = query.album; captured.seconds = query.seconds;
    captured.requestContext = query.requestContext;
    query = captured;
    if (SGLyricsRemotePathBlocked()) {
        [query.requestContext noteFailure:YES];
        done(nil);
        return;
    }
    // The playback ISRC service logs the URI on failure. Bulk already has validated names.
    if (query.trackID.length != 22 || query.requestContext.batch != SGLyricsBatchNone) {
        searchByName(query, done);
        return;
    }
    if (SGLyricsHostCooldownActive(@"spclient.wg.spotify.com", query.requestContext.userInitiated)) {
        NSTimeInterval until = SGLyricsHostRateLimitUntil(@"spclient.wg.spotify.com");
        searchByName(query, ^(SGLyricsResult *result) {
            if (!result) {
                [query.requestContext noteFailure:YES];
                query.requestContext.rateLimitUntil = MAX(query.requestContext.rateLimitUntil, until);
            }
            done(result);
        });
        return;
    }
    // Asked once: the lyrics wait on it, and the search is there when Spotify does not answer.
    dispatch_block_t cancelMetadata = SGSpotifyISRCWithOutcome([@"spotify:track:" stringByAppendingString:query.trackID], 1, ^(NSString *isrc, BOOL failed) {
        if (query.requestContext.cancelled) return;
        [query.requestContext noteFailure:failed];
        if (!isrc) {
            searchByName(query, done);
            return;
        }
        query.requestContext.recordingISRC = isrc;
        SGLyricsRequestContext *fileContext = [SGLyricsRequestContext childOf:query.requestContext];
        [query.requestContext onCancel:^{ [fileContext cancelRequests]; }];
        recordingFile(fileContext, isrc, NO, ^(SGLyricsResult *result) {
            [fileContext finishRequests];
            if (query.requestContext.cancelled) return;
            if (result) { done(result); return; }
            searchByName(query, ^(SGLyricsResult *found) {
                if (!found) {
                    [query.requestContext noteFailure:fileContext.failed];
                    query.requestContext.rateLimitUntil = MAX(query.requestContext.rateLimitUntil, fileContext.rateLimitUntil);
                }
                done(found);
            });
        });
    });
    [query.requestContext onCancel:cancelMetadata];
};
