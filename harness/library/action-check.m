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
UIColor *SGRAccentColor(void) { return nil; }
NSInteger SGInt(NSString *key, NSInteger fallback) { return fallback; }
UIView *SGRFindByIdentifier(UIView *root, NSString *identifier, const void *key) { return SGFindIdentifier(root, identifier, key); }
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

int main(void) {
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
        checkLikedArtwork(cell);
    }
    return 0;
}
