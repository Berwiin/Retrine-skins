#import "CustomVideo.h"
#import "CustomVideoPlayback.h"
#import "Core/SGLocalize.h"
#import "Core/SGGlass.h"
#import "Core/SGTopController.h"
#import <PhotosUI/PhotosUI.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/runtime.h>

static NSString *currentKey(void) {
    return SGCustomVideoKey(SGURIString(SGPlayerState().track.URI));
}

static NSString *videoTitle(void) {
    return SGL(@"player.video.title", @"Music Video");
}

static NSString *videoError(void) {
    return SGL(@"player.video.error", @"Couldn’t open the video. Choose a playable MP4, MOV, or M4V file.");
}

static void showError(UIViewController *host, NSString *message) {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:videoTitle() message:message preferredStyle:UIAlertControllerStyleAlert];
    SGPresentDark(alert);
    [alert addAction:[UIAlertAction actionWithTitle:SGL(@"common.ok", @"OK") style:UIAlertActionStyleDefault handler:nil]];
    [host presentViewController:alert animated:YES completion:nil];
}

@interface SGCustomVideoPicker : NSObject <UIDocumentPickerDelegate, PHPickerViewControllerDelegate>
@property (nonatomic, copy) SGCustomVideoImport (^selected)(void);
@end

@implementation SGCustomVideoPicker
- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    SGCustomVideoImport deliver = self.selected();
    deliver(urls.firstObject);
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    NSItemProvider *provider = results.firstObject.itemProvider;
    if (!provider) {
        [picker dismissViewControllerAnimated:YES completion:nil];
        return;
    }
    SGCustomVideoImport deliver = self.selected();
    [picker dismissViewControllerAnimated:YES completion:^{
        [provider loadFileRepresentationForTypeIdentifier:UTTypeMovie.identifier completionHandler:^(NSURL *url, NSError *error) {
            // The provider removes its temporary representation as soon as this callback returns.
            NSURL *copy = nil;
            if (url) {
                NSURL *tmp = [[NSURL fileURLWithPath:NSTemporaryDirectory()] URLByAppendingPathComponent:NSUUID.UUID.UUIDString];
                tmp = [tmp URLByAppendingPathExtension:url.pathExtension];
                NSFileManager *fm = NSFileManager.defaultManager;
                if ([fm moveItemAtURL:url toURL:tmp error:nil] || [fm copyItemAtURL:url toURL:tmp error:nil]) copy = tmp;
            }
            dispatch_async(dispatch_get_main_queue(), ^{ deliver(copy); });
        }];
    }];
}

- (void)presentIn:(UIViewController *)host photos:(BOOL)photos {
    UIViewController *picker;
    if (photos) {
        PHPickerConfiguration *configuration = [PHPickerConfiguration new];
        configuration.filter = PHPickerFilter.videosFilter;
        configuration.preferredAssetRepresentationMode = PHPickerConfigurationAssetRepresentationModeCurrent;
        PHPickerViewController *library = [[PHPickerViewController alloc] initWithConfiguration:configuration];
        library.delegate = self;
        picker = library;
    } else {
        NSMutableArray *types = [NSMutableArray array];
        for (NSString *ext in SGCustomVideoExtensions()) [types addObject:[UTType typeWithFilenameExtension:ext]];
        UIDocumentPickerViewController *files = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:types asCopy:YES];
        files.delegate = self;
        picker = files;
    }
    static char delegateKey;
    objc_setAssociatedObject(picker, &delegateKey, self, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [host presentViewController:picker animated:YES completion:nil];
}
@end

@interface SGCustomVideoSurface : UIView
@end
@implementation SGCustomVideoSurface
+ (Class)layerClass { return AVPlayerLayer.class; }
@end

@interface SGCustomVideoPlayerController : UIViewController <SGPlayerStateObserver>
@property (nonatomic, copy) NSString *key;
@property (nonatomic, strong) UIView *stage;
@property (nonatomic) BOOL visible, fill;
- (void)close;
- (void)failed:(BOOL)failed;
@end

@interface SGCustomVideo ()
@property (nonatomic, weak) SGCustomVideoPlayerController *viewer;
@end

@implementation SGCustomVideo {
    SGCustomVideoStore *_store;
    SGCustomVideoPlayback *_playback;
    SGCustomVideoSurface *_surface;
    UIView *(^_cover)(void);
    void (^_motionChanged)(UIView *);
    NSMutableSet<NSString *> *_hidden;
}

+ (instancetype)shared {
    static SGCustomVideo *videos;
    if (!videos) videos = [self new];
    return videos;
}

- (instancetype)init {
    if (!(self = [super init])) return nil;
    _store = [SGCustomVideoStore new];
    _hidden = [NSMutableSet set];
    _playback = [[SGCustomVideoPlayback alloc] initWithStore:_store];
    __weak typeof(self) weak = self;
    _playback.visible = ^BOOL(NSString *key) { return [weak target:key] != nil; };
    _playback.display = ^(AVPlayer *player, BOOL failed) {
        [weak display:player failed:failed];
    };
    return self;
}

- (UIView *)target:(NSString *)key {
    if (_viewer) return _viewer.visible && [_viewer.key isEqual:key] ? _viewer.stage : nil;
    return _cover && ![_hidden containsObject:key] ? _cover() : nil;
}

- (BOOL)fullscreen { return _viewer != nil; }

- (void)useCover:(UIView *(^)(void))cover motionChanged:(void (^)(UIView *))changed {
    _cover = [cover copy];
    _motionChanged = [changed copy];
    [self refresh];
}

- (void)place {
    if (!_surface) return;
    UIView *target = [self target:currentKey()];
    if (!target) return;
    if (_surface.superview != target) [target addSubview:_surface];
    _surface.frame = target.bounds;
    ((AVPlayerLayer *)_surface.layer).videoGravity = _viewer.fill ? AVLayerVideoGravityResizeAspectFill : AVLayerVideoGravityResizeAspect;
}

- (void)display:(AVPlayer *)player failed:(BOOL)failed {
    [_viewer failed:failed];
    if (player) {
        _surface = [SGCustomVideoSurface new];
        _surface.userInteractionEnabled = NO;
        _surface.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _surface.clipsToBounds = YES;
        _surface.backgroundColor = UIColor.blackColor;
        ((AVPlayerLayer *)_surface.layer).player = player;
        [self place];
    } else if (_surface) {
        ((AVPlayerLayer *)_surface.layer).player = nil;
        [_surface removeFromSuperview];
        _surface = nil;
    } else return;
    if (_motionChanged) _motionChanged(_surface);
}

- (void)refresh {
    _playback.fullscreen = _viewer.visible;
    [_playback refresh];
    [self place];
}

- (void)pick:(BOOL)photos in:(UIViewController *)host key:(NSString *)key {
    if (!_store) {
        showError(host, videoError());
        return;
    }
    SGCustomVideoPicker *picker = [SGCustomVideoPicker new];
    __weak UIViewController *presenter = host;
    picker.selected = ^SGCustomVideoImport {
        return [self->_store beginImportForTrack:key completion:^(SGCustomVideoImportResult result) {
            if (result == SGCustomVideoImportSaved) [self refresh];
            else if (result == SGCustomVideoImportFailed) showError(presenter, videoError());
        }];
    };
    [picker presentIn:host photos:photos];
}

- (void)remove:(NSString *)key in:(UIViewController *)host {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:SGL(@"player.video.confirm", @"Remove this music video?")
        message:nil preferredStyle:UIAlertControllerStyleAlert];
    SGPresentDark(alert);
    [alert addAction:[UIAlertAction actionWithTitle:SGL(@"common.cancel", @"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:SGL(@"common.remove", @"Remove") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        if (![self->_store removeForTrack:key]) {
            showError(host, SGL(@"player.video.remove_error", @"Couldn’t remove the music video."));
            return;
        }
        [self->_hidden removeObject:key];
        [self refresh];
        if ([self.viewer.key isEqual:key]) [self.viewer close];
    }]];
    [host presentViewController:alert animated:YES completion:nil];
}

- (UIMenu *)menuFrom:(__weak UIView *)anchor sheet:(__weak UIViewController *)sheet {
    NSString *key = currentKey();
    if (!key) return nil;
    BOOL attached = [_store fileForTrack:key] != nil;
    BOOL watching = _viewer != nil;
    void (^present)(void (^)(UIViewController *)) = ^(void (^operation)(UIViewController *)) {
        if (!anchor.window || ![key isEqual:currentKey()]) return;
        UIViewController *host = sheet.presentingViewController;
        if (host) {
            [sheet dismissViewControllerAnimated:YES completion:^{
                if ([key isEqual:currentKey()]) operation(host);
            }];
        } else operation(SGTopControllerInWindow(anchor.window, nil, nil));
    };
    NSMutableArray *items = [NSMutableArray array];
    if (attached && !watching) {
        [items addObject:[UIAction actionWithTitle:SGL(@"player.video.watch", @"Watch Full Screen") image:[UIImage systemImageNamed:@"play.rectangle"]
            identifier:nil handler:^(UIAction *action) {
                present(^(UIViewController *host) {
                    SGCustomVideoPlayerController *viewer = [SGCustomVideoPlayerController new];
                    viewer.key = key;
                    viewer.modalPresentationStyle = UIModalPresentationFullScreen;
                    SGPresentDark(viewer);
                    [host presentViewController:viewer animated:YES completion:nil];
                });
            }]];
        if (_cover) {
            UIAction *toggle = [UIAction actionWithTitle:SGL(@"player.video.inline", @"Show on Cover") image:[UIImage systemImageNamed:@"square"]
                identifier:nil handler:^(UIAction *action) {
                    if (![key isEqual:currentKey()]) return;
                    if ([self->_hidden containsObject:key]) [self->_hidden removeObject:key];
                    else [self->_hidden addObject:key];
                    [self refresh];
                }];
            toggle.state = [_hidden containsObject:key] ? UIMenuElementStateOff : UIMenuElementStateOn;
            [items addObject:toggle];
        }
    }
    UIAction *files = [UIAction actionWithTitle:SGL(@"settings.artist.logo.files", @"Choose from Files") image:[UIImage systemImageNamed:@"folder"]
        identifier:nil handler:^(UIAction *action) { present(^(UIViewController *host) { [self pick:NO in:host key:key]; }); }];
    UIAction *photos = [UIAction actionWithTitle:SGL(@"settings.artist.logo.photos", @"Choose from Photos") image:[UIImage systemImageNamed:@"photo"]
        identifier:nil handler:^(UIAction *action) { present(^(UIViewController *host) { [self pick:YES in:host key:key]; }); }];
    NSString *title = attached ? SGL(@"settings.audioeffects.presets.action.replace", @"Replace") : SGL(@"player.video.add", @"Add Video");
    [items addObject:[UIMenu menuWithTitle:title image:[UIImage systemImageNamed:attached ? @"arrow.triangle.2.circlepath" : @"plus"]
        identifier:nil options:0 children:@[files, photos]]];
    if (attached) {
        UIAction *remove = [UIAction actionWithTitle:SGL(@"common.remove", @"Remove") image:[UIImage systemImageNamed:@"trash"]
            identifier:nil handler:^(UIAction *action) { present(^(UIViewController *host) { [self remove:key in:host]; }); }];
        remove.attributes = UIMenuElementAttributesDestructive;
        [items addObject:remove];
    }
    return [UIMenu menuWithTitle:videoTitle() image:[UIImage systemImageNamed:@"film"] identifier:@"customVideo" options:0 children:items];
}
@end

@implementation SGCustomVideoPlayerController {
    UIStackView *_chrome;
    UIButton *_play, *_resize;
    UILabel *_error;
    BOOL _watchRotation;
}

- (BOOL)prefersStatusBarHidden { return YES; }
- (BOOL)prefersHomeIndicatorAutoHidden { return _chrome.hidden; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskAllButUpsideDown; }

- (UIButton *)button:(NSString *)symbol label:(NSString *)label action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setImage:[UIImage systemImageNamed:symbol] forState:UIControlStateNormal];
    button.accessibilityLabel = label;
    button.tintColor = UIColor.whiteColor;
    if (action) [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blackColor;
    _stage = [UIView new];
    [self.view addSubview:_stage];
    [_stage addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(toggleChrome)]];
    _error = [UILabel new];
    _error.text = videoError();
    _error.numberOfLines = 0;
    _error.textAlignment = NSTextAlignmentCenter;
    _error.textColor = UIColor.whiteColor;
    _error.hidden = YES;
    [self.view addSubview:_error];
    UIButton *close = [self button:@"xmark" label:SGL(@"settings.cover_viewer.close", @"Close") action:@selector(close)];
    _play = [self button:@"play.fill" label:nil action:@selector(togglePlay)];
    _resize = [self button:@"arrow.up.left.and.arrow.down.right" label:SGL(@"player.video.fill", @"Fill Screen") action:@selector(resize)];
    UIButton *more = [self button:@"ellipsis" label:SGL(@"menu.more", @"More") action:NULL];
    more.showsMenuAsPrimaryAction = YES;
    _chrome = [[UIStackView alloc] initWithArrangedSubviews:@[close, _play, _resize, more]];
    _chrome.distribution = UIStackViewDistributionFillEqually;
    _chrome.backgroundColor = [UIColor colorWithWhite:0.1 alpha:0.78];
    [self.view addSubview:_chrome];
    SGAddPlayerStateObserver(self);
    _watchRotation = UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPhone;
    if (_watchRotation) {
        [UIDevice.currentDevice beginGeneratingDeviceOrientationNotifications];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(rotate:) name:UIDeviceOrientationDidChangeNotification object:nil];
    }
}

- (void)dealloc {
    if (_watchRotation) [UIDevice.currentDevice endGeneratingDeviceOrientationNotifications];
}

- (void)rotate:(NSNotification *)note {
    [self.view setNeedsLayout];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    // Spotify's iPhone window can be locked to portrait. Rotate just this surface and its controls.
    UIDeviceOrientation direction = UIDevice.currentDevice.orientation;
    CGRect bounds = self.view.bounds;
    BOOL sideways = _watchRotation && bounds.size.height > bounds.size.width && UIDeviceOrientationIsLandscape(direction);
    CGAffineTransform transform = sideways ? CGAffineTransformMakeRotation(direction == UIDeviceOrientationLandscapeLeft ? M_PI_2 : -M_PI_2)
                                          : CGAffineTransformIdentity;
    CGRect canvas = CGRectApplyAffineTransform(bounds, transform);
    CGRect safe = CGRectApplyAffineTransform(self.view.safeAreaLayoutGuide.layoutFrame, CGAffineTransformInvert(transform));
    CGPoint center = CGPointMake(CGRectGetMidX(bounds), CGRectGetMidY(bounds));
    _stage.bounds = (CGRect){CGPointZero, canvas.size};
    _stage.center = center;
    _stage.transform = transform;
    const CGFloat height = 48, gap = 16;
    _chrome.bounds = CGRectMake(0, 0, MIN(256, safe.size.width), height);
    _chrome.layer.cornerRadius = height / 2;
    CGPoint offset = CGPointApplyAffineTransform(CGPointMake(0, safe.size.height / 2 - height / 2 - gap), transform);
    CGRect layout = self.view.safeAreaLayoutGuide.layoutFrame;
    _chrome.center = CGPointMake(CGRectGetMidX(layout) + offset.x, CGRectGetMidY(layout) + offset.y);
    _chrome.transform = transform;
    _error.bounds = CGRectMake(0, 0, MAX(0, safe.size.width - 2 * gap), safe.size.height);
    _error.center = center;
    _error.transform = transform;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    SGCustomVideo *videos = SGCustomVideos();
    videos.viewer = self;
    _visible = YES;
    UIButton *more = _chrome.arrangedSubviews.lastObject;
    more.menu = [videos menuFrom:more sheet:nil];
    [self playerStateDidChange:SGPlayerState()];
    [videos refresh];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    _visible = NO;
    [SGCustomVideos() refresh];
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    SGCustomVideo *videos = SGCustomVideos();
    if (videos.viewer == self && !self.presentedViewController) {
        videos.viewer = nil;
        [videos refresh];
    }
}

- (void)playerStateDidChange:(SPTPlayerState *)state {
    if (![_key isEqual:currentKey()]) {
        [self close];
        return;
    }
    [_play setImage:[UIImage systemImageNamed:state.isPaused ? @"play.fill" : @"pause.fill"] forState:UIControlStateNormal];
    _play.accessibilityLabel = state.isPaused ? SGL(@"settings.player.landscape.play", @"Play") : SGL(@"settings.player.landscape.pause", @"Pause");
}

- (void)failed:(BOOL)failed { _error.hidden = !failed; }

- (void)togglePlay {
    id<SPTPlayer> player = SGPlayerInstance();
    if (SGPlayerState().isPaused) [player resume:nil];
    else [player pause:nil];
}

- (void)toggleChrome {
    _chrome.hidden = !_chrome.hidden;
    [self setNeedsUpdateOfHomeIndicatorAutoHidden];
}

- (void)resize {
    _fill = !_fill;
    [_resize setImage:[UIImage systemImageNamed:_fill ? @"arrow.down.right.and.arrow.up.left" : @"arrow.up.left.and.arrow.down.right"]
             forState:UIControlStateNormal];
    _resize.accessibilityLabel = _fill ? SGL(@"player.video.fit", @"Fit to Screen") : SGL(@"player.video.fill", @"Fill Screen");
    [SGCustomVideos() refresh];
}

- (void)close {
    [self.presentingViewController dismissViewControllerAnimated:YES completion:nil];
}
@end
