#import "../harness-wait.h"
#import "Shared/Player/PlayerEvents.h"
#import "Shared/Haptics/Haptics.h"
#import "Shared/Gestures/Gestures.h"
#import "Shared/Player/SGLastTrack.h"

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
@end
@implementation HarnessPagePan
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

static void checkSwipes(void) {
    UIView *host = [(id)UIApplication.sharedApplication.delegate window].rootViewController.view;
    _TtC18NowPlaying_BarImpl25InformationCollectionView *pager =
        [[_TtC18NowPlaying_BarImpl25InformationCollectionView alloc] initWithFrame:CGRectMake(48, 0, 300, 56)];
    pager.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [host addSubview:pager];
    pager.contentSize = CGSizeMake(900, 56);
    pager.contentOffset = CGPointMake(300, 0);
    UIView *page = makePage(@"Next", nil, NO, @"Artist");
    page.frame = CGRectMake(600, 0, 300, 56);
    [pager addSubview:page];
    placeText(page);
    SGRBarText *text = objc_getAssociatedObject(page, &kTextKey);
    UIView *art = [[UIView alloc] initWithFrame:CGRectMake(4, 8, 40, 40)];
    art.backgroundColor = UIColor.redColor;
    [host addSubview:art];
    [art snapshotViewAfterScreenUpdates:YES];
    HarnessPagePan *pan = [HarnessPagePan new];
    pager.finger = pan;
    SPTPlayerState *saved = sg_state;
    sg_state = [SPTPlayerState new];
    sg_state.track = makeTrack(@"Current", @"Artist");
    sg_state.future = @[makeTrack(@"Next", @"Artist")];
    sg_state.reverse = @[makeTrack(@"Previous", @"Artist")];
    sg_player = [SGHarnessPlayer new];
    feedback = [NSMutableArray array];
    pendingArtwork = [NSMutableDictionary dictionary];
    [sg_swipe followPager:pager artwork:art];
    HARNESS_CHECK(pan.receiver);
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
    next([UIImage systemImageNamed:@"play.fill"]);
    [pan send:UIGestureRecognizerStateChanged];
    HARNESS_CHECK(!clip.userInteractionEnabled && clip.subviews.firstObject.frame.origin.x == -10);
    HARNESS_CHECK(forward.image && forward.frame.origin.x == 30 && [text.title.text isEqual:@"Next"]);
    HARNESS_CHECK([text convertRect:text.bounds toView:host].origin.x == 273);
    pager.contentOffset = CGPointMake(470, 0);
    [pan send:UIGestureRecognizerStateChanged];
    pager.contentOffset = CGPointMake(475, 0);
    HARNESS_CHECK([feedback isEqual:@[@(SGFeedbackDetent)]]);
    pager.contentOffset = CGPointMake(600, 0);
    pager.moving = NO;
    [pan send:UIGestureRecognizerStateEnded];
    HARNESS_AWAIT(!sg_swipe.preview);
    HARNESS_CHECK(([feedback isEqual:@[@(SGFeedbackDetent), @(SGFeedbackSkip)]]));
    HARNESS_CHECK(!art.layer.mask && !sg_player.skips);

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
    HARNESS_CHECK(!incoming.image && incoming.alpha == .25 && outgoing.alpha == .75);
    UIImage *previous = [UIImage systemImageNamed:@"backward.fill"];
    back(previous);
    late([UIImage systemImageNamed:@"forward.fill"]);
    [pan send:UIGestureRecognizerStateChanged];
    HARNESS_CHECK(incoming.image == previous && !incoming.hidden && incoming.frame.origin.x == 0 && incoming.alpha == .25);
    HARNESS_CHECK(outgoing.frame.origin.x == 0 && outgoing.alpha == .75);
    puts("PASS quarter-page progress before and after delayed artwork, including reduced-motion reversal");
    [pan send:UIGestureRecognizerStateCancelled];
    HARNESS_CHECK([feedback isEqual:@[@(SGFeedbackRelease)]] && !art.layer.mask);
    [feedback removeAllObjects];
    pager.moving = NO;
    pager.contentOffset = CGPointZero;
    pan.finger = CGPointMake(170, 0);
    [pan send:UIGestureRecognizerStateBegan];
    [pan send:UIGestureRecognizerStateEnded];
    HARNESS_AWAIT(feedback.count);
    HARNESS_CHECK([feedback isEqual:@[@(SGFeedbackEdge)]]);
    [sg_swipe followPager:nil artwork:nil];
    [pan send:UIGestureRecognizerStateBegan];
    [pan send:UIGestureRecognizerStateCancelled];
    HARNESS_CHECK(feedback.count == 1 && !sg_player.skips);
    harnessMotion = useHostMotion;
    [pager removeFromSuperview];
    [art removeFromSuperview];
    sg_state = saved;
    sg_player = nil;
    pendingArtwork = nil;
    feedback = nil;
    puts("PASS native title and cover progress, shared detent, skip, reverse, cancel, reduced motion, edge and isolation");
}
