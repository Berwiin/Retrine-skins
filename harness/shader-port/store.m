#import "Shared/ShaderPort/SGPortRenderer.h"
#import "Shared/AnimatedArtwork/AnimatedArtwork.h"
#import "../harness-wait.h"

static NSURL *root;
NSURL *SGDataRoot(NSSearchPathDirectory directory) { return root; }
BOOL SGFlag(NSString *key, BOOL fallback) { return fallback; }
void SGPrefsChanged(void) {}
NSString *SGL(NSString *key, NSString *english) { return english; }
SGPortFrame SGPortSnapshot(CGSize size, CGFloat scale, BOOL lyrics) {
    return (SGPortFrame){.size = size, .scale = scale};
}

int main(int argc, char **argv) { @autoreleasepool {
    if (argc != 3) return 2;
    root = [NSURL fileURLWithPath:@(argv[1]) isDirectory:YES];
    SGPortShader *shader = SGShaderPortRead([NSURL fileURLWithPath:@(argv[2])], SGShaderPortSpotLockScreen);
    SGShaderPortFeed *feed = [SGShaderPortFeed new];
    feed.trackURI = @"fresh";
    NSFileManager *manager = NSFileManager.defaultManager;
    HARNESS_CHECK(![manager fileExistsAtPath:SGMotionMadeFile(@"fresh").URLByDeletingLastPathComponent.path]);
    __block NSURL *leased;
    __block BOOL finished = NO;
    SGShaderPortLockClip(shader, feed, ^(NSURL *file) { leased = file; finished = YES; });
    HARNESS_AWAIT(finished);
    HARNESS_CHECK(leased && [manager fileExistsAtPath:leased.path]);

    NSURL *late = SGMotionMadeFile(@"in-flight");
    dispatch_semaphore_t resume = dispatch_semaphore_create(0);
    __block BOOL cleared = NO, started = NO;
    SGMotionMakeFile(late, ^BOOL {
        dispatch_async(dispatch_get_main_queue(), ^{ started = YES; });
        HARNESS_CHECK(!dispatch_semaphore_wait(resume, dispatch_time(DISPATCH_TIME_NOW, HarnessWaitSeconds * NSEC_PER_SEC)));
        return [@"movie" writeToURL:late atomically:YES encoding:NSUTF8StringEncoding error:nil];
    }, ^(BOOL ok) { HARNESS_CHECK(!ok); });
    HARNESS_AWAIT(started);
    SGMotionStoreClear(^(BOOL ok) { HARNESS_CHECK(ok); cleared = YES; });
    dispatch_semaphore_signal(resume);
    HARNESS_AWAIT(cleared);
    HARNESS_CHECK([manager fileExistsAtPath:leased.path] && ![manager fileExistsAtPath:late.path]);
    NSLog(@"Fresh motion store, active lease and clear during encode passed");
    return 0;
} }
