#import "LibraryRows.gen.m"
#import "../harness-fail.h"

static __weak UIView *extraArt, *extraCell;
@interface FixtureCovers : NSObject
@end
@implementation FixtureCovers
+ (instancetype)shared { static FixtureCovers *covers; return covers ?: (covers = [self new]); }
- (void)libraryRow:(UIView *)cell artwork:(UIView *)art { extraCell = cell; extraArt = art; }
- (void)forget:(UIView *)owner { extraCell = nil; extraArt = nil; }
@end
@interface _TtC21YourLibrary_CommonKit47YourLibrarySwipeableCollectionViewCellContainer : UICollectionViewCell
@end
@implementation _TtC21YourLibrary_CommonKit47YourLibrarySwipeableCollectionViewCellContainer
@end
BOOL SGRedesignedUI(void) { return YES; }
BOOL SGRedesignAvailable(void) { return YES; }
BOOL SGFlag(NSString *key, BOOL fallback) { return fallback; }
BOOL SGEnabled(NSString *key) { return YES; }
UIColor *SGRAccentColor(void) { return UIColor.orangeColor; }
static UIContentSizeCategory category;
UIFont *SGCategoryCappedFont(UIFontTextStyle style, UIFontWeight weight, UIContentSizeCategory largest) {
    // Catalyst fixes Dynamic Type at Large. Supply the iOS footnote at the requested cap.
    if ([style isEqual:UIFontTextStyleFootnote] && UIContentSizeCategoryIsAccessibilityCategory(category) &&
        [largest isEqual:UIContentSizeCategoryExtraExtraExtraLarge]) return [UIFont systemFontOfSize:19 weight:weight];
    return [UIFont preferredFontForTextStyle:style];
}
NSInteger SGInt(NSString *key, NSInteger fallback) { return fallback; }
UIFont *SGMonospacedDigitsFont(UIFont *font) { return font; }
BOOL SGRRollingDigitsWatched(UILabel *label) { return NO; }
void SGRRollingDigitsMovedToWindow(UILabel *label) {}
void SGRRollingDigitsTextChanged(UILabel *label, NSAttributedString *before) {}
static BOOL solid;
BOOL UIAccessibilityIsReduceTransparencyEnabled(void) { return solid; }

@interface LibraryFixture : UICollectionView
@property (nonatomic) NSInteger itemIndex;
@end
@implementation LibraryFixture
- (NSIndexPath *)indexPathForCell:(UICollectionViewCell *)cell { return [NSIndexPath indexPathForItem:self.itemIndex inSection:0]; }
@end

@interface LibraryTile : UIView
- (void)showStock:(BOOL)stock grid:(BOOL)grid;
- (void)loadRaster:(UIImage *)image grid:(BOOL)grid;
@end
@interface LibraryBinder : NSObject <UICollectionViewDataSource> @end

@implementation SPTLikedSongsPlaylistValidator
+ (BOOL)isNewLikedSongsPlaylistWithUrl:(NSURL *)url {
    return [url.absoluteString isEqual:@"spotify:playlist:0000000000000000000002"];
}
@end

static void checkLikedArtwork(UICollectionViewCell *cell) {
    LibraryFixture *list = [[LibraryFixture alloc] initWithFrame:cell.bounds collectionViewLayout:[UICollectionViewFlowLayout new]];
    LibraryBinder *binder = [LibraryBinder new];
    [list registerClass:UICollectionViewCell.class forCellWithReuseIdentifier:@"binder"];
    list.dataSource = binder;
    [list addSubview:cell];
    cell.accessibilityLabel = @"Liked Songs";
    UIView *pin = [[UIView alloc] initWithFrame:CGRectMake(128, 0, 12, 12)];
    pin.accessibilityIdentifier = @"Components.UI.PinIcon";
    [cell.contentView addSubview:pin];
    for (NSString *identifier in @[@"Artwork.Row.Library", @"Components.UI.CardLibrary.Artwork"]) {
        BOOL grid = [identifier isEqual:@"Components.UI.CardLibrary.Artwork"];
        CGFloat side = grid ? 109 : 64;
        LibraryTile *tile = [[LibraryTile alloc] initWithFrame:CGRectZero];
        tile.accessibilityIdentifier = identifier;
        [cell.contentView addSubview:tile];
        [tile showStock:YES grid:grid];
        UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
        format.scale = 1;
        format.opaque = YES;
        UIImage *raster = [[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:format]
            imageWithActions:^(UIGraphicsImageRendererContext *context) {
                [UIColor.redColor setFill];
                [context fillRect:CGRectMake(0, 0, side, side)];
            }];
        [tile loadRaster:raster grid:grid];
        UIImageView *original = (id)tile.subviews.firstObject;
        NSArray *native = tile.subviews;
        list.itemIndex = 9;
        [cell layoutSubviews];
        tile.frame = CGRectMake(0, 0, side, side);
        original.frame = tile.bounds;
        UIImageView *badge = (id)tile.subviews.lastObject;
        HARNESS_CHECK(badge.image && badge.image != raster && CGRectEqualToRect(badge.frame, tile.bounds));
        [cell layoutSubviews];
        HARNESS_CHECK(tile.subviews.count == native.count + 1 && tile.subviews.lastObject == badge);
        HARNESS_CHECK(!pin.hidden && pin.superview == cell.contentView && !pin.layer.sublayers.count);
        [tile showStock:NO grid:grid];
        [cell layoutSubviews];
        HARNESS_CHECK([tile.subviews isEqual:native] && original.image == raster);
        [tile showStock:YES grid:grid];
        for (NSInteger item = 1; item <= 8; item++) {
            list.itemIndex = item;
            [cell layoutSubviews];
            HARNESS_CHECK([tile.subviews isEqual:native]);
        }
        list.itemIndex = 9;
        [cell layoutSubviews];
        HARNESS_CHECK(tile.subviews.lastObject == badge && original.image == raster);
        [cell prepareForReuse];
        HARNESS_CHECK([tile.subviews isEqual:native]);
        [tile removeFromSuperview];
    }
    puts("PASS Liked Songs closed window, opaque list/grid, late sizing, pin, custom/unknown art, same title, artist exclusion and reuse");
}

@interface LibraryPlayingIndicatorView : UIView @end
@implementation LibraryPlayingIndicatorView @end

static void checkBackingPixel(UIView *item) {
    uint8_t pixel[4] = {};
    CGColorSpaceRef rgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef context = CGBitmapContextCreate(pixel, 1, 1, 8, 4, rgb, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(rgb);
    HARNESS_CHECK(context);
    CGContextScaleCTM(context, 2, 2);
    CGContextTranslateCTM(context, -CGRectGetMidX(item.bounds), -CGRectGetMaxY(item.bounds) + 12);
    [item.layer renderInContext:context];
    CGContextRelease(context);
    HARNESS_CHECK(pixel[0] > 25 && pixel[0] == pixel[1] && pixel[1] == pixel[2] && pixel[3] == 255);
}

static void checkFilterReuse(UICollectionViewCell *cell, UIWindowScene *scene) {
    CGRect bounds = CGRectMake(0, 0, 402, 80);
    UIWindow *window = [[UIWindow alloc] initWithWindowScene:scene];
    window.traitOverrides.displayScale = 2;
    LibraryFixture *list = [[LibraryFixture alloc] initWithFrame:bounds collectionViewLayout:[UICollectionViewFlowLayout new]];
    __attribute__((objc_precise_lifetime)) LibraryBinder *binder = [LibraryBinder new];
    [list registerClass:UICollectionViewCell.class forCellWithReuseIdentifier:@"binder"];
    list.dataSource = binder;
    list.itemIndex = 9;
    [window addSubview:list];
    cell.frame = bounds;
    UIView *item = [[UIView alloc] initWithFrame:bounds];
    item.backgroundColor = UIColor.blackColor;
    item.accessibilityIdentifier = @"Playlist.Row.Library";
    [cell.contentView addSubview:item];
    LibraryTile *tile = [[LibraryTile alloc] initWithFrame:CGRectMake(16, 8, 64, 64)];
    tile.accessibilityIdentifier = @"Artwork.Row.Library";
    [tile showStock:YES grid:NO];
    [tile loadRaster:[UIImage systemImageNamed:@"music.note"] grid:NO];
    [item addSubview:tile];
    NSArray *native = tile.subviews;
    UIView *pin = [[UIView alloc] initWithFrame:CGRectMake(92, 44, 12, 12)];
    pin.accessibilityIdentifier = @"Components.UI.PinIcon";
    [item addSubview:pin];
    [list addSubview:cell];
    void (^expectLiked)(void) = ^{
        [window layoutIfNeeded];
        HARNESS_CHECK(cell.window == window && CGRectEqualToRect(cell.bounds, bounds));
        UIImageView *badge = (id)tile.subviews.lastObject;
        HARNESS_CHECK(tile.subviews.count == native.count + 1 && badge.image == SGRLikedArtwork() &&
                      CGRectEqualToRect(badge.frame, tile.bounds) && !badge.hidden);
        checkBackingPixel(item);
    };
    expectLiked();
    [cell prepareForReuse];
    HARNESS_CHECK([tile.subviews isEqual:native] && item.layer.sublayers.firstObject == tile.layer);
    expectLiked();

    [tile showStock:NO grid:NO];
    [item setNeedsLayout];
    [window layoutIfNeeded];
    HARNESS_CHECK([tile.subviews isEqual:native]);
    [tile showStock:YES grid:NO];
    pin.hidden = YES;
    HARNESS_CHECK(tile.subviews.count == native.count + 1 && item.layer.sublayers.firstObject == tile.layer);
    pin.hidden = NO;
    expectLiked();

    [cell removeFromSuperview];
    [cell prepareForReuse];
    [cell layoutIfNeeded];
    HARNESS_CHECK(!cell.window && [tile.subviews isEqual:native]);
    [list addSubview:cell];
    expectLiked();
    [cell prepareForReuse];
    [cell removeFromSuperview];
    [item removeFromSuperview];
    puts("PASS pinned Liked Songs 402x80 filter reuse, late item rebind, pin updates and window reattachment");
}

static void checkDetails(UICollectionViewCell *cell) {
    cell.traitOverrides.displayScale = 2;
    for (BOOL grid = NO; ; grid = YES) {
        cell.frame = grid ? CGRectMake(0, 0, 112, 161) : CGRectMake(0, 0, 402, 80);
        UIView *item = [[UIView alloc] initWithFrame:cell.bounds];
        item.accessibilityIdentifier = grid ? @"Components.UI.CardLibrary" : @"Artist.Row.Library";
        item.accessibilityLabel = @"Artist";
        item.backgroundColor = UIColor.blackColor;
        category = UIContentSizeCategoryLarge;
        [cell.contentView addSubview:item];
        UIView *art = [[UIView alloc] initWithFrame:grid ? CGRectMake(0,0,112,112) : CGRectMake(322,8,64,64)];
        art.accessibilityIdentifier = grid ? @"Components.UI.CardLibrary.Artwork" : @"Artwork.Row.Library";
        art.layer.cornerRadius = art.bounds.size.width / 2;
        [item addSubview:art];
        UILabel *title = [UILabel new], *metadata = [UILabel new];
        title.accessibilityIdentifier = metadata.accessibilityIdentifier = @"Encore.Label-internal";
        title.text = @"Artist";
        metadata.text = @"Album";
        metadata.textColor = UIColor.grayColor;
        metadata.font = [UIFont boldSystemFontOfSize:11];
        [item addSubview:title];
        [item addSubview:metadata];
        UIImageView *pin = [UIImageView new];
        UIImage *original = [[UIImage systemImageNamed:@"pin.fill"] imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
        pin.image = original;
        pin.accessibilityIdentifier = @"Components.UI.PinIcon";
        UIView *download = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 12, 12)];
        download.accessibilityIdentifier = @"Components.UI.DownloadIcon";
        [item addSubview:download];
        UIImageView *glyph = [[UIImageView alloc] initWithImage:original];
        [download addSubview:glyph];
        UIView *playing = [LibraryPlayingIndicatorView new];
        NSArray<UIView *> *icons = @[pin, glyph, playing];
        for (UIView *icon in icons) {
            icon.bounds = CGRectMake(0, 0, 14, 14);
            icon.center = CGPointMake(20 + 16 * [icons indexOfObject:icon], 40);
            icon.tintColor = UIColor.redColor;
            if (icon != glyph) [item addSubview:icon];
        }
        pin.hidden = YES;
        [cell layoutSubviews];
        CALayer *line = cell.layer.sublayers.lastObject;
        HARNESS_CHECK(item.layer.sublayers.firstObject == art.layer && (grid || !line.hidden));
        pin.hidden = NO;
        CALayer *panel = item.layer.sublayers.firstObject;
        HARNESS_CHECK(panel != art.layer && panel.superlayer == item.layer && line.hidden);
        HARNESS_CHECK(panel.borderWidth == 0 && CGColorEqualToColor(panel.backgroundColor, SGRElevated(UIColor.blackColor).CGColor));
        HARNESS_CHECK([item.backgroundColor isEqual:UIColor.blackColor] && CGColorGetAlpha(item.layer.backgroundColor) == 1);
        item.backgroundColor = UIColor.blackColor;
        checkBackingPixel(item);
        item.transform = CGAffineTransformMakeTranslation(-32, 0);
        HARNESS_CHECK(CGRectGetMinX([panel convertRect:panel.bounds toLayer:cell.layer]) == (grid ? -32 : -24));
        item.transform = CGAffineTransformIdentity;
        CALayer *late = [CALayer layer];
        [item.layer insertSublayer:late atIndex:0];
        item.bounds = CGRectMake(0, 0, 96, 72);
        [item layoutSubviews];
        HARNESS_CHECK(item.layer.sublayers.firstObject == panel);
        HARNESS_CHECK(CGRectEqualToRect(panel.frame, grid ? item.bounds : CGRectMake(8, 4, 80, 64)));
        item.frame = cell.bounds;
        [item layoutSubviews];
        if (grid) HARNESS_CHECK(CGRectEqualToRect(panel.frame, cell.bounds));
        else {
            UICollectionViewCell *next = [[[cell class] alloc] initWithFrame:CGRectMake(0, 80, 402, 80)];
            next.traitOverrides.displayScale = 2;
            UIView *row = [UIView new];
            row.accessibilityIdentifier = @"Playlist.Row.Library";
            [next.contentView addSubview:row];
            UIView *cover = [[UIView alloc] initWithFrame:art.frame];
            cover.accessibilityIdentifier = art.accessibilityIdentifier;
            [row addSubview:cover];
            UIView *marker = [[UIView alloc] initWithFrame:CGRectMake(300, 40, 12, 12)];
            marker.accessibilityIdentifier = pin.accessibilityIdentifier;
            [next layoutSubviews];
            [row addSubview:marker];
            row.frame = next.bounds;
            [row layoutSubviews];
            CGRect below = row.layer.sublayers.firstObject.frame;
            HARNESS_CHECK(CGRectContainsRect(cell.bounds, panel.frame) && CGRectContainsRect(panel.frame, art.frame));
            HARNESS_CHECK(CGRectContainsRect(next.bounds, below) && CGRectContainsRect(below, cover.frame));
            HARNESS_CHECK(CGRectGetMinX(panel.frame) == 8 && CGRectGetMaxX(panel.frame) == 394);
            HARNESS_CHECK(CGRectGetMinX(below) == CGRectGetMinX(panel.frame) && CGRectGetMaxX(below) == CGRectGetMaxX(panel.frame));
            HARNESS_CHECK(CGRectGetMinY(next.frame) + CGRectGetMinY(below) - CGRectGetMaxY(panel.frame) == 8);
            CALayer *backing = row.layer.sublayers.firstObject;
            [row removeFromSuperview];
            UIView *replacement = [[UIView alloc] initWithFrame:next.bounds];
            replacement.accessibilityIdentifier = @"Album.Row.Library";
            [next.contentView addSubview:replacement];
            [replacement addSubview:cover];
            UIView *newPin = [[UIView alloc] initWithFrame:marker.frame];
            newPin.accessibilityIdentifier = marker.accessibilityIdentifier;
            [replacement addSubview:newPin];
            [next layoutSubviews];
            marker.hidden = YES;
            [row layoutSubviews];
            HARNESS_CHECK(replacement.layer.sublayers.firstObject == backing && [marker.tintColor isEqual:row.tintColor]);
            newPin.hidden = YES;
            HARNESS_CHECK(!backing.superlayer && !next.layer.sublayers.lastObject.hidden);
        }
        HARNESS_CHECK([item.accessibilityLabel isEqual:@"Artist"] && art.layer.cornerRadius == art.bounds.size.width / 2);
        HARNESS_CHECK(metadata.font.pointSize == 13 && [metadata.textColor isEqual:SGRSecondary()]);
        HARNESS_CHECK(pin.image.renderingMode == UIImageRenderingModeAlwaysTemplate && glyph.image.renderingMode == UIImageRenderingModeAlwaysTemplate);
        for (UIView *icon in icons)
            HARNESS_CHECK(icon.frame.size.width == 12 && CGRectGetMidY(icon.frame) == 40 && [icon.tintColor isEqual:UIColor.orangeColor]);
        category = UIContentSizeCategoryAccessibilityExtraExtraExtraLarge;
        playing.transform = CGAffineTransformMakeTranslation(1, 0);
        [cell layoutSubviews];
        HARNESS_CHECK(metadata.font.pointSize > 13 && playing.transform.tx == 1);
        playing.transform = CGAffineTransformIdentity;
        pin.hidden = YES;
        HARNESS_CHECK(line.hidden == grid);
        HARNESS_CHECK(!panel.superlayer && [pin.tintColor isEqual:UIColor.redColor] && [item.backgroundColor isEqual:UIColor.blackColor]);
        pin.hidden = NO;
        HARNESS_CHECK(panel.superlayer == item.layer && line.hidden);
        if (!grid) {
            for (NSString *row in @[@"Folder.Row.Library", @"Category.Row.Library", @"AddArtist.Row.Library"]) {
                item.accessibilityIdentifier = row;
                [cell layoutSubviews];
                HARNESS_CHECK(!panel.superlayer && metadata.font.pointSize == 11 && pin.image == original);
            }
            item.accessibilityIdentifier = @"Artist.Row.Library";
        }
        [cell layoutSubviews];
        HARNESS_CHECK(panel.superlayer);
        [cell prepareForReuse];
        pin.hidden = YES;
        pin.hidden = NO;
        [item layoutSubviews];
        HARNESS_CHECK(!panel.superlayer && metadata.font.pointSize == 11 && [metadata.textColor isEqual:UIColor.grayColor]);
        HARNESS_CHECK(pin.image == original && glyph.image == original && [item.backgroundColor isEqual:UIColor.blackColor]);
        for (UIView *icon in icons) HARNESS_CHECK(icon.frame.size.width == 14 && [icon.tintColor isEqual:UIColor.redColor]);
        [item removeFromSuperview];
        if (grid) break;
    }
    puts("PASS Library rendered pin fill, visibility, late layout, swipe, 8pt gap, replacement, list/grid metadata, indicators, circle, RTL and reuse");
}

@interface LibraryActionDelegate : UIResponder <UIWindowSceneDelegate>
@end
@implementation LibraryActionDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options {
    @autoreleasepool {
        Class covers = objc_allocateClassPair(FixtureCovers.class, "SGRAnimatedCovers", 0);
        HARNESS_CHECK(covers);
        objc_registerClassPair(covers);
        UICollectionViewCell *cell = [[_TtC21YourLibrary_CommonKit47YourLibrarySwipeableCollectionViewCellContainer alloc]
            initWithFrame:CGRectMake(0,0,402,80)];
        cell.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
        UIView *row = [[UIView alloc] initWithFrame:cell.bounds];
        UIView *thumb = [[UIView alloc] initWithFrame:CGRectMake(322,8,64,64)];
        UIView *fill = [[UIView alloc] initWithFrame:thumb.bounds];
        fill.backgroundColor = UIColor.redColor;
        [cell.contentView addSubview:row];
        [row addSubview:thumb];
        [thumb addSubview:fill];
        for (NSString *identifier in @[@"AddArtist.Row.Library", @"AddPodcast.Row.Library", @"AddEvent.Row.Library", @"ImportMusic.Row.Library"]) {
            thumb.accessibilityIdentifier = @"Artwork.Row.Library";
            row.accessibilityIdentifier = identifier;
            solid = NO;
            [cell layoutSubviews];
            UIView *pane = thumb.subviews.firstObject;
            HARNESS_CHECK([pane isKindOfClass:UIVisualEffectView.class] && !pane.userInteractionEnabled &&
                          CGColorGetAlpha(fill.backgroundColor.CGColor) == 0);
            HARNESS_CHECK(extraArt == thumb && extraCell == cell);
            CALayer *line = cell.layer.sublayers.lastObject;
            HARNESS_CHECK(!line.hidden && CGRectGetMinX(line.frame) == 0 && CGRectGetMaxX(line.frame) == 310);
            solid = YES;
            [cell layoutSubviews];
            HARNESS_CHECK(!pane.superview);
            pane = thumb.subviews.firstObject;
            HARNESS_CHECK([pane.backgroundColor isEqual:SGRSolidGlassFill()] && pane != fill);
            [cell prepareForReuse];
            HARNESS_CHECK(!pane.superview && [fill.backgroundColor isEqual:UIColor.redColor] && !extraCell);
            row.accessibilityIdentifier = @"Album.Row.Library";
            [cell layoutSubviews];
            HARNESS_CHECK(thumb.subviews.count == 1 && extraArt == thumb);
            row.accessibilityIdentifier = identifier;
            [cell layoutSubviews];
            pane = thumb.subviews.firstObject;
            thumb.accessibilityIdentifier = @"Components.UI.CardLibrary.Artwork";
            [cell layoutSubviews];
            HARNESS_CHECK(!pane.superview && [fill.backgroundColor isEqual:UIColor.redColor] && line.hidden && !extraArt);
        }
        thumb.accessibilityIdentifier = @"Artwork.Row.Library";
        row.accessibilityIdentifier = @"AddArtist.Row.Library";
        [cell layoutSubviews];
        fill.backgroundColor = nil;
        row.accessibilityIdentifier = @"Album.Row.Library";
        [cell layoutSubviews];
        HARNESS_CHECK(thumb.subviews.count == 1 && !fill.backgroundColor && !fill.layer.backgroundColor);
        thumb.accessibilityIdentifier = @"Artwork.Row.Library";
        thumb.bounds = CGRectMake(0,0,48,48);
        [cell layoutSubviews];
        HARNESS_CHECK(thumb.subviews.count == 1 && extraArt == thumb);
        puts("PASS four Add thumbnails, Kit transparency, reuse and reconfiguration, RTL hairline and ExtraCovers");
        [row removeFromSuperview];
        checkDetails(cell);
        checkFilterReuse(cell, (UIWindowScene *)scene);
        checkLikedArtwork(cell);
    }
    exit(0);
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, nil); }
}
