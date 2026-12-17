#import "../harness-wait.h"
#import "../tabbar/tint-pixel.h"
#import "Shared/Player/PlayerEvents.h"
#import "Shared/Haptics/Haptics.h"
#import "Shared/Gestures/Gestures.h"
#import "Shared/Player/SGLastTrack.h"
#import "Shared/AnimatedArtwork/SGAlbumCovers.h"
#import <objc/runtime.h>

@interface BarCoordinator : NSObject
@property(nonatomic, copy) void (^completion)(id);
@property(nonatomic, getter=isCancelled) BOOL cancelled;
@end
@implementation BarCoordinator
- (BOOL)initiallyInteractive { return YES; }
- (NSTimeInterval)transitionDuration { return 0.4; }
- (BOOL)animateAlongsideTransition:(void (^)(id))animation completion:(void (^)(id))completion {
    self.completion = completion;
    return YES;
}
@end

@interface _TtC21NowPlaying_ScrollImpl27NPVBackgroundViewController : UIViewController
@property(nonatomic, strong) BarCoordinator *driver;
@end
@implementation _TtC21NowPlaying_ScrollImpl27NPVBackgroundViewController
- (id<UIViewControllerTransitionCoordinator>)transitionCoordinator { return (id)self.driver; }
@end

@interface JamAttachmentsImplHat : UIView @end
@implementation JamAttachmentsImplHat @end

static void checkBarTransitions(void) {
    UIWindow *window = [(id)UIApplication.sharedApplication.delegate window];
    CGRect bounds = CGRectMake(0, 0, 390, 844), slot = CGRectMake(91, 736, 208, 56);
    __block SGRBarVisualState state = {.phase = SGRBarInline};
    HARNESS_CHECK(SGRBarValidSlot(state, slot, bounds, YES));
    HARNESS_CHECK(!SGRBarValidSlot(state, CGRectMake(91, 736, 99, 56), bounds, YES));
    HARNESS_CHECK(!SGRBarValidSlot(state, CGRectOffset(slot, 0, 56), bounds, YES));
    HARNESS_CHECK(!SGRBarValidSlot(state, CGRectOffset(slot, -92, 0), bounds, YES));

    UIViewController *container = [UIViewController new], *child = [UIViewController new];
    [container addChildViewController:child];
    container.view.frame = CGRectMake(0, 0, 390, 56);
    child.view.frame = container.view.bounds;
    [container.view addSubview:child.view];
    [window.rootViewController.view addSubview:container.view];
    sg_container = container;
    sg_capsule = NO;
    child.view.translatesAutoresizingMaskIntoConstraints = NO;
    [child.view.leadingAnchor constraintEqualToAnchor:container.view.leadingAnchor].active = YES;
    HARNESS_CHECK(!SGRNowPlayingInlineHeight(window));
    [child.view.trailingAnchor constraintEqualToAnchor:container.view.trailingAnchor].active = YES;
    HARNESS_CHECK(SGRNowPlayingInlineHeight(window) == 56);
    JamAttachmentsImplHat *strip = [[JamAttachmentsImplHat alloc] initWithFrame:CGRectMake(0, 0, 390, 44)];
    [child.view addSubview:strip];
    HARNESS_CHECK(!SGRNowPlayingInlineHeight(window));
    [container.view removeFromSuperview];
    sg_container = nil;

    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    NSMutableArray *tokens = [NSMutableArray array];
    for (NSString *name in @[SGPlayerTransitionNotification, SGPlayerTransitionEndedNotification]) {
        [tokens addObject:[center addObserverForName:name object:nil queue:nil usingBlock:^(NSNotification *note) {
            SGRBarReceivePlayer(&state, [note.userInfo[@"generation"] unsignedIntegerValue],
                [note.userInfo[@"open"] boolValue], [name isEqual:SGPlayerTransitionEndedNotification], slot);
        }]];
    }
    _TtC21NowPlaying_ScrollImpl27NPVBackgroundViewController *player = [_TtC21NowPlaying_ScrollImpl27NPVBackgroundViewController new];
    BarCoordinator *drag = [BarCoordinator new];
    player.driver = drag;
    [player viewWillAppear:YES];
    HARNESS_CHECK(state.phase == SGRBarPresenting && SGRBarPlacement(state) == SGRBarInline);
    drag.cancelled = YES;
    [player viewWillDisappear:YES];
    drag.completion(drag);
    HARNESS_CHECK(state.phase == SGRBarInline && CGRectEqualToRect(state.slotInWindow, slot));

    [player viewWillAppear:NO];
    HARNESS_CHECK(state.phase == SGRBarPresented && SGRBarValidSlot(state, slot, bounds, NO));
    player.driver = [BarCoordinator new];
    [player viewWillDisappear:YES];
    HARNESS_CHECK(state.phase == SGRBarDismissing);
    HARNESS_CHECK(!SGRBarValidSlot(state, slot, CGRectMake(0, 0, 375, 700), NO));
    HARNESS_CHECK(!SGRBarValidSlot(state, CGRectMake(91, 605, 193, 56), CGRectMake(0, 0, 375, 700), NO));
    player.driver.completion(player.driver);
    puts("PASS stale and offscreen covered slots rejected before dismissal completion");

    BarCoordinator *open = [BarCoordinator new], *reverse = [BarCoordinator new];
    player.driver = open;
    [player viewWillAppear:YES];
    player.driver = reverse;
    [player viewWillDisappear:YES];
    open.completion(open);
    HARNESS_CHECK(state.phase == SGRBarDismissing);
    SGRBarPlace(&state, SGRBarExpanded);
    reverse.completion(reverse);
    HARNESS_CHECK(state.phase == SGRBarExpanded);
    [player viewWillAppear:NO];
    HARNESS_CHECK(state.phase == SGRBarPresented);
    [player viewWillDisappear:NO];
    HARNESS_CHECK(state.phase == SGRBarExpanded);
    for (id token in tokens) [center removeObserver:token];
    puts("PASS bar slots, interactive cancellation, fast reverse and changed destination");
}

static NSMutableArray<NSNumber *> *feedback;
static NSMutableDictionary<NSString *, id> *pendingArtwork;
static CFTimeInterval fixtureTime = 1;
CFTimeInterval SGBarFixtureClock(void) { return fixtureTime; }

static char digestKey;
static UIImage *picture(UIColor *color, NSString *digest) {
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
    format.scale = 2;
    format.opaque = YES;
    UIImage *image = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(40, 40) format:format]
        imageWithActions:^(UIGraphicsImageRendererContext *context) {
            [color setFill];
            [context fillRect:CGRectMake(0, 0, 40, 40)];
        }];
    HARNESS_CHECK(image.CGImage);
    objc_setAssociatedObject(image, &digestKey, digest, OBJC_ASSOCIATION_COPY_NONATOMIC);
    return image;
}

NSString *SGAlbumCoverDigest(UIImage *image) { return objc_getAssociatedObject(image, &digestKey); }
NSArray<NSString *> *SGAlbumCoverMetadataKeys(NSDictionary *metadata) {
    return metadata[@"image_url"] ? @[metadata[@"image_url"]] : @[];
}
static __weak UIImageView *customHost;
BOOL SGAlbumCoverShowsSelection(UIImageView *host, NSString *owner, NSString *album) {
    return host == customHost && [owner isEqual:@"spotify:track:next"] && [album isEqual:@"spotify:album:custom"];
}

@interface HarnessPoster : UIImageView <SGAlbumCoverPresentation> @end
@implementation HarnessPoster @end
void SGGestureSetObserver(void (^observer)(SGGestureAction)) {}
void SGPlayFeedback(SGFeedback kind) { [feedback addObject:@(kind)]; }
void SGPrepareFeedback(SGFeedback kind) {}
SGShownTrack *SGShownTrackUpcoming(SPTPlayerTrack *track) { return (id)track; }
void SGShownTrackArtwork(SGShownTrack *shown, void (^done)(UIImage *)) {
    pendingArtwork[((SPTPlayerTrack *)(id)shown).trackTitle] = [done copy];
}

@interface HarnessPagePan : UIPanGestureRecognizer
@property(nonatomic, weak) id receiver;
@property(nonatomic) SEL action;
@property(nonatomic) UIGestureRecognizerState phase;
@property(nonatomic) CGPoint finger;
@property(nonatomic) NSUInteger frames;
@end
@implementation HarnessPagePan
- (void)frame:(CADisplayLink *)link { self.frames++; }
- (void)advanceFrame {
    self.frames = 0;
    CADisplayLink *link = [CADisplayLink displayLinkWithTarget:self selector:@selector(frame:)];
    [link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    HARNESS_AWAIT(self.frames >= 2);
    [link invalidate];
}
- (void)addTarget:(id)target action:(SEL)action { self.receiver = target; self.action = action; }
- (void)removeTarget:(id)target action:(SEL)action { self.receiver = nil; }
- (UIGestureRecognizerState)state { return self.phase; }
- (CGPoint)translationInView:(UIView *)view { return self.finger; }
- (CGPoint)velocityInView:(UIView *)view { return self.finger; }
- (void)send:(UIGestureRecognizerState)phase {
    self.phase = phase;
    if (self.receiver) [UIApplication.sharedApplication sendAction:self.action to:self.receiver from:self forEvent:nil];
}
@end

@interface _TtC18NowPlaying_BarImpl25InformationCollectionView : UIScrollView
@property(nonatomic, strong) HarnessPagePan *finger;
@property(nonatomic) BOOL moving;
@end
@implementation _TtC18NowPlaying_BarImpl25InformationCollectionView
- (UIPanGestureRecognizer *)panGestureRecognizer { return self.finger ?: super.panGestureRecognizer; }
- (BOOL)isTracking { return self.moving; }
- (void)setContentOffset:(CGPoint)offset { [super setContentOffset:offset]; }
@end

static void playTintTrack(NSString *uri) {
    sg_state.track = makeTrack(@"Song", @"Artist");
    sg_state.track.URI = uri;
    for (id<SGPlayerStateObserver> observer in stateObservers.allObjects)
        [observer playerStateDidChange:sg_state];
}

static void checkArtworkTint(dispatch_block_t done) {
    UIView *container = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 348, 56)];
    container.traitOverrides.displayScale = 2;
    static char glassKey;
    UIVisualEffectView *pane = (id)SGGlassFor(container, &glassKey);
    pane.frame = container.bounds;
    sg_cardGlass = pane;
    sg_glassRadius = 24;
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    sg_state = [SPTPlayerState new];
    coverOwner = @"spotify:track:A";
    playTintTrack(coverOwner);
    SGSetInt(SGRKeyMiniTintMode, 1);
    playingCover = picture(UIColor.redColor, @"A");
    [center postNotificationName:SGRKeyMiniTintMode object:nil];
    HarnessWhen(@"red cover tint", ^BOOL {
        BarPixel pixel = barPixel(pane.contentView.subviews.lastObject);
        return pixel.r > pixel.b;
    }, ^{
        NSString *local = @"spotify:local:artist:album:B:123";
        playTintTrack(local);
        HARNESS_CHECK(!pane.contentView.subviews.count);
        playTintTrack(coverOwner);
        playTintTrack(local);
        // A second request on the serial palette queue completes after A's now-stale callback.
        [SGRPalette tintForImage:playingCover surface:UIColor.blackColor strong:YES completion:^(UIColor *tint) {
            HARNESS_CHECK(tint && !pane.contentView.subviews.count);
            coverOwner = local;
            playingCover = picture(UIColor.greenColor, @"B");
            [center postNotificationName:SGRNowPlayingArtworkDidChangeNotification object:nil];
        }];
        HarnessWhen(@"replacement green cover tint", ^BOOL {
            BarPixel pixel = barPixel(pane.contentView.subviews.lastObject);
            return pixel.g > pixel.r;
        }, ^{
            playingCover = nil;
            coverOwner = nil;
            [center postNotificationName:SGRNowPlayingArtworkDidChangeNotification object:nil];
            HARNESS_CHECK(!pane.contentView.subviews.count);
            [NSUserDefaults.standardUserDefaults removeObjectForKey:SGRKeyMiniTintMode];
            SGPrefsChanged();
            sg_cardGlass = nil;
            puts("PASS retained and late previous-track artwork ignored; current artwork replacement and removal");
            done();
        });
    });
}

static void checkBrandTints(UIVisualEffectView *pane) {
    SGSetInt(SGRKeyAccent, 0xFF0000);
    SGRAccentPreferencesChanged();
    UIView *tab = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 300, 56)];
    tab.traitOverrides.displayScale = 2;
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    for (NSNumber *number in @[@0x1ED760, @0x1DB954]) {
        NSInteger rgb = number.integerValue;
        CALayer *control = [CALayer layer];
        control.backgroundColor = SGColorRGB(rgb).CGColor;
        const CGFloat *components = CGColorGetComponents(control.backgroundColor);
        HARNESS_CHECK(components[0] > 0.8 && !components[1]);
        UIImageView *swatch = SGRBarTintSwatch(rgb);
        swatch.traitOverrides.displayScale = 2;
        BarPixel picked = barPixel(swatch);
        HARNESS_CHECK(picked.a == 255 && ((picked.r << 16) | (picked.g << 8) | picked.b) == rgb);
        SGSetInt(SGRKeyTabTint, rgb);
        SGSetInt(SGRKeyMiniTint, rgb);
        SGSetInt(SGRKeyMiniTintMode, 2);
        [center postNotificationName:SGRKeyMiniTintMode object:nil];
        for (NSNumber *solid in @[@NO, @YES]) {
            reducedTransparency = solid.boolValue;
            [center postNotificationName:UIAccessibilityReduceTransparencyStatusDidChangeNotification object:nil];
            SGRTintTabPane(tab, YES);
            UIView *copy = [[UIView alloc] initWithFrame:pane.bounds];
            copy.traitOverrides.displayScale = 2;
            SGRCopyBarFilm(pane, copy);
            for (UIView *surface in @[tab, pane.contentView, copy]) {
                BarPixel pixel = barPixel(surface.subviews.firstObject);
                HARNESS_CHECK(pixel.g > pixel.b && pixel.b > pixel.r && pixel.r > 0);
                HARNESS_CHECK(reducedTransparency ? pixel.a == 255 && pixel.g < 100 : pixel.a > 0 && pixel.a < 128);
            }
        }
    }
    reducedTransparency = NO;
    [NSUserDefaults.standardUserDefaults removeObjectForKey:SGRKeyTabTint];
    [NSUserDefaults.standardUserDefaults removeObjectForKey:SGRKeyAccent];
    SGRAccentPreferencesChanged();
    puts("PASS both brand greens survive red accent on tab, mini, stand-in and picker swatch");
}

static void checkSwipes(void) {
    UIView *host = [(id)UIApplication.sharedApplication.delegate window].rootViewController.view;
    UIView *container = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 348, 56)];
    container.traitOverrides.displayScale = 2;
    [host addSubview:container];
    static char glassKey;
    UIVisualEffectView *pane = (id)SGGlassFor(container, &glassKey);
    pane.frame = container.bounds;
    sg_cardGlass = pane;
    sg_glassRadius = 24;
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    checkBrandTints(pane);
    SGSetInt(SGRKeyMiniTint, 0x0000FF);
    SGSetInt(SGRKeyMiniTintMode, 2);
    [center postNotificationName:SGRKeyMiniTintMode object:nil];
    _TtC18NowPlaying_BarImpl25InformationCollectionView *pager =
        [[_TtC18NowPlaying_BarImpl25InformationCollectionView alloc] initWithFrame:CGRectMake(48, 0, 300, 56)];
    pager.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    pager.traitOverrides.displayScale = 2;
    [host addSubview:pager];
    pager.contentSize = CGSizeMake(900, 56);
    pager.contentOffset = CGPointMake(300, 0);
    UIView *page = makePage(@"Next", nil, NO, @"Artist");
    page.frame = CGRectMake(600, 0, 300, 56);
    [pager addSubview:page];
    placeText(page);
    SGRBarText *text = objc_getAssociatedObject(page, &kTextKey);
    UIView *art = [[UIView alloc] initWithFrame:CGRectMake(4, 8, 40, 40)];
    art.traitOverrides.displayScale = 2;
    UIImageView *native = [[UIImageView alloc] initWithFrame:art.bounds];
    UIImage *original = picture(UIColor.redColor, @"A");
    native.image = original;
    [art addSubview:native];
    [host addSubview:art];
    [art snapshotViewAfterScreenUpdates:YES];
    HarnessPagePan *pan = [HarnessPagePan new];
    pager.finger = pan;
    SPTPlayerState *saved = sg_state;
    sg_state = [SPTPlayerState new];
    sg_state.track = makeTrack(@"Current", @"Artist");
    sg_state.future = @[makeTrack(@"Next", @"Artist")];
    sg_state.reverse = @[makeTrack(@"Previous", @"Artist")];
    SPTPlayerTrack *start = sg_state.track, *second = sg_state.future.firstObject, *third = sg_state.reverse.lastObject;
    start.URI = @"spotify:track:current";
    second.URI = @"spotify:track:next";
    third.URI = @"spotify:track:previous";
    start.metadata = @{@"image_url": @"A"};
    second.metadata = @{@"image_url": @"B", @"album_uri": @"spotify:album:custom"};
    third.metadata = @{@"image_url": @"C"};
    sg_player = [SGHarnessPlayer new];
    feedback = [NSMutableArray array];
    pendingArtwork = [NSMutableDictionary dictionary];
    [sg_swipe followPager:pager artwork:art];
    HARNESS_CHECK(pan.receiver);
    harnessMotion = allowMotion;
    [sg_swipe trackChanged:sg_state.future.firstObject visible:YES];
    [sg_swipe trackChanged:sg_state.track visible:YES];
    HARNESS_CHECK(art.layer.animationKeys.count == 1 && pager.layer.animationKeys.count == 1);
    [NSNotificationCenter.defaultCenter postNotificationName:SGPlayerTransitionNotification object:nil];
    HARNESS_CHECK(!art.layer.animationKeys.count && !pager.layer.animationKeys.count);
    harnessMotion = reduceMotion;
    [sg_swipe trackChanged:sg_state.reverse.lastObject visible:YES];
    HARNESS_CHECK(!art.layer.animationKeys.count && !pager.layer.animationKeys.count);
    harnessMotion = allowMotion;
    pan.finger = CGPointMake(0, -30);
    [pan send:UIGestureRecognizerStateBegan];
    [pan send:UIGestureRecognizerStateCancelled];
    HARNESS_CHECK(!sg_swipe.preview && !feedback.count);

    pager.moving = YES;
    pan.finger = CGPointMake(-75, 0);
    [pan send:UIGestureRecognizerStateBegan];
    pager.contentOffset = CGPointMake(375, 0);
    [pan send:UIGestureRecognizerStateChanged];
    void (^next)(UIImage *) = pendingArtwork[@"Next"];
    if (!next || feedback.count) HARNESS_FAIL(@"no next preview or early tick: clip %@, requests %@, haptics %@, offset %@",
        sg_swipe.preview, pendingArtwork.allKeys, feedback, NSStringFromCGPoint(pager.contentOffset));
    UIView *clip = sg_swipe.preview;
    UIImageView *forward = (id)clip.subviews.lastObject;
    HARNESS_CHECK(!forward.image && forward.frame.origin.x == 30 && clip.subviews.firstObject.frame.origin.x == -10);
    next(picture(UIColor.greenColor, @"B"));
    BarPixel pixel = barPixel(pane.contentView.subviews.lastObject);
    HARNESS_CHECK(pixel.b == pixel.a && !pixel.r && !pixel.g && pixel.a > 0 && pixel.a < 128);
    [pan send:UIGestureRecognizerStateChanged];
    HARNESS_CHECK(!clip.userInteractionEnabled && clip.subviews.firstObject.frame.origin.x == -10);
    HARNESS_CHECK(forward.image && forward.frame.origin.x == 30 && [text.title.text isEqual:@"Next"]);
    SGRBarText *nextText = (id)sg_swipe.metadataPreview.subviews.lastObject;
    HARNESS_CHECK([nextText.title.text isEqual:@"Next"] && [nextText.artists.text isEqual:@"Artist"] &&
                  nextText.frame.origin.x == 225 && !sg_swipe.metadataPreview.userInteractionEnabled);
    HARNESS_CHECK([text convertRect:text.bounds toView:host].origin.x == 273);
    pager.contentOffset = CGPointMake(470, 0);
    [pan send:UIGestureRecognizerStateChanged];
    pager.contentOffset = CGPointMake(475, 0);
    HARNESS_CHECK([feedback isEqual:@[@(SGFeedbackDetent)]]);
    pager.contentOffset = CGPointMake(600, 0);
    pager.moving = NO;
    [pan send:UIGestureRecognizerStateEnded];
    HARNESS_AWAIT(feedback.count == 2);
    fixtureTime += 1;
    HARNESS_AWAIT(forward.frame.origin.x == 0);
    HARNESS_CHECK(([feedback isEqual:@[@(SGFeedbackDetent), @(SGFeedbackSkip)]]));
    HARNESS_CHECK(sg_swipe.preview == clip && clip.window && forward.alpha == 1 && !forward.hidden && art.layer.mask);
    sg_state.track = sg_state.future.firstObject;
    [sg_swipe trackChanged:sg_state.track visible:YES];
    [pan advanceFrame];
    HARNESS_CHECK(art.layer.mask && native.image == original && forward.window && forward.image);
    native.image = picture(UIColor.greenColor, @"B");
    HARNESS_CHECK(native.image != forward.image && native.image.CGImage != forward.image.CGImage);
    [pan advanceFrame];
    HARNESS_CHECK(!sg_swipe.preview && !clip.superview);
    HARNESS_CHECK(!art.layer.mask && !pager.layer.mask && !sg_swipe.metadataPreview && !sg_player.skips);
    HARNESS_CHECK(!art.layer.animationKeys.count && !pager.layer.animationKeys.count);

    sg_state.track = start;
    native.image = original;
    [feedback removeAllObjects];
    pager.contentOffset = CGPointMake(300, 0);
    harnessMotion = reduceMotion;
    pager.moving = YES;
    [pan send:UIGestureRecognizerStateBegan];
    pager.contentOffset = CGPointMake(375, 0);
    [pan send:UIGestureRecognizerStateChanged];
    void (^late)(UIImage *) = pendingArtwork[@"Next"];
    UIView *outgoing = sg_swipe.preview.subviews.firstObject;
    HARNESS_CHECK(outgoing.frame.origin.x == 0 && outgoing.alpha == .75);
    pager.contentOffset = CGPointMake(225, 0);
    [pan send:UIGestureRecognizerStateChanged];
    void (^back)(UIImage *) = pendingArtwork[@"Previous"];
    HARNESS_CHECK(back && late);
    UIImageView *incoming = (id)sg_swipe.preview.subviews.lastObject;
    SGRBarText *previousText = (id)sg_swipe.metadataPreview.subviews.lastObject;
    HARNESS_CHECK([previousText.title.text isEqual:@"Previous"] && [previousText.artists.text isEqual:@"Artist"] &&
                  previousText.frame.origin.x == 0 && previousText.alpha == .25);
    HARNESS_CHECK(!incoming.image && incoming.alpha == .25 && outgoing.alpha == .75);
    UIImage *previous = picture(UIColor.blueColor, @"C");
    back(previous);
    late(picture(UIColor.greenColor, @"B"));
    [pan send:UIGestureRecognizerStateChanged];
    HARNESS_CHECK(incoming.image == previous && !incoming.hidden && incoming.frame.origin.x == 0 && incoming.alpha == .25);
    HARNESS_CHECK(outgoing.frame.origin.x == 0 && outgoing.alpha == .75);
    puts("PASS quarter-page progress before and after delayed artwork, including reduced-motion reversal");
    [pan send:UIGestureRecognizerStateCancelled];
    HARNESS_CHECK([feedback isEqual:@[@(SGFeedbackRelease)]] && !art.layer.mask);

    NSArray *restingViews = host.subviews;
    void (^play)(SPTPlayerTrack *) = ^(SPTPlayerTrack *track) {
        sg_state.track = track;
        [sg_swipe trackChanged:track visible:YES];
    };
    void (^deliver)(NSString *, UIImage *) = ^(NSString *title, UIImage *image) {
        void (^reply)(UIImage *) = pendingArtwork[title];
        HARNESS_CHECK(reply);
        [pendingArtwork removeObjectForKey:title];
        reply(image);
    };
    void (^held)(NSString *) = ^(NSString *digest) {
        [pan advanceFrame];
        UIImageView *cover = (id)sg_swipe.preview.subviews.lastObject;
        HARNESS_CHECK([cover isKindOfClass:UIImageView.class] && cover.window && !cover.hidden && cover.alpha == 1 &&
                      CGRectEqualToRect(cover.frame, sg_swipe.preview.bounds) && [SGAlbumCoverDigest(cover.image) isEqual:digest]);
        HARNESS_CHECK(art.layer.mask && !pager.layer.mask && !sg_swipe.metadataPreview);
        HARNESS_CHECK(!art.layer.animationKeys.count && !pager.layer.animationKeys.count);
    };
    void (^released)(void) = ^{
        [pan advanceFrame];
        HARNESS_CHECK(!sg_swipe.preview && !sg_swipe.metadataPreview && !art.layer.mask && !pager.layer.mask);
        HARNESS_CHECK([host.subviews isEqual:restingViews] && !art.layer.animationKeys.count && !pager.layer.animationKeys.count);
        HARNESS_CHECK(([feedback isEqual:@[@(SGFeedbackDetent), @(SGFeedbackSkip)]]) && !sg_player.skips);
    };
    void (^beginCommit)(BOOL) = ^(BOOL deliverCover) {
        sg_state.track = start;
        native.image = picture(UIColor.redColor, @"A");
        pan.finger = CGPointMake(-75, 0);
        [feedback removeAllObjects];
        [pendingArtwork removeAllObjects];
        pager.contentOffset = CGPointMake(300, 0);
        pager.moving = YES;
        [pan send:UIGestureRecognizerStateBegan];
        pager.contentOffset = CGPointMake(600, 0);
        [pan send:UIGestureRecognizerStateChanged];
        if (deliverCover) deliver(@"Next", picture(UIColor.greenColor, @"B"));
        pager.moving = NO;
        [pan send:UIGestureRecognizerStateEnded];
        HARNESS_AWAIT([feedback.lastObject isEqual:@(SGFeedbackSkip)]);
    };
    void (^commit)(void) = ^{
        beginCommit(YES);
        held(@"B");
    };
    for (NSNumber *reduced in @[@NO, @YES]) {
        harnessMotion = reduced.boolValue ? reduceMotion : allowMotion;
        beginCommit(NO);
        play(second);
        play(third);
        UIImage *previewC = picture(UIColor.blueColor, @"C");
        deliver(@"Previous", previewC);
        native.image = picture(UIColor.redColor, @"A");
        held(@"C");
        native.image = picture(UIColor.greenColor, @"B");
        deliver(@"Next", picture(UIColor.greenColor, @"B"));
        held(@"C");
        native.image = picture(UIColor.blueColor, @"C");
        HARNESS_CHECK(native.image != previewC && native.image.CGImage != previewC.CGImage);
        released();

        commit();
        play(second);
        pan.finger = CGPointMake(75, 0);
        pager.moving = YES;
        [pan send:UIGestureRecognizerStateBegan];
        pager.contentOffset = CGPointMake(525, 0);
        [pan send:UIGestureRecognizerStateChanged];
        UIImageView *carried = (id)sg_swipe.preview.subviews.firstObject;
        HARNESS_CHECK([carried isKindOfClass:UIImageView.class] && [SGAlbumCoverDigest(carried.image) isEqual:@"B"] &&
                      carried.frame.origin.x == (reduced.boolValue ? 0 : 10) && !carried.hidden && art.layer.mask);
        [pan send:UIGestureRecognizerStateCancelled];
        fixtureTime += 1;
        held(@"B");
        pager.contentOffset = CGPointMake(600, 0);
        [feedback removeAllObjects];
        [pan send:UIGestureRecognizerStateBegan];
        pager.contentOffset = CGPointMake(525, 0);
        [pan send:UIGestureRecognizerStateChanged];
        deliver(@"Previous", picture(UIColor.blueColor, @"C"));
        pager.contentOffset = CGPointMake(300, 0);
        pager.moving = NO;
        [pan send:UIGestureRecognizerStateEnded];
        HARNESS_AWAIT([feedback.lastObject isEqual:@(SGFeedbackSkip)]);
        fixtureTime += 1;
        held(@"C");
        native.image = picture(UIColor.blueColor, @"C");
        held(@"C");
        play(third);
        released();
    }
    puts("PASS independent native digests, supersession and chained cancel/recommit in both motion modes");

    harnessMotion = allowMotion;
    sg_state.track = start;
    native.image = picture(UIColor.redColor, @"A");
    pager.contentOffset = CGPointMake(300, 0);
    pan.finger = CGPointMake(-180, 0);
    [feedback removeAllObjects];
    pager.moving = YES;
    [pan send:UIGestureRecognizerStateBegan];
    pager.contentOffset = CGPointMake(480, 0);
    [pan send:UIGestureRecognizerStateChanged];
    deliver(@"Next", picture(UIColor.greenColor, @"B"));
    pager.contentOffset = CGPointMake(600, 0);
    pager.moving = NO;
    [pan send:UIGestureRecognizerStateEnded];
    HARNESS_AWAIT([feedback.lastObject isEqual:@(SGFeedbackSkip)]);
    play(third);
    fixtureTime += 1;
    [pan advanceFrame];
    deliver(@"Previous", picture(UIColor.blueColor, @"C"));
    held(@"C");
    native.image = picture(UIColor.blueColor, @"C");
    released();
    puts("PASS newer playback wins during settlement");

    commit();
    second.metadata = start.metadata;
    play(second);
    released();
    second.metadata = @{@"image_url": @"B", @"album_uri": @"spotify:album:custom"};
    commit();
    fixtureTime += 4;
    released();
    commit();
    play(second);
    native.image = picture(UIColor.grayColor, nil);
    held(@"B");
    fixtureTime += 4;
    released();
    commit();
    play(second);
    fixtureTime += 4;
    held(@"B");
    native.image = picture(UIColor.redColor, @"A");
    [sg_optionsWatcher playerStateDidReport:sg_state];
    held(@"B");
    native.image = picture(UIColor.greenColor, @"B");
    [sg_optionsWatcher playerStateDidReport:sg_state];
    released();
    commit();
    play(second);
    UIImageView *other = [[UIImageView alloc] initWithFrame:art.bounds];
    other.image = picture(UIColor.greenColor, @"B");
    [art addSubview:other];
    held(@"B");
    [other removeFromSuperview];
    HarnessPoster *poster = [[HarnessPoster alloc] initWithFrame:native.bounds];
    poster.image = picture(UIColor.purpleColor, @"B");
    [native addSubview:poster];
    held(@"B");
    customHost = native;
    released();
    [poster removeFromSuperview];
    customHost = nil;
    commit();
    play(second);
    fixtureTime += 4;
    held(@"B");
    [NSNotificationCenter.defaultCenter postNotificationName:SGPlayerTransitionNotification object:nil];
    released();
    puts("PASS shared album, rejected skip, untagged expiry, parked mismatch, custom selection and lifecycle reset");
    sg_state.track = start;
    native.image = original;
    [feedback removeAllObjects];
    pager.moving = NO;
    harnessMotion = allowMotion;
    pan.finger = CGPointMake(-75, 0);
    pager.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    pager.contentOffset = CGPointMake(300, 0);
    [pan send:UIGestureRecognizerStateBegan];
    pager.contentOffset = CGPointMake(225, 0);
    [pan send:UIGestureRecognizerStateChanged];
    SGRBarText *rtlText = (id)sg_swipe.metadataPreview.subviews.lastObject;
    HARNESS_CHECK([rtlText.title.text isEqual:@"Next"] && rtlText.frame.origin.x == -225);
    [NSNotificationCenter.defaultCenter postNotificationName:SGPlayerTransitionNotification object:nil];
    HARNESS_CHECK(!art.layer.mask && !pager.layer.mask && !sg_swipe.preview && !sg_swipe.metadataPreview);
    pager.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;
    sg_state.reverse = @[];
    pager.contentOffset = CGPointZero;
    pan.finger = CGPointMake(170, 0);
    [pan send:UIGestureRecognizerStateBegan];
    CGFloat resisted = sg_swipe.metadataPreview.subviews.firstObject.frame.origin.x;
    HARNESS_CHECK(resisted > 0 && resisted < 170);
    [pan send:UIGestureRecognizerStateEnded];
    HARNESS_AWAIT(feedback.count);
    fixtureTime += 1;
    HARNESS_AWAIT(feedback.count && !pager.layer.mask && !art.layer.mask);
    HARNESS_CHECK([feedback isEqual:@[@(SGFeedbackEdge)]]);
    [sg_swipe followPager:nil artwork:nil];
    [pan send:UIGestureRecognizerStateBegan];
    [pan send:UIGestureRecognizerStateCancelled];
    HARNESS_CHECK(feedback.count == 1 && !sg_player.skips);
    harnessMotion = useHostMotion;
    [pager removeFromSuperview];
    [NSUserDefaults.standardUserDefaults removeObjectForKey:SGRKeyMiniTint];
    [NSUserDefaults.standardUserDefaults removeObjectForKey:SGRKeyMiniTintMode];
    SGPrefsChanged();
    [center postNotificationName:SGRKeyMiniTintMode object:nil];
    HARNESS_CHECK(!pane.contentView.subviews.count && pane.effect);
    [container removeFromSuperview];
    sg_cardGlass = nil;
    [art removeFromSuperview];
    sg_state = saved;
    sg_player = nil;
    pendingArtwork = nil;
    feedback = nil;
    puts("PASS native title and cover progress, shared detent, skip, reverse, cancel, reduced motion, edge and isolation");
}
