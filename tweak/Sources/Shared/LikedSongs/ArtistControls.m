#import "ArtistControls.h"
#import "Core/SGLocalize.h"

@interface SGArtistHeaderSlot : UIView
@property (nonatomic, strong) UIView *nativeHeader, *spacer;
@end

@implementation SGArtistHeaderSlot
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width, height = self.nativeHeader.bounds.size.height;
    self.nativeHeader.frame = CGRectMake(0, 0, width, height);
    self.spacer.frame = CGRectMake(0, height, width, self.spacer.bounds.size.height);
}
@end

@implementation SGArtistControls {
    dispatch_block_t _changed;
    __weak UITableView *_table;
    __weak UIView *_overlay;
    UIView *_spacer;
    SGArtistHeaderSlot *_wrapper;
    BOOL _dismissOnDrag;
}

- (instancetype)initWithList:(SGArtistList *)list changed:(dispatch_block_t)changed {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    _list = list;
    _changed = [changed copy];
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.backgroundColor = UIColor.systemBackgroundColor;
    self.accessibilityIdentifier = @"Retrine.ArtistLiked.Controls";
    _field = [UISearchTextField new];
    _field.placeholder = SGL(@"settings.search.placeholder", @"Search");
    _field.text = list.query;
    _field.keyboardAppearance = UIKeyboardAppearanceDark;
    _field.returnKeyType = UIReturnKeySearch;
    _field.clearButtonMode = UITextFieldViewModeWhileEditing;
    _field.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    _field.adjustsFontForContentSizeCategory = YES;
    _field.delegate = self;
    [_field addTarget:self action:@selector(searchChanged) forControlEvents:UIControlEventEditingChanged | UIControlEventEditingDidEnd];
    [self addSubview:_field];

    _sort = [UIButton buttonWithType:UIButtonTypeSystem];
    _sort.tintColor = UIColor.labelColor;
    [_sort setImage:[UIImage systemImageNamed:@"arrow.up.arrow.down"] forState:UIControlStateNormal];
    _sort.accessibilityLabel = SGL(@"liked.sort", @"Sort by");
    NSArray *titles = @[SGL(@"liked.recent", @"Recently Added"), SGL(@"settings.edit_info.field.title", @"Title"),
                        SGL(@"settings.edit_info.field.artist", @"Artist"), SGL(@"settings.edit_info.field.album", @"Album")];
    NSMutableArray *actions = [NSMutableArray array];
    __weak typeof(self) weakSelf = self;
    for (NSInteger i = 0; i < (NSInteger)titles.count; i++) {
        UIAction *action = [UIAction actionWithTitle:titles[i] image:nil identifier:nil handler:^(UIAction *sender) {
            SGArtistControls *controls = weakSelf;
            if (!controls) return;
            controls.list.order = i;
            controls.sort.accessibilityValue = sender.title;
            controls->_changed();
        }];
        action.state = list.order == i ? UIMenuElementStateOn : UIMenuElementStateOff;
        [actions addObject:action];
    }
    _sort.accessibilityValue = titles[list.order];
    _sort.menu = [UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsSingleSelection children:actions];
    _sort.showsMenuAsPrimaryAction = YES;
    [self addSubview:_sort];
    return self;
}

- (void)searchChanged {
    NSString *query = _field.text ?: @"";
    if (_field.markedTextRange || [_list.query isEqualToString:query]) return;
    _list.query = query;
    _changed();
}

- (BOOL)textFieldShouldReturn:(UITextField *)field {
    [field resignFirstResponder];
    return YES;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    BOOL rtl = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    CGFloat button = 44, margin = 12;
    CGRect area = CGRectInset(self.bounds, margin, 0);
    _sort.frame = CGRectMake(rtl ? margin : CGRectGetMaxX(area) - button, 0, button, area.size.height);
    _field.frame = CGRectMake(rtl ? margin + button : margin, 6, area.size.width - button, area.size.height - 12);
}

- (void)sizeSpacer:(UITraitCollection *)traits {
    UITableView *table = _table;
    _field.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody compatibleWithTraitCollection:traits];
    CGFloat height = MAX(48, ceil(_field.font.lineHeight) + 22);
    if (_spacer.bounds.size.height == height) return;
    CGFloat width = table.bounds.size.width, nativeHeight = _wrapper.nativeHeader.bounds.size.height;
    _spacer.frame = CGRectMake(0, nativeHeight, width, height);
    if (_wrapper) _wrapper.frame = CGRectMake(0, 0, width, nativeHeight + height);
    table.tableHeaderView = _wrapper ?: _spacer;
}

- (void)categoryChanged:(NSNotification *)note {
    if (_table.tableHeaderView != (_wrapper ?: _spacer)) return;
    UIContentSizeCategory category = note.userInfo[UIContentSizeCategoryNewValueKey];
    [self sizeSpacer:[UITraitCollection traitCollectionWithPreferredContentSizeCategory:category]];
    [self position];
}

- (void)installOn:(UIView *)page table:(UITableView *)table header:(UIView *)header {
    _table = table;
    _overlay = header;
    _dismissOnDrag = table.keyboardDismissMode == UIScrollViewKeyboardDismissModeNone;
    if (_dismissOnDrag) table.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    _spacer = [UIView new];
    _spacer.userInteractionEnabled = NO;
    if (table.tableHeaderView) {
        _wrapper = [SGArtistHeaderSlot new];
        _wrapper.autoresizesSubviews = NO;
        _wrapper.nativeHeader = table.tableHeaderView;
        _wrapper.spacer = _spacer;
        [_wrapper addSubview:_spacer];
    }
    [page addSubview:self];
    [self sizeSpacer:self.traitCollection];
    // UITableView removes its previous header when replacing the slot.
    if (_wrapper) [_wrapper insertSubview:_wrapper.nativeHeader atIndex:0];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(categoryChanged:)
        name:UIContentSizeCategoryDidChangeNotification object:nil];
    [self position];
}

- (void)position {
    UITableView *table = _table;
    UIView *page = self.superview, *header = _overlay;
    if (!page || !table || table.tableHeaderView != (_wrapper ?: _spacer)) return;
    CGRect viewport = [table convertRect:table.bounds toView:page];
    CGRect safe = UIEdgeInsetsInsetRect(page.bounds, page.safeAreaInsets);
    CGRect slot = [_spacer convertRect:_spacer.bounds toView:page];
    CGFloat top = MAX(CGRectGetMinY(slot), MAX(CGRectGetMinY(viewport), CGRectGetMinY(safe)));
    if (header && !header.hidden && header.alpha > 0 && [header isDescendantOfView:page] && ![header isDescendantOfView:table]) {
        CGRect overlay = [header convertRect:header.bounds toView:page];
        if (CGRectIntersectsRect(viewport, overlay)) top = MAX(top, CGRectGetMaxY(overlay));
    }
    CGFloat left = MAX(CGRectGetMinX(viewport), CGRectGetMinX(safe));
    CGFloat right = MIN(CGRectGetMaxX(viewport), CGRectGetMaxX(safe));
    CGRect target = CGRectMake(left, top, right - left, slot.size.height);
    if (!CGRectEqualToRect(self.frame, target)) self.frame = target;
}

- (void)detach {
    [NSNotificationCenter.defaultCenter removeObserver:self name:UIContentSizeCategoryDidChangeNotification object:nil];
    [_field resignFirstResponder];
    [self removeFromSuperview];
    UITableView *table = _table;
    if (_dismissOnDrag && table.keyboardDismissMode == UIScrollViewKeyboardDismissModeOnDrag)
        table.keyboardDismissMode = UIScrollViewKeyboardDismissModeNone;
    if (_spacer && table.tableHeaderView == (_wrapper ?: _spacer)) {
        [_wrapper.nativeHeader removeFromSuperview];
        table.tableHeaderView = _wrapper.nativeHeader;
    }
    _wrapper = nil;
    _spacer = nil;
    _overlay = nil;
    _table = nil;
}
@end
