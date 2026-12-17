#import "Shared/CustomVideo/CustomVideoPlayback.h"
#import "Shared/CustomVideo/CustomVideo.h"
#import "Shared/AnimatedArtwork/SGCoverMedia.h"
#import "Core/SGDataRoot.h"
#import <ImageIO/ImageIO.h>

static void check(BOOL passed, NSString *message) {
    if (!passed) {
        NSLog(@"FAIL: %@", message);
        exit(1);
    }
}

static void waitFor(BOOL (^ready)(void), NSString *message) {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:10];
    while (!ready() && deadline.timeIntervalSinceNow > 0)
        [NSRunLoop.currentRunLoop runMode:NSDefaultRunLoopMode beforeDate:deadline];
    check(ready(), message);
}

static NSURL *root, *fixture;
NSURL *SGDataRoot(NSSearchPathDirectory directory) {
    return directory == NSApplicationSupportDirectory ? root : nil;
}

@interface Song : NSObject
@property (nonatomic, copy) NSString *URI;
@property (nonatomic) BOOL isPaused, isPlaying, isLoading;
@property (nonatomic) double position, positionAsOfTimestamp, playbackSpeed;
@end
@implementation Song
- (id)track { return self; }
@end

static Song *song;
static BOOL projectPosition;
static __weak id<SGPlayerStateObserver> observer;
void SGAddPlayerStateObserver(id<SGPlayerStateObserver> value) { observer = value; }
SPTPlayerState *SGPlayerState(void) {
    if (projectPosition) {
        song.position += 0.5;
        CFRunLoopStop(CFRunLoopGetCurrent());
    }
    return (id)song;
}
NSString *SGURIString(id uri) { return uri; }
id SGPlayerInstance(void) { return nil; }
void SGPresentDark(UIViewController *controller) {}
UIViewController *SGTopControllerInWindow(UIWindow *window, NSMutableArray *path, NSMutableArray *presented) { return nil; }

static void checkMenus(void) {
    SGCustomVideo *videos = SGCustomVideos();
    song.URI = @"spotify:episode:123";
    check(![videos menuFrom:nil sheet:nil], @"non-song has no video menu");
    song.URI = @"spotify:track:other";
    UIMenu *add = (id)[videos menuFrom:nil sheet:nil].children.firstObject;
    check([[add.children valueForKey:@"title"] isEqual:@[@"Choose from Files", @"Choose from Photos"]], @"both video sources on unbound song");
    song.URI = @"spotify:local:Artist::One%23Two:180#21";
    UIMenu *menu = [videos menuFrom:nil sheet:nil];
    check([[menu.children valueForKey:@"title"] isEqual:@[@"Watch Full Screen", @"Replace", @"Remove"]], @"native bound song menu");
    [videos useCover:^UIView *{ return nil; } motionChanged:nil];
    song.URI = @"spotify:track:abc123";
    menu = [videos menuFrom:nil sheet:nil];
    check([[menu.children valueForKey:@"title"] containsObject:@"Show on Cover"], @"redesigned inline control");
}

@interface MovieClock : NSObject
@property (nonatomic) float volume, rate;
@property (nonatomic) BOOL muted, allowsExternalPlayback, preventsDisplaySleepDuringVideoPlayback;
@property (nonatomic) CMTime currentTime;
@property (nonatomic, strong) AVPlayerItem *currentItem;
@end
@implementation MovieClock
- (AVPlayerStatus)status { return AVPlayerStatusReadyToPlay; }
- (void)pause { self.rate = 0; }
- (void)seekToTime:(CMTime)time toleranceBefore:(CMTime)left toleranceAfter:(CMTime)right completionHandler:(void (^)(BOOL))done {
    self.currentTime = time;
    done(YES);
}
@end

@interface Playback : SGCustomVideoPlayback
@end
@implementation Playback
- (AVPlayer *)newPlayerWithItem:(AVPlayerItem *)item {
    MovieClock *clock = [MovieClock new];
    clock.currentTime = kCMTimeZero;
    clock.currentItem = item;
    clock.volume = 1;
    return (id)clock;
}
@end

static void makeMovie(void) {
    NSURL *still = [root URLByAppendingPathComponent:@"still.png"];
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(NULL, 64, 64, 8, 0, space, (CGBitmapInfo)kCGImageAlphaNoneSkipLast);
    CGImageRef image = CGBitmapContextCreateImage(context);
    CGImageDestinationRef destination = CGImageDestinationCreateWithURL((__bridge CFURLRef)still, CFSTR("public.png"), 1, NULL);
    CGImageDestinationAddImage(destination, image, NULL);
    check(CGImageDestinationFinalize(destination), @"fixture image");
    CFRelease(destination);
    CGImageRelease(image);
    CGContextRelease(context);
    CGColorSpaceRelease(space);
    fixture = [root URLByAppendingPathComponent:@"movie.mp4"];
    check(SGCoverEncode(still, UTTypePNG, fixture, 64, [NSProgress progressWithTotalUnitCount:100], nil), @"three-second H.264 fixture");
}

static NSURL *pickerCopy(NSString *name, BOOL corrupt) {
    NSURL *picked = [root URLByAppendingPathComponent:name];
    if (corrupt) check([@"not video" writeToURL:picked atomically:YES encoding:NSUTF8StringEncoding error:nil], @"corrupt fixture");
    else check([NSFileManager.defaultManager copyItemAtURL:fixture toURL:picked error:nil], @"picker fixture");
    return picked;
}

static BOOL attach(SGCustomVideoStore *store, NSString *uri, NSString *name, BOOL corrupt) {
    NSURL *picked = pickerCopy(name, corrupt);
    __block NSNumber *result;
    SGCustomVideoImport deliver = [store beginImportForTrack:uri completion:^(SGCustomVideoImportResult status) { result = @(status); }];
    deliver(picked);
    waitFor(^BOOL { return result != nil; }, @"import completion");
    check(![NSFileManager.defaultManager fileExistsAtPath:picked.path], @"picker copy consumed");
    return result.integerValue == SGCustomVideoImportSaved;
}

static dispatch_block_t delayedSelection(SGCustomVideoStore *store, NSString *uri) {
    __block NSNumber *result;
    SGCustomVideoImport deliver = [store beginImportForTrack:uri completion:^(SGCustomVideoImportResult status) { result = @(status); }];
    return ^{
        NSURL *picked = pickerCopy(@"delayed.mov", NO);
        deliver(picked);
        waitFor(^BOOL { return result != nil; }, @"delayed selection completed");
        check(result.integerValue == SGCustomVideoImportSuperseded && ![NSFileManager.defaultManager fileExistsAtPath:picked.path],
              @"superseded selection discards its temporary copy");
    };
}

static void checkBackupExclusion(NSURL *folder) {
    NSNumber *excluded;
    [folder removeCachedResourceValueForKey:NSURLIsExcludedFromBackupKey];
    check([folder getResourceValue:&excluded forKey:NSURLIsExcludedFromBackupKey error:nil] && excluded.boolValue,
          @"video folder excluded from device backup");
}

static void onlyFiles(NSURL *folder, NSArray<NSURL *> *files) {
    NSMutableSet *expected = [NSMutableSet setWithObject:@"manifest.json"];
    for (NSURL *url in files) [expected addObject:url.lastPathComponent];
    NSArray *actual = [NSFileManager.defaultManager contentsOfDirectoryAtPath:folder.path error:nil];
    check([[NSSet setWithArray:actual] isEqualToSet:expected], @"only the manifest and currently bound files remain");
}

static void report(void) {
    [observer playerStateDidReport:SGPlayerState()];
}

static void selectSong(NSString *uri) {
    song.URI = uri;
    report();
    [observer playerStateDidChange:SGPlayerState()];
}

static void checkSleepPolicy(SGCustomVideoStore *store) {
    SGCustomVideoPlayback *playback = [[SGCustomVideoPlayback alloc] initWithStore:store];
    __block BOOL visible = YES;
    playback.visible = ^BOOL(NSString *key) { return visible; };
    playback.display = ^(AVPlayer *player, BOOL failed) { check(!failed, @"real player loaded"); };
    [NSNotificationCenter.defaultCenter postNotificationName:UIApplicationDidBecomeActiveNotification object:nil];
    waitFor(^BOOL { return playback.player.timeControlStatus == AVPlayerTimeControlStatusPlaying; }, @"real inline player running");
    AVPlayer *player = playback.player;
    check(player.muted && player.volume == 0 && !player.preventsDisplaySleepDuringVideoPlayback, @"silent inline playback permits auto-lock");
    playback.fullscreen = YES;
    [playback refresh];
    check(player.preventsDisplaySleepDuringVideoPlayback, @"playing fullscreen keeps display awake");
    playback.fullscreen = NO;
    [playback refresh];
    check(!player.preventsDisplaySleepDuringVideoPlayback, @"return to cover restores auto-lock");
    playback.fullscreen = YES;
    [playback refresh];
    song.isPaused = YES;
    report();
    check(!player.preventsDisplaySleepDuringVideoPlayback && player.rate == 0, @"paused fullscreen permits auto-lock");
    visible = NO;
    [playback refresh];
    song.isPaused = NO;
    NSLog(@"PASS: real AVPlayer muted, inline/fullscreen display sleep policy");
}

static void checkStationary(MovieClock *clock, double position, NSString *message) {
    song.position = position;
    projectPosition = YES;
    waitFor(^BOOL { return song.position >= position + 1.5; }, @"timer sampled projected position");
    projectPosition = NO;
    check(clock.rate == 0 && CMTimeGetSeconds(clock.currentTime) == position, message);
}

int main(int argc, char **argv) {
    @autoreleasepool {
        root = [NSURL fileURLWithPath:@(argv[1]) isDirectory:YES];
        makeMovie();
        NSString *track = @"spotify:track:abc123", *local = @"spotify:local:Artist::One%23Two:180";
        NSString *edited = @"spotify:local:Artist::One%23Two:180#19";
        check([SGCustomVideoKey(edited) isEqual:local], @"lyrics revision is not part of the song");
        check(!SGCustomVideoKey(@"spotify:episode:abc"), @"episodes excluded");
        SGCustomVideoStore *store = [SGCustomVideoStore new];
        check(store && attach(store, track, @"one.mp4", NO), @"streaming import");
        NSURL *old = [store fileForTrack:track];
        NSURL *folder = old.URLByDeletingLastPathComponent;
        checkBackupExclusion(folder);
        check(attach(store, edited, @"two.mov", NO), @"local import");
        NSURL *second = [store fileForTrack:local];
        onlyFiles(folder, @[old, second]);
        check(!attach(store, track, @"broken.mp4", YES) && [[store fileForTrack:track] isEqual:old], @"bad replacement preserves old binding");
        onlyFiles(folder, @[old, second]);
        dispatch_block_t late = delayedSelection(store, track);
        check(attach(store, track, @"three.m4v", NO), @"valid replacement");
        NSURL *first = [store fileForTrack:track];
        late();
        onlyFiles(folder, @[first, second]);
        check([folder setResourceValue:@NO forKey:NSURLIsExcludedFromBackupKey error:nil], @"simulate pre-exclusion folder");
        store = [SGCustomVideoStore new];
        checkBackupExclusion(folder);
        check(![first isEqual:old] && [[store fileForTrack:track] isEqual:first] && [[store fileForTrack:edited] isEqual:second],
              @"newer replacement survives delayed import and reload");
        late = delayedSelection(store, edited);
        check([store removeForTrack:local], @"remove by canonical key");
        late();
        onlyFiles(folder, @[first]);
        store = [SGCustomVideoStore new];
        check(![store fileForTrack:edited], @"newer removal survives delayed local import and reload");
        check(attach(store, local, @"restored.mov", NO), @"local attachment after removal");
        second = [store fileForTrack:local];
        onlyFiles(folder, @[first, second]);
        NSLog(@"PASS: streaming/local import ordering, backup exclusion on create/reopen, manifest and cleanup");

        song = [Song new];
        checkMenus();
        song.playbackSpeed = 1;
        song.isPlaying = YES;
        checkSleepPolicy(store);
        song.position = 1;
        __block BOOL visible = YES, failed = NO;
        Playback *playback = [[Playback alloc] initWithStore:store];
        playback.visible = ^BOOL(NSString *key) { return visible; };
        playback.display = ^(AVPlayer *player, BOOL error) { failed = error; };
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center postNotificationName:UIApplicationDidBecomeActiveNotification object:nil];
        selectSong(@"spotify:track:empty");
        check(!playback.player, @"idle track has no player");
        selectSong(track);
        waitFor(^BOOL { return playback.player != nil; }, @"visible track starts");
        MovieClock *clock = (id)playback.player;
        check(clock.muted && clock.volume == 0 && ![clock.currentItem.asset tracksWithMediaType:AVMediaTypeAudio].count, @"silent output");
        check(clock.rate == 1 && CMTimeGetSeconds(clock.currentTime) == 1, @"starts at song position");
        song.position = 1.03;
        report();
        check(CMTimeGetSeconds(clock.currentTime) == 1, @"small drift does not seek");
        song.isPaused = YES;
        song.positionAsOfTimestamp = 1;
        report();
        check(clock.rate == 0, @"pause is immediate");
        checkStationary(clock, 1, @"paused projection cannot advance video");
        song.positionAsOfTimestamp = 2;
        report();
        waitFor(^BOOL { return CMTimeGetSeconds(clock.currentTime) == 2; }, @"paused scrub");
        song.isPaused = NO;
        song.isLoading = YES;
        checkStationary(clock, 2, @"loading projection cannot advance video");
        song.isLoading = NO;
        song.playbackSpeed = 0;
        song.positionAsOfTimestamp = 1;
        report();
        waitFor(^BOOL { return CMTimeGetSeconds(clock.currentTime) == 1; }, @"zero rate uses timestamp");
        song.position = 2;
        song.playbackSpeed = 1.5;
        report();
        waitFor(^BOOL { return clock.rate == 1.5 && CMTimeGetSeconds(clock.currentTime) == 2; }, @"resume at live position and Spotify speed");
        song.position = 8;
        report();
        check(clock.rate == 0, @"short video does not loop");
        song.position = 0.5;
        report();
        waitFor(^BOOL { return clock.rate == 1.5 && CMTimeGetSeconds(clock.currentTime) == 0.5; }, @"seek back into short clip");
        [center postNotificationName:UIApplicationDidEnterBackgroundNotification object:nil];
        check(!playback.player && clock.rate == 0, @"background releases player");
        [center postNotificationName:UIApplicationDidBecomeActiveNotification object:nil];
        waitFor(^BOOL { return playback.player.rate == 1.5; }, @"foreground recreates visible playback");
        visible = NO;
        [playback refresh];
        check(!playback.player, @"dismissal stops player");
        visible = YES;
        selectSong(edited);
        waitFor(^BOOL { return playback.player != nil; }, @"local track plays video");
        selectSong(@"spotify:track:unbound");
        check(!playback.player, @"switch to unbound track tears down");
        NSLog(@"PASS: muted playback, seek tolerance, pause/scrub, speed, end, background, dismissal, switch");

        check([NSFileManager.defaultManager removeItemAtURL:second error:nil], @"simulate missing movie");
        selectSong(local);
        waitFor(^BOOL { return failed; }, @"missing file fallback");
        check(!playback.player && [store removeForTrack:edited], @"missing binding removable");
        check([@"broken" writeToURL:first atomically:YES encoding:NSUTF8StringEncoding error:nil], @"simulate damaged file");
        failed = NO;
        selectSong(track);
        waitFor(^BOOL { return failed; }, @"damaged file fallback");
        failed = NO;
        [playback refresh];
        check(failed, @"opening another surface reports the existing failure");
        check(!playback.player && attach(store, track, @"repair.mp4", NO), @"damaged file replaceable");
        [playback refresh];
        waitFor(^BOOL { return playback.player != nil; }, @"play repaired video");
        check([store removeForTrack:track], @"remove");
        [playback refresh];
        check(!playback.player && ![[SGCustomVideoStore new] fileForTrack:track], @"removal tears down and persists");
        onlyFiles(folder, @[]);
        NSLog(@"PASS: missing/corrupt fallback, repair, removal and zero orphans");
    }
    return 0;
}
