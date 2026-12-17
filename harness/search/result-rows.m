// The results page's rows (Redesigned/Search/SearchResultColor.x): the top result on its card and nothing of it left
// on a row that stops being the top, covers rounded but an artist's circle kept, and the live suggestions inked by
// what is typed under a hairline.
#import "result-mocks.h"

static const CGRect kRow = {{0, 0}, {300, 64}};

@interface ResultRow : NSObject
@property(nonatomic, strong) _TtC12Element_List18CollectionViewCell *cell;
@property(nonatomic, strong) Cover *cover;
@property(nonatomic, strong) UILabel *title;
@property(nonatomic, strong) UILabel *subtitle;
@end
@implementation ResultRow
@end

static UIFont *spotifyFont;
static UIColor *spotifyGray;

// A result as the list draws it: a 48pt cover 16pt in, the title and under it the kind and the artist.
static ResultRow *resultRow(UICollectionView *list, CGFloat coverRadius) {
    ResultRow *row = [ResultRow new];
    row.cell = [[_TtC12Element_List18CollectionViewCell alloc] initWithFrame:kRow];
    [list addSubview:row.cell];
    row.cover = [[Cover alloc] initWithFrame:CGRectMake(16, 8, 48, 48)];
    row.cover.layer.cornerRadius = coverRadius;
    [row.cell.contentView addSubview:row.cover];
    row.title = [[UILabel alloc] initWithFrame:CGRectMake(76, 12, 200, 20)];
    row.title.text = @"Title";
    row.title.font = spotifyFont;
    row.title.textColor = UIColor.whiteColor;
    row.subtitle = [[UILabel alloc] initWithFrame:CGRectMake(76, 34, 200, 18)];
    row.subtitle.text = @"Album, Artist";
    row.subtitle.font = spotifyFont;
    row.subtitle.textColor = spotifyGray;
    for (UIView *v in @[row.title, row.subtitle]) [row.cell.contentView addSubview:v];
    return row;
}

static UIView *cardOf(ResultRow *row) {
    UIView *first = row.cell.subviews.firstObject;
    return first == row.cell.contentView ? nil : first;
}

static BOOL isBold(UILabel *label) { return (label.font.fontDescriptor.symbolicTraits & UIFontDescriptorTraitBold) != 0; }

static void expectCard(ResultRow *row) {
    UIView *card = cardOf(row);
    HARNESS_CHECK(card);
    // 8pt round the cover at the leading edge and as far in at the trailing one, the card radius, continuous.
    HARNESS_CHECK(CGRectEqualToRect(card.frame, CGRectMake(8, 0, 284, 64)));
    HARNESS_CHECK(card.layer.cornerRadius == 16);
    HARNESS_CHECK([card.layer.cornerCurve isEqual:kCACornerCurveContinuous]);
    HARNESS_CHECK(!card.userInteractionEnabled && card.accessibilityElementsHidden);
    // Solid, not glass, so the same under Reduce Transparency.
    HARNESS_CHECK(CGColorGetAlpha(card.backgroundColor.CGColor) == 1);
    HARNESS_CHECK(![card isKindOfClass:UIVisualEffectView.class] && !card.subviews.count);
    HARNESS_CHECK(isBold(row.title));
    HARNESS_CHECK([row.subtitle.textColor isEqual:SGRSecondary()]);
    HARNESS_CHECK(textContrastOn(SGRSecondary(), card.backgroundColor) >= (mockIncreaseContrast ? 7 : 4.5));
}

static void expectPlain(ResultRow *row) {
    HARNESS_CHECK(!cardOf(row));
    HARNESS_CHECK(!isBold(row.title));
    HARNESS_CHECK([row.title.font isEqual:spotifyFont]);
    HARNESS_CHECK([row.subtitle.textColor isEqual:spotifyGray]);
}

static void layOut(UICollectionView *list, NSArray<ResultRow *> *rows) {
    [list layoutSubviews];
    for (ResultRow *row in rows) [row.cell layoutSubviews];
}

static UICollectionViewCell *suggestionCell(UICollectionView *list, NSString *text, UILabel **label) {
    UICollectionViewCell *cell = [[_TtC12Element_List18CollectionViewCell alloc] initWithFrame:CGRectMake(0, 0, 300, 52)];
    [list addSubview:cell];
    UIView *row = [[UIView alloc] initWithFrame:cell.bounds];
    row.accessibilityIdentifier = @"Components.UI.AutocompleteRowSearch";
    UIImageView *glyph = [[UIImageView alloc] initWithFrame:CGRectMake(16, 16, 20, 20)];
    UILabel *query = [[UILabel alloc] initWithFrame:CGRectMake(52, 16, 200, 20)];
    query.text = text;
    query.textColor = UIColor.whiteColor;
    for (UIView *v in @[glyph, query]) [row addSubview:v];
    [cell.contentView addSubview:row];
    *label = query;
    return cell;
}

static UIColor *inkAt(UILabel *label, NSUInteger index) {
    return [label.attributedText attribute:NSForegroundColorAttributeName atIndex:index effectiveRange:NULL];
}

static CALayer *hairlineOf(UICollectionViewCell *cell) {
    for (CALayer *layer in cell.layer.sublayers) if (!layer.delegate) return layer;
    return nil;
}

static void expectCoverTeardown(UICollectionView *list) {
    __weak UICollectionViewCell *cell;
    __weak Cover *cover;
    __weak CALayer *layer;
    @autoreleasepool {
        ResultRow *row = resultRow(list, 0);
        [row.cell layoutSubviews];
        row.cover.layer.cornerRadius = 0;
        HARNESS_CHECK(row.cover.layer.cornerRadius == 6);
        cell = row.cell;
        cover = row.cover;
        layer = row.cover.layer;
        [row.cell removeFromSuperview];
        row = nil;
    }
    HARNESS_CHECK(!cell && !cover);
    // Commit the layer removals made by UIView teardown when the pool drained.
    [CATransaction flush];
    HARNESS_CHECK(!layer);
}

static void expectLateCovers(UICollectionView *list, UIImage *art) {
    ResultRow *late = resultRow(list, 0);
    [late.cover removeFromSuperview];
    [late.cell layoutSubviews];
    UIView *holder = [[UIView alloc] initWithFrame:late.cover.frame];
    holder.clipsToBounds = YES;
    [late.cell.contentView addSubview:holder];
    late.cover.frame = holder.bounds;
    [holder addSubview:late.cover];
    [late.cover reportAttachment];
    HARNESS_CHECK(late.cover.layer.cornerRadius == 6 && holder.layer.cornerRadius == 6);
    HARNESS_CHECK([late.cover.layer.cornerCurve isEqual:kCACornerCurveContinuous] && late.cover.clipsToBounds);

    ResultRow *sizing = resultRow(list, 0);
    UIView *wrapper = [UIView new];
    [sizing.cell.contentView addSubview:wrapper];
    sizing.cover.frame = CGRectZero;
    [wrapper addSubview:sizing.cover];
    [sizing.cell layoutSubviews];
    sizing.cover.frame = CGRectMake(0, 0, 48, 48);
    [sizing.cover layoutSubviews];
    HARNESS_CHECK(sizing.cover.layer.cornerRadius == 6);
    wrapper.frame = holder.frame;
    [wrapper layoutSubviews];
    HARNESS_CHECK(wrapper.layer.cornerRadius == 6 && [wrapper.layer.cornerCurve isEqual:kCACornerCurveContinuous]);

    sizing.cover.image = art;
    sizing.cover.layer.cornerRadius = 0;
    wrapper.layer.cornerRadius = 0;
    HARNESS_CHECK(sizing.cover.layer.cornerRadius == 6 && wrapper.layer.cornerRadius == 6);

    Cover *avatar = [[Cover alloc] initWithFrame:holder.frame];
    avatar.layer.cornerRadius = 24;
    [late.cell.contentView addSubview:avatar];
    [avatar reportAttachment];
    avatar.image = art;
    HARNESS_CHECK(avatar.layer.cornerRadius == 24);

    UICollectionView *other = [[UICollectionView alloc] initWithFrame:list.bounds collectionViewLayout:[UICollectionViewFlowLayout new]];
    ResultRow *outside = resultRow(other, 0);
    [outside.cell layoutSubviews];
    [outside.cover reportAttachment];
    outside.cover.image = art;
    HARNESS_CHECK(outside.cover.layer.cornerRadius == 0 && !outside.cover.clipsToBounds);
}

int main(void) { @autoreleasepool {
    pending = [NSMutableArray new];
    spotifyFont = [UIFont systemFontOfSize:15];
    spotifyGray = [UIColor colorWithWhite:0.7 alpha:1];
    SearchPage page = searchPage();
    _TtC18Search_FeatureImpl29TouchCancellingCollectionView *list = page.list;
    page.page.accessibilityIdentifier = @"AutocompleteSERPViewController";
    UIImage *art = picture();

    // Typing: a suggestion over the top result. The suggestion stays a suggestion; the result below it is the top.
    UILabel *typed = nil;
    UICollectionViewCell *suggestion = suggestionCell(list, @"Taylor Swift", &typed);
    page.field.text = @"tay";
    ResultRow *album = resultRow(list, 0);
    list.suggestion = suggestion;
    list.first = album.cell;
    layOut(list, @[album]);
    [suggestion layoutSubviews];
    expectCard(album);
    UIColor *neutralCard = cardOf(album).backgroundColor;
    HARNESS_CHECK(suggestion.subviews.firstObject == suggestion.contentView);
    // The square cover takes the thumbnail radius, continuous, and clips to it.
    HARNESS_CHECK(album.cover.layer.cornerRadius == 6 && album.cover.layer.masksToBounds);
    HARNESS_CHECK([album.cover.layer.cornerCurve isEqual:kCACornerCurveContinuous]);
    expectLateCovers(list, art);
    expectCoverTeardown(list);

    // The suggestion: what matches the typing in SGRPrimary, the rest in SGRSecondary, the text and its font Spotify's.
    HARNESS_CHECK([typed.text isEqual:@"Taylor Swift"]);
    HARNESS_CHECK([inkAt(typed, 0) isEqual:SGRPrimary()] && [inkAt(typed, 2) isEqual:SGRPrimary()]);
    HARNESS_CHECK([inkAt(typed, 3) isEqual:SGRSecondary()] && [inkAt(typed, 11) isEqual:SGRSecondary()]);
    // A hairline from the text's leading edge to the trailing edge, at the foot of the row.
    CALayer *line = hairlineOf(suggestion);
    HARNESS_CHECK(line && !line.hidden);
    HARNESS_CHECK(CGRectGetMinX(line.frame) == 52 && CGRectGetMaxX(line.frame) == 300);
    HARNESS_CHECK(CGRectGetMaxY(line.frame) == 52 && line.frame.size.height <= 1);
    HARNESS_CHECK(CGColorEqualToColor(line.backgroundColor, SGRHairline().CGColor));
    page.field.text = @"zzz";
    [suggestion layoutSubviews];
    HARNESS_CHECK([inkAt(typed, 0) isEqual:SGRPrimary()] && [inkAt(typed, 11) isEqual:SGRPrimary()]);

    // The cover's color arrives: the card follows it and keeps SGRSecondary at AA.
    expected = art;
    album.cover.image = art;
    take()(fieldFrom(UIColor.yellowColor));
    expectCard(album);
    UIColor *yellowCard = cardOf(album).backgroundColor;
    // Never darker than it must be: one shade lighter loses the contrast.
    CGFloat r = 0, g = 0, b = 0, a = 0;
    [yellowCard getRed:&r green:&g blue:&b alpha:&a];
    UIColor *lighter = [UIColor colorWithRed:MIN(1, r * 1.02) green:MIN(1, g * 1.02) blue:MIN(1, b * 1.02) alpha:1];
    HARNESS_CHECK(textContrastOn(SGRSecondary(), lighter) < 4.5);

    // Increase Contrast holds the card to AAA.
    mockIncreaseContrast = YES;
    layOut(list, @[album]);
    expectCard(album);
    mockIncreaseContrast = NO;
    layOut(list, @[album]);
    expectCard(album);

    // Spotify configures the title again: the bold face follows its new font.
    UIFont *bigger = [UIFont systemFontOfSize:17];
    album.title.font = bigger;
    [album.cell layoutSubviews];
    HARNESS_CHECK(isBold(album.title) && album.title.font.pointSize == 17);
    album.title.font = spotifyFont;
    [album.cell layoutSubviews];

    // Typing on: an artist takes the top without a reload. The album row loses the card and all it did; the
    // artist's circle stays a circle, on the image or on a holder of its size.
    ResultRow *artist = resultRow(list, 24);
    list.first = artist.cell;
    layOut(list, @[album, artist]);
    expectPlain(album);
    expectCard(artist);
    HARNESS_CHECK(artist.cover.layer.cornerRadius == 24);
    UIView *holder = [[UIView alloc] initWithFrame:CGRectMake(16, 8, 48, 48)];
    holder.layer.cornerRadius = 24;
    [artist.cover removeFromSuperview];
    artist.cover.frame = holder.bounds;
    artist.cover.layer.cornerRadius = 0;
    [holder addSubview:artist.cover];
    [artist.cell.contentView addSubview:holder];
    [artist.cell layoutSubviews];
    HARNESS_CHECK(artist.cover.layer.cornerRadius == 0 && holder.layer.cornerRadius == 24);
    expectCard(artist);

    // The top row recycled for another item: nothing of the card is left on it.
    [artist.cell prepareForReuse];
    expectPlain(artist);
    list.first = nil;
    [list layoutSubviews];
    expectPlain(artist);

    // Reconfigured in place: the card goes before Spotify draws the new item, and comes back on the next pass.
    list.first = album.cell;
    expected = art;
    layOut(list, @[album]);
    take()(fieldFrom(UIColor.blueColor));
    expectCard(album);
    [list reconfigureItemsAtIndexPaths:@[[NSIndexPath indexPathForItem:1 inSection:0]]];
    expectPlain(album);
    expected = art;
    layOut(list, @[album]);
    take()(fieldFrom(UIColor.blueColor));
    expectCard(album);

    // The suggestion's cell reused for a result: no hairline, no ink of the suggestion's, and an un-elevated row.
    [typed.superview removeFromSuperview];
    ResultRow *plain = [ResultRow new];
    plain.cell = (_TtC12Element_List18CollectionViewCell *)suggestion;
    UILabel *plainTitle = [[UILabel alloc] initWithFrame:CGRectMake(76, 12, 200, 20)];
    plainTitle.text = @"Another";
    [suggestion.contentView addSubview:plainTitle];
    [suggestion layoutSubviews];
    HARNESS_CHECK(hairlineOf(suggestion).hidden);
    HARNESS_CHECK(!cardOf(plain));

    // A banner ahead of the results is not the top result: the row under it is.
    page.page.accessibilityIdentifier = nil;
    list.accessibilityIdentifier = @"search.results";
    list.suggestion = nil;
    UICollectionViewCell *banner = [[_TtC12Element_List18CollectionViewCell alloc] initWithFrame:CGRectMake(0, 0, 300, 180)];
    UIImageView *poster = [[UIImageView alloc] initWithFrame:CGRectMake(16, 16, 268, 148)];
    [banner.contentView addSubview:poster];
    [list addSubview:banner];
    list.banner = banner;
    [list reloadData];
    expected = art;
    layOut(list, @[album]);
    take()(fieldFrom(UIColor.redColor));
    [banner layoutSubviews];
    expectCard(album);
    HARNESS_CHECK(banner.subviews.firstObject == banner.contentView && poster.layer.cornerRadius == 0);

    // Typing replaces the shown result with one whose cover is already loaded, and that cover is taken away before
    // its color is read: the new top's card goes back to the neutral surface, neither keeping the last result's
    // color nor taking the dropped read's.
    page.page.accessibilityIdentifier = @"AutocompleteSERPViewController";
    list.accessibilityIdentifier = nil;
    list.banner = nil;
    UILabel *unused = nil;
    list.suggestion = suggestionCell(list, @"Bladee", &unused);
    [list reloadData];
    expected = art;
    layOut(list, @[album]);
    take()(fieldFrom(UIColor.yellowColor));
    expectCard(album);
    HARNESS_CHECK(![cardOf(album).backgroundColor isEqual:neutralCard]);
    ResultRow *replacing = resultRow(list, 0);
    UIImage *otherArt = picture();
    replacing.cover.image = otherArt;
    list.first = replacing.cell;
    expected = otherArt;
    layOut(list, @[album, replacing]);
    void (^held)(UIColor *) = take();
    expectPlain(album);
    expectCard(replacing);
    replacing.cover.image = nil;
    HARNESS_CHECK([cardOf(replacing).backgroundColor isEqual:neutralCard]);
    held(fieldFrom(UIColor.blueColor));
    layOut(list, @[replacing]);
    HARNESS_CHECK([cardOf(replacing).backgroundColor isEqual:neutralCard]);
    HARNESS_CHECK(!list.backgroundView);

    // Leaving the page takes the active top row's card with the wash, and gives its title and lines back.
    expectCard(replacing);
    [list reportWindow:NO];
    expectPlain(replacing);
    expectPlain(album);
    NSLog(@"PASS Search rows");
    return 0;
} }
