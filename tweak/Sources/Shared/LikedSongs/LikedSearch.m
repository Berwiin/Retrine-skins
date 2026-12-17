#import "LikedSearch.h"
#import "LikedMarks.h"
#import "ArtistList.h"
#import "Core/SGCore.h"
#import "Shared/Navigation/Links.h"
#import "Shared/SpotifyMetadata/SGSpotifyTrack.h"

@interface SGLikedTracks : NSObject
+ (NSDictionary<NSString *, NSArray<NSString *> *> *)searchMetadataIn:(id)page source:(id)source;
@end

static const CGFloat pullDistance = 64;

static BOOL focusNative(UIViewController *page) {
    UISearchController *search = page.navigationItem.searchController;
    if (search && !page.presentedViewController) {
        search.active = YES;
        [search.searchBar.searchTextField becomeFirstResponder];
        return YES;
    }
    UIView *root = page.view;
    UIView *field = SGFirstView(root, ^BOOL(UIView *view) {
        return ([view.accessibilityIdentifier isEqual:@"PL.SearchViewController.SearchBar"] ||
                [view.accessibilityIdentifier isEqual:@"Components.Header.UI.Toolbar.SearchField"]) &&
               SGShownUnder(view, root) && view.userInteractionEnabled && view.alpha > 0 &&
               CGRectIntersectsRect(root.bounds, [view convertRect:view.bounds toView:root]);
    });
    if (!field) return NO;
    UITextField *input = (id)SGFirstView(field, ^BOOL(UIView *view) {
        return [view isKindOfClass:UITextField.class] && [(UITextField *)view isEnabled] && SGShownUnder(view, field);
    });
    if ([input becomeFirstResponder]) return YES;
    if (input) return NO;
    UIControl *button = (id)SGFirstView(field, ^BOOL(UIView *view) {
        if (![view isKindOfClass:UIControl.class] || [view isKindOfClass:UITextField.class]) return NO;
        UIControl *control = (id)view;
        return control.enabled && SGShownUnder(control, field) &&
            (control.allControlEvents & (UIControlEventTouchUpInside | UIControlEventPrimaryActionTriggered));
    });
    if (!button) return [field accessibilityActivate];
    [button sendActionsForControlEvents:(button.allControlEvents & UIControlEventTouchUpInside)
        ? UIControlEventTouchUpInside : UIControlEventPrimaryActionTriggered];
    return YES;
}

@interface SGLikedResults : UIView <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>
@property (nonatomic, strong) UISearchTextField *field;
@property (nonatomic, strong) UITableView *results;
@property (nonatomic, strong) NSLayoutConstraint *collapsed, *expanded;
@property (nonatomic, copy) NSArray<NSString *> *uris, *matches;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSArray<NSString *> *> *metadata;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *index;
@property (nonatomic, copy) dispatch_block_t cancelRequest;
@property (nonatomic, copy) NSArray<NSString *> *missing;
@property (nonatomic, copy) NSString *query;
@end

@implementation SGLikedResults
- (void)dismiss {
    if (!self.userInteractionEnabled) return;
    if (self.cancelRequest) self.cancelRequest();
    self.cancelRequest = nil;
    self.userInteractionEnabled = NO;
    [self.field resignFirstResponder];
    [UIView animateWithDuration:0.18 animations:^{ self.alpha = 0; }
                     completion:^(BOOL finished) { [self removeFromSuperview]; }];
}

- (void)showOn:(UIViewController *)page list:(UICollectionView *)list {
    UIView *root = page.view;
    self.backgroundColor = UIColor.systemBackgroundColor;
    self.layer.cornerRadius = 16;
    self.clipsToBounds = YES;
    self.field = [UISearchTextField new];
    self.field.placeholder = SGL(@"liked.search", @"Title, artist or album");
    self.field.delegate = self;
    self.field.autocorrectionType = UITextAutocorrectionTypeNo;
    self.field.clearButtonMode = UITextFieldViewModeAlways;
    [self.field addTarget:self action:@selector(edit) forControlEvents:UIControlEventEditingChanged];
    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    [close setImage:[UIImage systemImageNamed:@"xmark.circle.fill"] forState:UIControlStateNormal];
    close.accessibilityLabel = SGL(@"common.cancel", @"Cancel");
    [close addTarget:self action:@selector(dismiss) forControlEvents:UIControlEventTouchUpInside];
    self.results = [UITableView new];
    self.results.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.results.dataSource = self;
    self.results.delegate = self;
    self.results.hidden = YES;
    for (UIView *child in @[self.field, close, self.results]) {
        child.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:child];
    }
    self.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:self];
    UILayoutGuide *safe = root.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],
        [self.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],
        [self.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8],
        [self.field.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:8],
        [self.field.trailingAnchor constraintEqualToAnchor:close.leadingAnchor],
        [self.field.topAnchor constraintEqualToAnchor:self.topAnchor constant:8],
        [self.field.heightAnchor constraintGreaterThanOrEqualToConstant:36],
        [close.centerYAnchor constraintEqualToAnchor:self.field.centerYAnchor],
        [close.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [close.widthAnchor constraintEqualToConstant:44],
        [close.heightAnchor constraintEqualToConstant:44],
        [self.results.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.results.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [self.results.topAnchor constraintEqualToAnchor:self.field.bottomAnchor constant:8],
        [self.results.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
    ]];
    self.collapsed = [self.results.heightAnchor constraintEqualToConstant:0];
    self.expanded = [self.bottomAnchor constraintEqualToAnchor:root.keyboardLayoutGuide.topAnchor];
    self.collapsed.active = YES;
    self.alpha = 0;
    [self.field becomeFirstResponder];
    [UIView animateWithDuration:0.2 animations:^{ self.alpha = 1; }];
    self.uris = SGLikedPlaylistURIs(list, page, @[]);
    self.metadata = [[SGLikedTracks searchMetadataIn:page source:list.dataSource] mutableCopy];
    self.index = [NSMutableDictionary dictionary];
    NSMutableArray *missing = [NSMutableArray array];
    for (NSString *uri in self.uris) {
        NSArray *parts = self.metadata[uri];
        if (parts) self.index[uri] = SGLikedNormalized([parts componentsJoinedByString:@"\n"]);
        if (!parts || [parts containsObject:@""]) [missing addObject:uri];
    }
    self.missing = missing;
}

- (BOOL)textFieldShouldReturn:(UITextField *)field {
    [field resignFirstResponder];
    return YES;
}

- (void)edit {
    if (self.field.markedTextRange || !self.userInteractionEnabled) return;
    self.query = SGLikedNormalized(self.field.text);
    if (!self.query.length) { [self dismiss]; return; }
    self.collapsed.active = NO;
    self.expanded.active = YES;
    self.results.hidden = NO;
    if (self.missing.count && !self.cancelRequest) [self loadFrom:0];
    [self filter];
}

- (void)filter {
    NSMutableArray *matches = [NSMutableArray array];
    for (NSString *uri in self.uris)
        if ([self.index[uri] containsString:self.query]) [matches addObject:uri];
    self.matches = matches;
    UILabel *status = [UILabel new];
    status.textAlignment = NSTextAlignmentCenter;
    status.textColor = UIColor.secondaryLabelColor;
    status.numberOfLines = 0;
    status.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    if (self.cancelRequest) status.text = SGL(@"liked.search.loading", @"Searching…");
    else if (!self.uris.count || self.index.count < self.uris.count)
        status.text = SGL(@"liked.search.partial", @"Some songs couldn’t be searched.");
    else if (!matches.count) status.text = SGL(@"settings.player.queue.no_matches", @"No matching tracks.");
    status.frame = CGRectMake(0, 0, self.bounds.size.width, status.text ? 52 : 0);
    self.results.tableFooterView = status.text ? status : nil;
    [self.results reloadData];
}

// FTP's identifier snapshot includes tracks outside its metadata subscription window.
- (void)loadFrom:(NSUInteger)start {
    static const NSUInteger tracksPerRequest = 100;
    NSRange range = NSMakeRange(start, MIN(tracksPerRequest, self.missing.count - start));
    NSArray *batch = [self.missing subarrayWithRange:range];
    NSData *body = SGSpotifyExtensionRequest(batch, @[@(SGSpotifyTrackV4)]);
    __weak typeof(self) weak = self;
    self.cancelRequest = SGSpotifyMetadataRequest(SGSpotifyExtendedMetadataPath, body, ^(NSData *data, NSInteger status, NSError *error) {
        NSMutableDictionary *loaded = [NSMutableDictionary dictionary];
        if (!error && status == 200) SGSpotifyVisitTracks(data, [NSSet setWithArray:batch], ^BOOL(NSString *uri, NSArray *track) {
            enum { name = 2, album = 3, artist = 4 };
            NSString *title = SGPBText(SGPBFirst(track, name));
            if (!title.length) return NO;
            NSMutableArray *artists = [NSMutableArray array];
            for (SGPBField *field in SGTrackFields(track, artist, 2)) {
                NSString *credit = SGPBText(SGPBFirst(SGPBParse(field.payload), name));
                if (credit.length) [artists addObject:credit];
            }
            loaded[uri] = @[title, [artists componentsJoinedByString:@", "], SGPBText(SGPBFirst(SGTrackMessage(track, album), name)) ?: @""];
            return NO;
        });
        dispatch_async(dispatch_get_main_queue(), ^{
            SGLikedResults *live = weak;
            if (!live.cancelRequest) return;
            live.cancelRequest = nil;
            for (NSString *uri in loaded) {
                live.metadata[uri] = loaded[uri];
                live.index[uri] = SGLikedNormalized([loaded[uri] componentsJoinedByString:@"\n"]);
            }
            if (!error && status == 200 && NSMaxRange(range) < live.missing.count) [live loadFrom:NSMaxRange(range)];
            else live.missing = nil;
            [live filter];
        });
    });
}

- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return self.matches.count; }
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"song"] ?:
        [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"song"];
    NSArray *parts = self.metadata[self.matches[path.row]];
    cell.textLabel.text = parts[0];
    cell.detailTextLabel.text = [parts[2] length] ? [NSString stringWithFormat:@"%@ · %@", parts[1], parts[2]] : parts[1];
    return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:YES];
    if (SGOpenSpotifyURI([NSURL URLWithString:self.matches[path.row]])) [self dismiss];
}
@end

@implementation SGLikedSearch {
    __weak UIViewController *_page;
    __weak UICollectionView *_list;
    __weak SGLikedResults *_panel;
}
- (instancetype)initWithPage:(UIViewController *)page list:(UICollectionView *)list {
    if (!(self = [super init])) return nil;
    _page = page;
    _list = list;
    [list.panGestureRecognizer addTarget:self action:@selector(pan:)];
    return self;
}
- (void)pan:(UIPanGestureRecognizer *)pan {
    UICollectionView *list = _list;
    UIViewController *page = _page;
    if (pan.state != UIGestureRecognizerStateEnded || _panel.superview || !page.viewIfLoaded.window ||
        -list.contentOffset.y - list.adjustedContentInset.top < pullDistance ||
        !SGEnabled(SGKeyLikedPullSearch) || focusNative(page)) return;
    SGLikedResults *panel = [SGLikedResults new];
    _panel = panel;
    [panel showOn:page list:list];
}
- (void)detach {
    [_list.panGestureRecognizer removeTarget:self action:@selector(pan:)];
    [_panel dismiss];
}
@end
