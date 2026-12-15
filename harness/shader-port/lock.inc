#import "Shared/ShaderPort/SGPortCards.h"

static SGShaderPortFeed *liveFeed, *encoding;
static void (^finishMovie)(NSURL *);
SGShaderPortFeed *SGShaderPortCurrentFeed(void) { return liveFeed; }
void SGShaderPortCancelLockClip(void) { finishMovie = nil; }
void SGShaderPortLockClip(SGPortShader *shader, SGShaderPortFeed *feed, void (^done)(NSURL *)) {
    encoding = feed;
    finishMovie = done;
}
void SGPortCardsReset(void) {}
NSData *SGPortCardFor(SGPortShader *pick, NSArray *lines, UIImage *cover, NSInteger index, BOOL resting,
                      void (^refresh)(void)) { HARNESS_FAIL(@"unexpected card"); }
BOOL SGKaraokeLooking(NSString *trackID) { return NO; }
BOOL SGLyricsClipWriteBackdrop(NSURL *file, CGImageRef backdrop, CGSize size, int32_t fps, BOOL (^current)(void)) {
    HARNESS_FAIL(@"unexpected card encoding");
}

static void publishMovie(NSString *file) {
    HARNESS_CHECK(finishMovie);
    void (^done)(NSURL *) = finishMovie;
    finishMovie = nil;
    done([cacheRoot URLByAppendingPathComponent:file]);
    finishPoster();
    drainMain();
}

static void palette(NSString *uri) {
    liveFeed.trackURI = uri;
    liveFeed.artwork = blue;
    liveFeed.color0 = UIColor.blueColor;
    [NSNotificationCenter.defaultCenter postNotificationName:SGShaderPortPaletteReadyNotification object:uri];
    drainMain();
}

void cloverChecks(void) {
    supported = @[MPNowPlayingInfoProperty3x4AnimatedArtwork];
    blue = image(UIColor.blueColor);
    liveFeed = [SGShaderPortFeed new];
    liveFeed.trackURI = @"prior";
    liveFeed.labels = @[@"Wrong", @"Old Artist"];
    liveFeed.artwork = image(UIColor.redColor);
    track(@"current", SGLockArtworkOff, nil, @[lineOf(@"Hello", 0, 4000)]);
    nativeInfo(nil);
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    [defaults setBool:YES forKey:SGKeyShaderPort];
    SGShaderPortSetPick(SGShaderPortSpotLockScreen, @"builtin:prism");
    drainMain();
    HARNESS_CHECK([encoding.labels.firstObject isEqual:@"Song"] && [encoding.labels[1] isEqual:@"Artist"]);
    HARNESS_CHECK(!encoding.artwork && finishMovie);
    void (^stale)(NSURL *) = finishMovie;
    palette(@"current");
    HARNESS_CHECK(encoding.artwork == blue && encoding.color0);
    stale([cacheRoot URLByAppendingPathComponent:@"stale.mp4"]);
    publishMovie(@"current.mp4");
    HARNESS_CHECK(artwork() && [harnessSystem()[MPMediaItemPropertyArtist] isEqual:@"Artist"]);

    MPNowPlayingInfoCenter *center = MPNowPlayingInfoCenter.defaultCenter;
    center.nowPlayingInfo = @{MPMediaItemPropertyTitle:@"Next", MPMediaItemPropertyArtist:@"Artist",
        MPNowPlayingInfoPropertyElapsedPlaybackTime:@0, MPNowPlayingInfoPropertyPlaybackRate:@0};
    [defaults setBool:NO forKey:SGKeyShaderPort];
    SGShaderPortChanged();
    HARNESS_CHECK([harnessSystem()[MPMediaItemPropertyArtist] isEqual:@"Artist"] && !artwork());
    state = harnessState(@"next", @"Next");
    report();
    HARNESS_CHECK([harnessSystem()[MPMediaItemPropertyArtist] isEqual:@"Hello"]);

    [defaults setBool:YES forKey:SGKeyShaderPort];
    SGShaderPortChanged();
    drainMain();
    HARNESS_CHECK([encoding.labels.firstObject isEqual:@"Next"] && !encoding.artwork);
    publishMovie(@"empty.mp4");
    id initial = artwork();
    HARNESS_CHECK(initial);
    palette(@"next");
    HARNESS_CHECK(encoding.artwork == blue);
    publishMovie(@"with-cover.mp4");
    HARNESS_CHECK(artwork() && artwork() != initial);
    palette(@"next");
    HARNESS_CHECK(!finishMovie);
    [defaults setBool:NO forKey:SGKeyShaderPort];
    SGShaderPortChanged();
    HARNESS_CHECK(!artwork() && [harnessSystem()[MPMediaItemPropertyArtist] isEqual:@"Hello"]);
    [NSFileManager.defaultManager removeItemAtURL:cacheRoot error:nil];
    NSLog(@"Delayed artwork during and after encoding, same-artist handoff and native lyric restoration passed");
}
