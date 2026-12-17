#import <UIKit/UIKit.h>
#import "../harness-fail.h"
#import "toolbar.inc"

NSString *const SGRPlaylistListIdentifier = @"Playlist.List";
UIView *SGRPlaylistPageOf(UIView *view) { return view.superview; }
CGFloat SGRPlaylistRestingOffset(UIScrollView *list) { return -list.adjustedContentInset.top; }

@interface HeaderContent : UIViewController @end
@implementation HeaderContent
- (CGPoint)snapOffset { return CGPointMake(0, -506); }
@end

@interface PlaylistHeader : UIViewController
@property(nonatomic) CGFloat minimumHeight;
@property(nonatomic, strong) HeaderContent *contentViewController;
@end
@implementation PlaylistHeader
- (instancetype)init {
    if ((self = [super init])) {
        _minimumHeight = 103;
        _contentViewController = [HeaderContent new];
        [self addChildViewController:_contentViewController];
        self.view.accessibilityIdentifier = @"PL.Header";
        [self.view addSubview:_contentViewController.view];
    }
    return self;
}
@end

@interface InsetList : UIScrollView @end
@implementation InsetList
- (UIEdgeInsets)adjustedContentInset { return UIEdgeInsetsMake(687, 0, 0, 0); }
@end

__attribute__((objc_runtime_name("_TtC35ListUXPlatform_FreeTierPlaylistImpl17FTPViewController")))
@interface PlaylistController : UIViewController <UIScrollViewDelegate> @end
@implementation PlaylistController
- (void)scrollViewWillEndDragging:(UIScrollView *)scroll withVelocity:(CGPoint)velocity targetContentOffset:(inout CGPoint *)target {
    if (target->y < -506) target->y = target->y <= -573 ? -640 : -506;
}
@end

static void checkFindRelease(void) {
    PlaylistController *controller = [PlaylistController new];
    InsetList *list = [InsetList new];
    [controller.view addSubview:list];
    PlaylistHeader *header = [PlaylistHeader new];
    [controller addChildViewController:header];
    [controller.view addSubview:header.view];
    list.accessibilityIdentifier = SGRPlaylistListIdentifier;
    list.contentInset = UIEdgeInsetsMake(640, 0, 0, 0);
    const struct { CGFloat proposed, stop; } steps[] = {{-604, -604}, {-544, -544}, {-650, -640}};
    for (size_t i = 0; i < sizeof steps / sizeof steps[0]; i++) {
        CGPoint target = CGPointMake(0, steps[i].proposed);
        [controller scrollViewWillEndDragging:list withVelocity:CGPointZero targetContentOffset:&target];
        HARNESS_CHECK(target.y == steps[i].stop);
    }
}

static void checkNestedToolbar(UIView *page) {
    UICollectionView *list = [[UICollectionView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) collectionViewLayout:[UICollectionViewFlowLayout new]];
    list.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    list.accessibilityIdentifier = SGRPlaylistListIdentifier;
    [page addSubview:list];
    list.contentSize = CGSizeMake(320, 800);
    CGFloat edge = page.safeAreaInsets.top + 44;
    UIView *toolbar = [[UIView alloc] initWithFrame:CGRectMake(0, edge+32, 320, 32)];
    [list addSubview:toolbar];
    Class chips = objc_allocateClassPair(UIView.class, "Toolbar_Core.ToolbarChipCollectionView", 0);
    objc_registerClassPair(chips);
    UIView *row = [[chips alloc] initWithFrame:toolbar.bounds];
    [toolbar addSubview:row];
    toolbarPass(toolbar);
    list.contentOffset = CGPointMake(0, 48);
    HARNESS_CHECK(fabs(row.layer.opacity-0.5) < 0.001 && row.userInteractionEnabled);
    toolbar.frame = CGRectOffset(toolbar.frame, 0, 32);
    list.contentOffset = CGPointMake(0, 64);
    HARNESS_CHECK(row.layer.opacity == 0 && !row.userInteractionEnabled);
    list.contentOffset = CGPointZero;
    HARNESS_CHECK(row.layer.opacity == 1 && row.userInteractionEnabled);
}

@interface MockDefaultToolbarElement : UIView @end
@implementation MockDefaultToolbarElement @end

__attribute__((objc_runtime_name("_TtC35ListUXPlatform_FreeTierPlaylistImpl25FTPCollectionViewDelegate")))
@interface PlaylistDelegate : NSObject <UICollectionViewDelegate>
@property(nonatomic, weak) UIView *toolbar;
@end
@implementation PlaylistDelegate
- (void)scrollViewDidScroll:(UIScrollView *)scroll {
    self.toolbar.frame = CGRectMake(0, MAX(60, 8 - scroll.contentOffset.y), 320, 32);
}
@end

@interface TestList : UICollectionView
@property(nonatomic, strong) PlaylistDelegate *playlistDelegate;
@property(nonatomic, strong) PlaylistHeader *header;
@end
@implementation TestList
- (void)didMoveToSuperview {
    [super didMoveToSuperview];
    if (!self.superview) return;
    self.accessibilityIdentifier = SGRPlaylistListIdentifier;
    self.playlistDelegate = [PlaylistDelegate new];
    self.delegate = self.playlistDelegate;
    self.header = [PlaylistHeader new];
    [self.superview addSubview:self.header.view];
}
@end

static void checkFreeToolbar(Class listClass) {
    UIView *page = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 844)];
    TestList *list = [[listClass alloc] initWithFrame:page.bounds collectionViewLayout:[UICollectionViewFlowLayout new]];
    [page addSubview:list];
    list.contentInset = UIEdgeInsetsMake(640, 0, 0, 0);
    UIView *row = [[MockDefaultToolbarElement alloc] initWithFrame:CGRectMake(0, 640, 320, 32)];
    [page addSubview:row];
    UIScrollView *chips = [[UIScrollView alloc] initWithFrame:row.bounds];
    chips.contentSize = CGSizeMake(527, 32);
    [row addSubview:chips];
    list.contentOffset = CGPointMake(0, -640);
    list.contentOffset = CGPointMake(0, -639.75);
    HARNESS_CHECK([page hitTest:CGPointMake(120, 656) withEvent:nil] == chips);
    // Offset arrives before Spotify's next sibling layout.
    list.contentOffset = CGPointMake(0, -628);
    HARNESS_CHECK(row.alpha == 1);
}

@interface MixPage : UIView @end
@implementation MixPage
- (UIEdgeInsets)safeAreaInsets { return UIEdgeInsetsMake(47, 0, 34, 0); }
@end

static void checkMix(Class listClass, Class pageClass, BOOL delayed) {
    UIView *page = [[pageClass alloc] initWithFrame:CGRectMake(0, 0, 390, 844)];
    TestList *list = [[listClass alloc] initWithFrame:page.bounds collectionViewLayout:[UICollectionViewFlowLayout new]];
    [page addSubview:list];
    list.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    list.contentInset = UIEdgeInsetsMake(500.3, 0, 0, 0);
    list.contentSize = CGSizeMake(390, 2000);
    UIView *row = [MockDefaultToolbarElement new];
    [page addSubview:row];
    const struct { CGFloat offset, y, alpha; } steps[] = {
        {-500.3, 508 + 1./3, 1}, {-499.7, 507 + 2./3, 1},
        {-270.3, 278 + 1./3, 1}, {-105.3, 113 + 1./3, 1},
        {-70.3, 107, 0}, {99.7, 107, 0}, {-105.3, 113 + 1./3, 1}, {-500.3, 508 + 1./3, 1},
        {-99, 107, 1}, {-87, 107, 0.5}, {149.7, 107, 0}, {-99, 107, 1}
    };
    for (size_t i = 0; i < sizeof steps / sizeof steps[0]; i++) {
        CGRect frame = CGRectMake(0, steps[i].y, 390, 52);
        if (!delayed || !i) row.frame = frame;
        [list setContentOffset:CGPointMake(0, steps[i].offset) animated:NO];
        if (delayed) row.frame = frame;
        if (row.alpha != steps[i].alpha || row.userInteractionEnabled != (steps[i].alpha == 1))
            HARNESS_FAIL(@"Mix at %.1f: alpha %.3f, touches %d", steps[i].offset, row.alpha, row.userInteractionEnabled);
    }
}

__attribute__((objc_runtime_name("_TtC35ListUXPlatform_FreeTierPlaylistImpl32FTPTouchCancellingCollectionView")))
@interface LegacyList : TestList @end
@implementation LegacyList @end
#if !LEGACY_LIST
__attribute__((objc_runtime_name("_TtC35ListUXPlatform_FreeTierPlaylistImpl25FTPPlaylistCollectionView")))
@interface PlaylistList : TestList @end
@implementation PlaylistList @end
#endif

static void check(Class listClass, Class rowClass) {
    UIView *page = [UIView new];
    TestList *list = [[listClass alloc] initWithFrame:CGRectMake(0, 0, 320, 400)
                                collectionViewLayout:[UICollectionViewFlowLayout new]];
    UIView *row = [rowClass new];
    [page addSubview:list];
    [page addSubview:row];
    list.playlistDelegate.toolbar = row;
    list.header.minimumHeight = 56;
    list.contentInset = UIEdgeInsetsMake(92, 0, 0, 0);
    list.contentSize = CGSizeMake(320, 800);
    BOOL isChip = rowClass == MockDefaultToolbarElement.class;
    if (!isChip) row.alpha = 0.75;
    const struct { CGFloat offset, alpha; } steps[] = {
        {-92, 1}, {-72, 1}, {-52, 1}, {-40, 0.5}, {-28, 0}, {-12, 0},
        {-40, 0.5}, {-51, 23./24}, {-52, 1}, {-53, 1}, {-92, 1},
        {-72, 1}, {-28, 0}, {-40, 0.5}, {-72, 1}
    };
    for (size_t i = 0; i < sizeof steps / sizeof steps[0]; i++) {
        list.contentOffset = CGPointMake(0, steps[i].offset);
        CGFloat alpha = isChip ? steps[i].alpha : 0.75;
        BOOL touches = !isChip || steps[i].alpha == 1;
        if (fabs(row.alpha - alpha) > 0.002 || row.userInteractionEnabled != touches)
            HARNESS_FAIL(@"%@ at %.0f: alpha %.3f (wanted %.3f), touches %d (wanted %d)",
                         rowClass, steps[i].offset, row.alpha, alpha, row.userInteractionEnabled, touches);
        HARNESS_CHECK(list.contentOffset.y == steps[i].offset && list.alpha == 1 && list.userInteractionEnabled);
    }
}

@interface ChipPage : UIViewController @end
@implementation ChipPage
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    checkFindRelease();
    checkMix(LegacyList.class, MixPage.class, YES);
    checkFreeToolbar(LegacyList.class);
    check(LegacyList.class, MockDefaultToolbarElement.class);
    check(LegacyList.class, UIView.class);
#if !LEGACY_LIST
    checkMix(PlaylistList.class, MixPage.class, NO);
    checkMix(PlaylistList.class, MixPage.class, YES);
    checkMix(PlaylistList.class, UIView.class, YES);
    checkFreeToolbar(PlaylistList.class);
    check(PlaylistList.class, MockDefaultToolbarElement.class);
    check(PlaylistList.class, UIView.class);
#endif
    checkNestedToolbar(self.view);
    puts("Playlist chip row: passed");
    exit(0);
}
@end

@interface ChipApp : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@end
@implementation ChipApp
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    self.window.rootViewController = [ChipPage new];
    return YES;
}
@end

int main(int argc, char **argv) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass(ChipApp.class)); }
}
