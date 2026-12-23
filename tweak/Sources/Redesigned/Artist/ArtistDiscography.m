#import "Core/SGCore.h"
#import "Settings/SGPageStyle.h"
#import "Shared/Navigation/Links.h"
#import "Shared/SpotifyMetadata/SGSpotifyDiscography.h"
#import "Redesigned/Kit/SGRKit.h"
#import "Artist.h"
#import "ArtistArtwork.h"
#import "ArtistDiscography.h"
#import "ArtistHiddenReleases.h"
#import "ArtistReleaseOverrides.h"

typedef NS_ENUM(NSUInteger, ReleaseKind) { Albums = 5, Singles, Compilations, Mixtapes };
static const NSUInteger shelfLimit = 12;
static const NSUInteger searchTrackLimit = 240, trackBatchSize = 30, searchRequestLimit = 24;

@interface SGRDiscCredit : NSObject
@property (nonatomic, copy) NSString *uri, *title, *artists;
@property (nonatomic, copy) NSSet<NSString *> *artistIDs;
@end
@implementation SGRDiscCredit @end

@interface SGRDiscRecord : SGRDiscCredit
@property (nonatomic, copy) NSString *year, *searchText;
@property (nonatomic, copy) NSArray<NSString *> *tracks;
@property (nonatomic) BOOL appearance, hydrated;
@property (nonatomic, strong) NSURL *image;
@property (nonatomic) ReleaseKind kind;
@end
@implementation SGRDiscRecord @end

static NSDictionary *entities(NSData *data, NSUInteger kind, NSSet *wanted) {
    NSMutableDictionary *result = [NSMutableDictionary dictionary];
    NSString *type = kind == SGSpotifyArtistV4 ? @"type.googleapis.com/spotify.metadata.Artist" : @"type.googleapis.com/spotify.metadata.Album";
    for (SGPBField *field in SGTrackFields(SGPBParse(data), 2, 2)) {
        NSArray *array = SGPBParse(field.payload);
        SGPBField *status = SGPBFirst(SGTrackMessage(array, 1), 1);
        if ((status && status.varint != 200) || SGPBFirst(array, 2).varint != kind) continue;
        for (SGPBField *entry in SGTrackFields(array, 3, 2)) {
            NSArray *item = SGPBParse(entry.payload);
            NSString *uri = SGPBText(SGPBFirst(item, 2));
            if (!uri || ![wanted containsObject:uri] || SGPBFirst(SGTrackMessage(item, 1), 1).varint != 200) continue;
            NSArray *any = SGTrackMessage(item, 3);
            if (![SGPBText(SGPBFirst(any, 1)) isEqual:type]) continue;
            NSArray *fields = SGTrackMessage(any, 2);
            if ([SGSpotifyEntityURI(fields, kind == SGSpotifyArtistV4 ? @"artist" : @"album") isEqual:uri])
                result[uri] = fields;
        }
    }
    return result;
}

static void credits(SGRDiscCredit *item, NSArray *fields) {
    NSMutableOrderedSet *names = [NSMutableOrderedSet orderedSet];
    NSMutableSet *ids = [NSMutableSet set];
    for (SGPBField *entry in fields) {
        NSArray *artist = SGPBParse(entry.payload);
        NSString *name = SGPBText(SGPBFirst(artist, 2));
        NSString *uri = SGSpotifyEntityURI(artist, @"artist");
        if (name.length) [names addObject:name];
        if (uri) [ids addObject:uri];
    }
    item.artists = [names.array componentsJoinedByString:@", "];
    item.artistIDs = ids;
}

static SGRDiscRecord *record(NSArray *fields, ReleaseKind group) {
    NSString *uri = SGSpotifyEntityURI(fields, @"album");
    if (!uri) return nil;
    switch (SGPBFirst(fields, 4).varint) {
        case 0: break;
        case 1: group = Albums; break;
        case 2: case 4: group = Singles; break;
        case 3: group = Compilations; break;
        default: return nil;
    }
    SGRDiscRecord *release = [SGRDiscRecord new];
    release.uri = uri;
    release.kind = group;
    release.title = SGPBText(SGPBFirst(fields, 2));
    release.image = SGSpotifyAlbumCover(fields);
    release.year = SGSpotifyAlbumYear(fields);
    credits(release, SGTrackFields(fields, 3, 2));
    NSMutableOrderedSet *tracks = [NSMutableOrderedSet orderedSet];
    for (SGPBField *disc in SGTrackFields(fields, 11, 2)) {
        for (SGPBField *track in SGTrackFields(SGPBParse(disc.payload), 3, 2)) {
            NSString *trackURI = SGSpotifyEntityURI(SGPBParse(track.payload), @"track");
            if (trackURI) [tracks addObject:trackURI];
        }
    }
    release.tracks = tracks.array;
    return release;
}

static BOOL complete(SGRDiscRecord *item) {
    return item.kind && item.title.length && item.image;
}

static BOOL splitOversized(NSMutableArray *pending, NSArray *batch, NSError *error) {
    if (![error.domain isEqual:@"Retrine.SpotifyMetadata"] || error.code != 4 || batch.count < 2) return NO;
    NSUInteger half = batch.count / 2;
    [pending insertObject:[batch subarrayWithRange:NSMakeRange(half, batch.count - half)] atIndex:0];
    [pending insertObject:[batch subarrayWithRange:NSMakeRange(0, half)] atIndex:0];
    return YES;
}

static NSMutableArray *batches(NSArray *uris, NSUInteger size) {
    NSMutableArray *queue = [NSMutableArray array];
    for (NSUInteger i = 0; i < uris.count; i += size)
        [queue addObject:[uris subarrayWithRange:NSMakeRange(i, MIN(size, uris.count - i))]];
    return queue;
}

static NSString *discError(NSError *error) {
    return error ? [NSString stringWithFormat:@"%@:%ld", error.domain, (long)error.code] : @"none";
}

@interface SGRDiscLoad : NSObject
@property (nonatomic, strong) NSMutableDictionary<NSString *, SGRDiscRecord *> *records;
@property (nonatomic, strong) NSArray<NSString *> *order;
@property (nonatomic, strong) NSArray<SGRDiscRecord *> *appearances;
@property (nonatomic) BOOL limited;
@property (nonatomic, strong) NSMutableArray<NSArray<NSString *> *> *batches;
@property (nonatomic) NSUInteger batch;
@property (nonatomic, copy) dispatch_block_t finished;
@end
@implementation SGRDiscLoad @end

// A group contains alternate editions of one release. Pick the displayed edition
// even when its group falls beyond the shelf's preview.
static void artistRecords(NSArray *artist, NSArray *rows, SGRDiscLoad *load, NSUInteger *groups) {
    NSMutableOrderedSet *order = [NSMutableOrderedSet orderedSetWithArray:rows];
    NSMutableDictionary *records = [NSMutableDictionary dictionary];
    NSMutableArray *optional[] = {[NSMutableArray array], [NSMutableArray array], [NSMutableArray array]};
    NSUInteger reserved[3] = {};
    for (SGPBField *group in artist) {
        if (group.wire != 2 || group.number < Albums || group.number > Compilations) continue;
        groups[group.number - Albums]++;
        SGRDiscRecord *chosen = nil;
        for (SGPBField *edition in SGTrackFields(SGPBParse(group.payload), 1, 2)) {
            SGRDiscRecord *item = record(SGPBParse(edition.payload), group.number);
            if (!item) continue;
            if ([order containsObject:item.uri]) { chosen = item; break; }
            if (!chosen || (!chosen.title.length && item.title.length)) chosen = item;
        }
        if (!chosen || records[chosen.uri]) continue;
        NSUInteger index = chosen.kind - Albums;
        if ([order containsObject:chosen.uri]) reserved[index]++;
        else if (optional[index].count < shelfLimit) [optional[index] addObject:chosen.uri];
        else { load.limited = YES; continue; }
        records[chosen.uri] = chosen;
    }
    for (NSUInteger position = 0; position < shelfLimit; position++)
        for (NSUInteger index = 0; index < 3; index++) {
            if (position >= optional[index].count) continue;
            if (position + reserved[index] >= shelfLimit) load.limited = YES;
            else [order addObject:optional[index][position]];
        }
    load.records = records;
    load.order = [order.array copy];
    NSMutableArray *missing = [NSMutableArray array];
    for (NSString *uri in order) if (!complete(records[uri])) [missing addObject:uri];
    load.batches = batches(missing, SGSpotifyAlbumBatchSize);
    NSMutableArray *appearances = [NSMutableArray array];
    for (SGPBField *group in SGTrackFields(artist, 8, 2)) {
        if (appearances.count == shelfLimit) { load.limited = YES; break; }
        for (SGPBField *edition in SGTrackFields(SGPBParse(group.payload), 1, 2)) {
            SGRDiscRecord *item = record(SGPBParse(edition.payload), Albums);
            if (!item) continue;
            if ([order containsObject:item.uri]) break;
            [order addObject:item.uri];
            item.appearance = YES;
            [appearances addObject:item];
            break;
        }
    }
    load.appearances = appearances;
}

static const CGFloat coverSide = 156, headingHeight = 48, captionHeight = 56;

@interface SGRArtistDiscography () <UICollectionViewDataSource, UICollectionViewDelegate, UITableViewDataSource, UITableViewDelegate, SGRArtistReleaseTitles>
@property (nonatomic, strong) NSMutableSet<NSString *> *selection;
- (void)selectHeld:(NSString *)uri;
- (void)editRelease:(NSString *)uri;
@end

static CGFloat songLineHeight(UIFont *font) {
    return ceil(font.lineHeight) + SGRGrid / 2;
}

@interface SGRDiscSongCell : UITableViewCell
@property (nonatomic, readonly) UILabel *songTitle, *credits;
@end

@implementation SGRDiscSongCell {
    UIImageView *_note;
}
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier {
    if (!(self = [super initWithStyle:style reuseIdentifier:identifier])) return nil;
    self.backgroundColor = UIColor.clearColor;
    _note = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"music.note"]];
    _note.tintColor = SGRSecondary();
    _note.contentMode = UIViewContentModeScaleAspectFit;
    _songTitle = [UILabel new];
    _songTitle.textColor = SGRPrimary();
    _credits = [UILabel new];
    _credits.textColor = SGRSecondary();
    for (UIView *part in @[_note, _songTitle, _credits]) [self.contentView addSubview:part];
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect bounds = self.contentView.bounds;
    BOOL rtl = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    CGFloat side = 2 * SGRGrid;
    _note.frame = CGRectMake(rtl ? bounds.size.width - SGRSideMargin - side : SGRSideMargin,
                             (bounds.size.height - side) / 2, side, side);
    CGFloat indent = side + SGRGrid;
    CGFloat x = SGRSideMargin + (rtl ? 0 : indent);
    CGFloat width = MAX(0, bounds.size.width - 2 * SGRSideMargin - indent);
    _songTitle.frame = CGRectMake(x, SGRGrid, width, songLineHeight(_songTitle.font));
    _credits.frame = CGRectMake(x, CGRectGetMaxY(_songTitle.frame), width, songLineHeight(_credits.font));
}
@end

@interface SGRDiscCard : UICollectionViewCell
- (void)show:(SGRDiscRecord *)record owner:(SGRArtistDiscography *)owner;
- (void)updateCheck;
@end

@implementation SGRDiscCard {
    UIImageView *_art;
    UILabel *_title, *_year;
    NSURLSessionDataTask *_task;
    SGRDiscRecord *_record;
    __weak SGRArtistDiscography *_owner;
    UIImageView *_check;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    _art = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, coverSide, coverSide)];
    _art.layer.cornerCurve = kCACornerCurveContinuous;
    _art.layer.cornerRadius = SGRRadiusArtwork;
    _art.clipsToBounds = YES;
    _art.contentMode = UIViewContentModeScaleAspectFill;
    _art.backgroundColor = [UIColor.whiteColor colorWithAlphaComponent:0.1];
    _title = [[UILabel alloc] initWithFrame:CGRectMake(0, coverSide + SGRGrid, coverSide, 19)];
    _title.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    _title.textColor = SGRPrimary();
    _year = [[UILabel alloc] initWithFrame:CGRectMake(0, CGRectGetMaxY(_title.frame), coverSide, 17)];
    _year.font = [UIFont systemFontOfSize:13];
    _year.adjustsFontSizeToFitWidth = YES;
    _year.textColor = SGRSecondary();
    _check = [[UIImageView alloc] initWithFrame:CGRectMake(SGRGrid, SGRGrid, 26, 26)];
    _check.backgroundColor = [UIColor.blackColor colorWithAlphaComponent:0.75];
    _check.layer.cornerRadius = 13;
    for (UIView *part in @[_art, _title, _year, _check]) [self.contentView addSubview:part];
    self.isAccessibilityElement = YES;
    self.accessibilityTraits = UIAccessibilityTraitButton;
    __weak SGRDiscCard *weakSelf = self;
    SGRArtistAddReleaseHold(self, ^NSString *(UICollectionViewCell *cell, NSString **artist, NSString **title, NSString **name) {
        SGRDiscCard *card = (id)cell;
        SGRArtistDiscography *owner = card->_owner;
        if (owner.selection || ![owner.artist isEqual:SGRArtistPageArtist(SGRArtistPageOf(card), name)]) return nil;
        *artist = owner.artist;
        if (title) *title = card->_record.title;
        return card->_record.uri;
    }, ^(NSString *album) {
        SGRDiscCard *card = weakSelf;
        if (card && [card->_record.uri isEqual:album]) [card->_owner selectHeld:album];
    }, ^(NSString *album) {
        SGRDiscCard *card = weakSelf;
        if (card && [card->_record.uri isEqual:album]) [card->_owner editRelease:album];
    });
    return self;
}
- (void)dealloc { [_task cancel]; }
- (void)prepareForReuse {
    [super prepareForReuse];
    [_task cancel];
    _task = nil;
    _record = nil;
    _art.image = nil;
}
- (void)updateCheck {
    NSSet *selection = _owner.selection;
    BOOL selected = [selection containsObject:_record.uri];
    _check.hidden = !selection;
    _check.image = [UIImage systemImageNamed:selected ? @"checkmark.circle.fill" : @"circle"];
    _check.tintColor = selected ? SGRAccent() : SGRPrimary();
    _check.frame = CGRectMake(self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft ?
        coverSide - SGRGrid - _check.bounds.size.width : SGRGrid, SGRGrid, _check.bounds.size.width, _check.bounds.size.height);
    self.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
}
- (void)show:(SGRDiscRecord *)item owner:(SGRArtistDiscography *)owner {
    _owner = owner;
    _record = item;
    _title.text = item.title;
    _year.text = item.year;
    self.accessibilityLabel = item.title;
    self.accessibilityValue = item.year;
    if (!item.image) return;
    __weak SGRDiscCard *weakSelf = self;
    _task = [NSURLSession.sharedSession dataTaskWithURL:item.image completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        if (error || !data.length || ![response isKindOfClass:NSHTTPURLResponse.class] || ((NSHTTPURLResponse *)response).statusCode != 200) return;
        UIImage *image = [[UIImage imageWithData:data] imageByPreparingForDisplay];
        dispatch_async(dispatch_get_main_queue(), ^{
            SGRDiscCard *cell = weakSelf;
            if (cell && cell->_record == item) cell->_art.image = image;
        });
    }];
    [_task resume];
}
@end

@interface SGRDiscFlow : UICollectionViewFlowLayout @end
@implementation SGRDiscFlow
- (BOOL)flipsHorizontallyInOppositeLayoutDirection { return YES; }
@end

static NSString *fold(NSString *text) {
    return [text stringByFoldingWithOptions:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch locale:nil];
}

static BOOL containsTokens(NSString *text, NSArray *tokens) {
    for (NSString *token in tokens) if (![text containsString:token]) return NO;
    return YES;
}

static UIButton *discButton(id owner, SEL action, UIColor *color) {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitleColor:color forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    button.titleLabel.adjustsFontSizeToFitWidth = YES;
    [button addTarget:owner action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

static NSDictionary *typeLabels(void) {
    return @{@"album":SGL(@"settings.pixie.category.album", @"Album"),
             @"single":SGL(@"settings.pixie.category.single", @"Single"),
             @"ep":SGL(@"settings.artist.disc.ep", @"EP"),
             @"compilation":SGL(@"settings.pixie.category.compilation", @"Compilation"),
             @"mixtape":SGL(@"settings.artist.disc.mixtape", @"Mixtape")};
}

static void presentEditor(UIAlertController *sheet, UIView *anchor) {
    [sheet addAction:[UIAlertAction actionWithTitle:SGL(@"common.cancel", @"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = anchor;
    sheet.popoverPresentationController.sourceRect = anchor.bounds;
    SGPresentDark(sheet);
    [SGTopController() presentViewController:sheet animated:YES completion:nil];
}

@implementation SGRArtistDiscography {
    dispatch_block_t _cancel;
    NSArray<SGRDiscRecord *> *_records;
    NSArray<SGRDiscRecord *> *_display;
    NSDictionary *_titles;
    NSDictionary *_hidden;
    NSMutableDictionary<NSNumber *, NSArray<SGRDiscRecord *> *> *_sections;
    UISearchTextField *_search;
    UIStackView *_bar, *_actions;
    UILabel *_empty, *_count;
    UIButton *_mode, *_all, *_hide;
    NSArray<NSString *> *_tokens;
    NSMutableDictionary<NSNumber *, NSValue *> *_offsets;
    NSSet<NSString *> *_matches;
    NSMutableArray<NSArray *> *_pending;
    NSMutableDictionary<NSString *, SGRDiscCredit *> *_tracks;
    BOOL _partial, _invalidated;
    NSUInteger _requests;
    UITableView *_songs;
    UIFont *_songTitleFont, *_songCreditsFont;
    NSArray<SGRDiscCredit *> *_results;
    NSDictionary<NSString *, NSString *> *_contexts;
    CGFloat _messageHeight;
}
- (instancetype)initWithArtist:(NSString *)artist rows:(NSArray<NSString *> *)rows finished:(dispatch_block_t)finished {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;
    _artist = [artist copy];
    _required = [NSSet setWithArray:rows];
    SGRDiscLoad *load = [SGRDiscLoad new];
    load.finished = finished;
    __weak SGRArtistDiscography *weakSelf = self;
    NSData *ask = SGSpotifyExtensionRequest(@[artist], @[@(SGSpotifyArtistV4)]);
    _cancel = SGSpotifyMetadataRequest(SGSpotifyExtendedMetadataPath, ask, ^(NSData *data, NSInteger status, NSError *error) {
        NSArray *fields = !error && status == 200 ? entities(data, SGSpotifyArtistV4, [NSSet setWithObject:artist])[artist] : nil;
        NSUInteger groups[3] = {}, missing = 0;
        if (fields.count) artistRecords(fields, rows, load, groups);
        for (NSArray *batch in load.batches) missing += batch.count;
        SGLog(@"artist disc: ArtistV4 status=%ld error=%@ bytes=%lu groups=%lu/%lu/%lu required=%lu selected=%lu missing=%lu",
            (long)status, discError(error), (unsigned long)data.length, (unsigned long)groups[0], (unsigned long)groups[1],
            (unsigned long)groups[2], (unsigned long)rows.count, (unsigned long)load.order.count, (unsigned long)missing);
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf hydrate:load]; });
    });
    return self;
}
- (void)hydrate:(SGRDiscLoad *)load {
    if (_invalidated) return;
    _cancel = nil;
    NSArray *batch = load.batches.firstObject;
    if (!batch) {
        NSMutableArray *items = [NSMutableArray array];
        NSMutableSet *available = [NSMutableSet set];
        NSUInteger counts[3] = {};
        for (NSString *uri in load.order) {
            SGRDiscRecord *item = load.records[uri];
            if (!complete(item)) continue;
            NSUInteger index = item.kind - Albums;
            if (counts[index] >= shelfLimit && ![_required containsObject:uri]) continue;
            counts[index]++;
            [items addObject:item];
            [available addObject:uri];
        }
        BOOL success = [_required isSubsetOfSet:available];
        _albums = success ? available : [NSSet set];
        if (success) {
            _records = [items arrayByAddingObjectsFromArray:load.appearances];
            _partial = load.limited || items.count < load.order.count;
        }
        SGLog(@"artist disc: result=%@ reason=%@ required=%lu available=%lu shelves=%lu/%lu/%lu",
            success ? @"ready" : @"native", success ? @"complete" : load.order ? @"required-incomplete" : @"artist-unavailable",
            (unsigned long)_required.count, (unsigned long)available.count, (unsigned long)counts[0],
            (unsigned long)counts[1], (unsigned long)counts[2]);
        load.finished();
        return;
    }
    [load.batches removeObjectAtIndex:0];
    load.batch++;
    NSSet *required = _required;
    __weak SGRArtistDiscography *weakSelf = self;
    NSData *ask = SGSpotifyExtensionRequest(batch, @[@(SGSpotifyAlbumV4)]);
    _cancel = SGSpotifyMetadataRequest(SGSpotifyExtendedMetadataPath, ask, ^(NSData *data, NSInteger status, NSError *error) {
        NSDictionary *details = !error && status == 200 ? entities(data, SGSpotifyAlbumV4, [NSSet setWithArray:batch]) : nil;
        NSUInteger usable = 0, missing = 0;
        for (NSString *uri in details) {
            SGRDiscRecord *item = record(details[uri], load.records[uri].kind);
            if (!complete(item)) continue;
            SGRDiscRecord *summary = load.records[uri];
            if (summary) {
                if (!item.artists.length) item.artists = summary.artists;
                item.artistIDs = [item.artistIDs setByAddingObjectsFromSet:summary.artistIDs];
                if (!item.tracks.count) item.tracks = summary.tracks;
            }
            item.hydrated = YES;
            load.records[uri] = item;
            usable++;
        }
        for (NSString *uri in required) if (!complete(load.records[uri])) missing++;
        SGLog(@"artist disc: AlbumV4 batch=%lu requested=%lu status=%ld error=%@ bytes=%lu decoded=%lu usable=%lu requiredMissing=%lu",
            (unsigned long)load.batch, (unsigned long)batch.count, (long)status, discError(error), (unsigned long)data.length,
            (unsigned long)details.count, (unsigned long)usable, (unsigned long)missing);
        splitOversized(load.batches, batch, error);
        dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf hydrate:load]; });
    });
}
- (void)invalidate {
    _invalidated = YES;
    if (_cancel) _cancel();
    _cancel = nil;
}
- (void)dealloc {
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [self invalidate];
}
- (void)showAll {
    if (![_artist isEqual:SGRArtistPageArtist(SGRArtistPageOf(self), NULL)]) return;
    if (_activateNative && _activateNative()) return;
    SGOpenSpotifyURI([NSURL URLWithString:[_artist stringByAppendingString:@":releases"]]);
}
- (void)overridesChanged:(NSNotification *)note {
    if (![note.object isEqual:_artist]) return;
    [self projectReleases];
    [self refresh];
}
- (void)projectReleases {
    NSDictionary *page = SGRArtistReleaseOverrides(_artist);
    NSDictionary *labels = typeLabels();
    NSDictionary *kinds = @{@"album":@(Albums), @"single":@(Singles), @"ep":@(Singles),
                            @"compilation":@(Compilations), @"mixtape":@(Mixtapes)};
    NSDictionary *natural = @{@(Albums):@"album", @(Singles):@"single", @(Compilations):@"compilation"};
    NSMutableDictionary *items = [NSMutableDictionary dictionary];
    for (SGRDiscRecord *source in _records) {
        if (!source.title.length) continue;
        NSDictionary *edit = page[@"releases"][source.uri];
        NSString *type = edit[@"type"];
        NSString *date = edit[@"date"] ?: source.year;
        SGRDiscRecord *item = [SGRDiscRecord new];
        item.uri = source.uri;
        item.title = source.title;
        item.image = source.image;
        item.tracks = source.tracks;
        item.appearance = source.appearance;
        item.artistIDs = source.artistIDs;
        item.kind = type ? [kinds[type] unsignedIntegerValue] : source.kind;
        item.year = !type ? date : date.length ? [NSString stringWithFormat:@"%@ · %@", date, labels[type]] : labels[type];
        NSString *term = type ?: natural[@(source.kind)];
        NSString *category = _titles[@(item.kind)];
        if ([type isEqual:@"single"]) category = SGL(@"settings.pixie.category.singles", @"Singles");
        else if ([type isEqual:@"ep"]) category = SGL(@"settings.pixie.category.eps", @"EPs");
        item.searchText = fold([NSString stringWithFormat:@"%@ %@ %@ %@ %@s%@ %@", item.title, date ?: @"", category,
            labels[term], term, !type && item.kind == Singles ? @" eps" : @"", source.artists]);
        items[item.uri] = item;
    }
    NSMutableArray *display = [NSMutableArray array];
    for (NSString *uri in page[@"order"]) {
        if (items[uri]) [display addObject:items[uri]];
        [items removeObjectForKey:uri];
    }
    for (SGRDiscRecord *source in _records) if (items[source.uri]) [display addObject:items[source.uri]];
    _display = display;
}
- (void)sizeSongRows {
    _songTitleFont = [UIFont preferredFontForTextStyle:UIFontTextStyleBody compatibleWithTraitCollection:self.traitCollection];
    _songCreditsFont = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline compatibleWithTraitCollection:self.traitCollection];
    _songs.rowHeight = 2 * SGRGrid + songLineHeight(_songTitleFont) + songLineHeight(_songCreditsFont);
}
- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    if (!_songs || [previous.preferredContentSizeCategory isEqual:self.traitCollection.preferredContentSizeCategory]) return;
    CGFloat before = self.height;
    [self sizeSongRows];
    [_songs reloadData];
    [self setNeedsLayout];
    if (before != self.height && _heightChanged) _heightChanged();
}
- (void)buildShelves {
    _titles = @{@(Albums):SGL(@"settings.pixie.category.albums", @"Albums"),
                             @(Singles):SGL(@"settings.pixie.category.singles_eps", @"Singles & EPs"),
                             @(Compilations):SGL(@"settings.pixie.category.compilations", @"Compilations"),
                             @(Mixtapes):SGL(@"settings.artist.disc.mixtapes", @"Mixtapes")};
    [self projectReleases];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(overridesChanged:)
        name:SGRArtistReleaseOverridesDidChange object:nil];
    for (ReleaseKind kind = Albums; kind <= Mixtapes; kind++) {
        UIButtonConfiguration *config = UIButtonConfiguration.plainButtonConfiguration;
        config.baseForegroundColor = SGRPrimary();
        config.image = [UIImage systemImageNamed:@"chevron.forward"];
        config.imagePlacement = NSDirectionalRectEdgeTrailing;
        config.imagePadding = SGRGrid / 2;
        config.contentInsets = NSDirectionalEdgeInsetsMake(0, SGRSideMargin, 0, SGRSideMargin);
        config.attributedTitle = [[NSAttributedString alloc] initWithString:_titles[@(kind)]
            attributes:@{NSFontAttributeName:[UIFont boldSystemFontOfSize:20]}];
        UIButton *heading = [UIButton buttonWithConfiguration:config primaryAction:nil];
        heading.tag = kind;
        heading.isAccessibilityElement = YES;
        heading.accessibilityLabel = _titles[@(kind)];
        heading.accessibilityTraits = UIAccessibilityTraitButton | UIAccessibilityTraitHeader;
        heading.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
        [heading addTarget:self action:@selector(showAll) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:heading];
        SGRDiscFlow *flow = [SGRDiscFlow new];
        flow.scrollDirection = UICollectionViewScrollDirectionHorizontal;
        flow.itemSize = CGSizeMake(coverSide, coverSide + captionHeight);
        flow.minimumLineSpacing = SGRGrid * 1.5;
        flow.sectionInset = UIEdgeInsetsMake(0, SGRSideMargin, 0, SGRSideMargin);
        UICollectionView *shelf = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:flow];
        shelf.tag = kind;
        shelf.backgroundColor = UIColor.clearColor;
        shelf.showsHorizontalScrollIndicator = NO;
        shelf.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
        [shelf registerClass:SGRDiscCard.class forCellWithReuseIdentifier:@"release"];
        shelf.dataSource = self;
        shelf.delegate = self;
        [self addSubview:shelf];
    }
    _search = [UISearchTextField new];
    _search.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    _search.textColor = SGRPrimary();
    _search.tintColor = SGRAccent();
    _search.accessibilityLabel = _search.placeholder = SGL(@"settings.artist.hidden_releases.search", @"Release, song, artist, year or type");
    _search.clearButtonMode = UITextFieldViewModeWhileEditing;
    _search.returnKeyType = UIReturnKeySearch;
    [_search addTarget:self action:@selector(searchChanged) forControlEvents:UIControlEventEditingChanged | UIControlEventEditingDidEnd];
    [_search addTarget:_search action:@selector(resignFirstResponder) forControlEvents:UIControlEventEditingDidEndOnExit];
    _mode = discButton(self, @selector(toggleMode), SGRPrimary());
    [_mode setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    _bar = [[UIStackView alloc] initWithArrangedSubviews:@[_search, _mode]];
    _all = discButton(self, @selector(toggleAll), SGRPrimary());
    _count = [UILabel new];
    _count.textColor = SGRSecondary();
    _count.font = [UIFont systemFontOfSize:14];
    _count.adjustsFontSizeToFitWidth = YES;
    _count.textAlignment = NSTextAlignmentCenter;
    _hide = discButton(self, @selector(confirmHide), UIColor.systemRedColor);
    [_hide setTitle:SGL(@"settings.artist.hidden_releases.hide.selected", @"Hide selected") forState:UIControlStateNormal];
    _actions = [[UIStackView alloc] initWithArrangedSubviews:@[_all, _count, _hide]];
    _actions.distribution = UIStackViewDistributionFillProportionally;
    _actions.hidden = YES;
    _bar.spacing = _actions.spacing = SGRGrid;
    _empty = [UILabel new];
    _empty.numberOfLines = 0;
    _empty.lineBreakMode = NSLineBreakByWordWrapping;
    _empty.textAlignment = NSTextAlignmentCenter;
    _empty.textColor = SGRSecondary();
    _empty.font = [UIFont systemFontOfSize:15];
    _songs = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    _songs.backgroundColor = UIColor.clearColor;
    _songs.separatorStyle = UITableViewCellSeparatorStyleNone;
    _songs.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [self sizeSongRows];
    _songs.dataSource = self;
    _songs.delegate = self;
    [_songs registerClass:SGRDiscSongCell.class forCellReuseIdentifier:@"song"];
    for (UIView *part in @[_bar, _actions, _empty, _songs]) [self addSubview:part];
}
- (void)filterHidden:(NSDictionary *)hidden {
    if (!_records || [_hidden isEqual:hidden]) return;
    if (!_search) [self buildShelves];
    _hidden = [hidden copy];
    [_selection minusSet:[NSSet setWithArray:hidden.allKeys]];
    [self refresh];
}
- (void)queueTracks {
    _tracks = [NSMutableDictionary dictionary];
    NSMutableOrderedSet *uris = [NSMutableOrderedSet orderedSet];
    NSUInteger longest = 0;
    for (SGRDiscRecord *item in _records) {
        if (!item.tracks.count || !item.title.length) _partial = YES;
        longest = MAX(longest, item.tracks.count);
    }
    // Give every release a turn before a large box set can consume the budget.
    for (NSUInteger i = 0; i < longest && uris.count <= searchTrackLimit; i++) {
        for (SGRDiscRecord *item in _records)
            if (i < item.tracks.count) [uris addObject:item.tracks[i]];
    }
    if (uris.count > searchTrackLimit) _partial = YES;
    _pending = batches([uris.array subarrayWithRange:NSMakeRange(0, MIN(uris.count, searchTrackLimit))], trackBatchSize);
    [self projectReleases];
}
- (void)loadSearch {
    if (_invalidated || !_tokens.count || _cancel) return;
    if (!_pending) {
        NSMutableArray *missing = [NSMutableArray array];
        for (SGRDiscRecord *item in _records) {
            if (item.hydrated || (item.tracks.count && item.title.length)) continue;
            if (missing.count == 4 * shelfLimit) { _partial = YES; break; }
            [missing addObject:item.uri];
        }
        _pending = batches(missing, SGSpotifyAlbumBatchSize);
    }
    if (!_pending.count && !_tracks) [self queueTracks];
    NSArray *batch = _pending.firstObject;
    if (!batch) return;
    if (_requests == searchRequestLimit) {
        _partial = YES;
        [_pending removeAllObjects];
        return;
    }
    _requests++;
    [_pending removeObjectAtIndex:0];
    BOOL songs = _tracks != nil;
    NSData *ask = SGSpotifyExtensionRequest(batch, @[@(songs ? SGSpotifyTrackV4 : SGSpotifyAlbumV4)]);
    __weak SGRArtistDiscography *weakSelf = self;
    _cancel = SGSpotifyMetadataRequest(SGSpotifyExtendedMetadataPath, ask, ^(NSData *data, NSInteger status, NSError *error) {
        NSSet *wanted = [NSSet setWithArray:batch];
        NSMutableDictionary *loaded = [NSMutableDictionary dictionary];
        if (!error && status == 200) {
            if (songs) {
                SGSpotifyVisitTracks(data, wanted, ^BOOL(NSString *uri, NSArray *fields) {
                    NSString *title = SGPBText(SGPBFirst(fields, 2));
                    if (!title.length || ![SGSpotifyEntityURI(fields, @"track") isEqual:uri]) return NO;
                    SGRDiscCredit *track = [SGRDiscCredit new];
                    track.uri = uri;
                    track.title = title;
                    credits(track, [SGTrackFields(fields, 4, 2) arrayByAddingObjectsFromArray:SGTrackFields(fields, 32, 2)]);
                    loaded[uri] = track;
                    return NO;
                });
            } else {
                NSDictionary *details = entities(data, SGSpotifyAlbumV4, wanted);
                for (NSString *uri in details) loaded[uri] = record(details[uri], 0);
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            SGRArtistDiscography *owner = weakSelf;
            if (!owner || owner->_invalidated) return;
            owner->_cancel = nil;
            if (!splitOversized(owner->_pending, batch, error)) {
                if (loaded.count < batch.count) owner->_partial = YES;
                if (songs) [owner->_tracks addEntriesFromDictionary:loaded];
                else for (SGRDiscRecord *item in owner->_records) {
                    SGRDiscRecord *detail = loaded[item.uri];
                    if (!detail) continue;
                    item.tracks = detail.tracks;
                    if (detail.artists.length) item.artists = detail.artists;
                    item.artistIDs = [item.artistIDs setByAddingObjectsFromSet:detail.artistIDs];
                    if (item.appearance) {
                        item.title = detail.title ?: item.title;
                        item.image = detail.image ?: item.image;
                        item.year = detail.year ?: item.year;
                        item.kind = detail.kind ?: item.kind;
                    }
                }
            }
            if (!owner->_tokens.count) return;
            [owner loadSearch];
            [owner refresh];
        });
    });
}
- (void)searchChanged {
    if (_search.markedTextRange) return;
    NSMutableArray *tokens = [NSMutableArray array];
    for (NSString *part in [fold(_search.text) componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet])
        if (part.length) [tokens addObject:part];
    if (!_tokens.count && tokens.count) {
        _offsets = [NSMutableDictionary dictionary];
        for (UICollectionView *rail in self.subviews)
            if ([rail isKindOfClass:UICollectionView.class] && !rail.hidden)
                _offsets[@(rail.tag)] = [NSValue valueWithCGPoint:rail.contentOffset];
    }
    _tokens = tokens;
    [self loadSearch];
    _songs.contentOffset = CGPointZero;
    [self refresh];
    if (!_tokens.count) _offsets = nil;
}
- (void)refresh {
    CGFloat previous = self.height;
    NSMutableDictionary *sections = [NSMutableDictionary dictionary];
    NSMutableSet *matches = [NSMutableSet set];
    NSMutableArray *results = [NSMutableArray array];
    NSMutableDictionary *contexts = [NSMutableDictionary dictionary];
    BOOL available = NO;
    for (SGRDiscRecord *item in _display) {
        if (_hidden[item.uri]) continue;
        if (item.appearance && !_tokens.count) continue;
        if (!item.appearance) available = YES;
        BOOL eligible = !item.appearance || [item.artistIDs containsObject:_artist];
        BOOL match = NO;
        if (_tokens.count && _tracks.count) for (NSString *uri in item.tracks) {
            SGRDiscCredit *track = _tracks[uri];
            if (!track || (item.appearance && ![track.artistIDs containsObject:_artist])) continue;
            eligible = YES;
            NSString *text = fold([NSString stringWithFormat:@"%@ %@", track.title, track.artists]);
            if (!containsTokens(text, _tokens)) continue;
            match = YES;
            if (!contexts[uri]) {
                [results addObject:track];
                contexts[uri] = item.title;
            }
        }
        if (!match) match = eligible && containsTokens(item.searchText, _tokens);
        if (!match) continue;
        [matches addObject:item.uri];
        NSNumber *key = @(item.kind);
        if (!sections[key]) sections[key] = [NSMutableArray array];
        [sections[key] addObject:item];
    }
    if (!available) {
        _selection = nil;
        [_search resignFirstResponder];
    }
    _matches = matches;
    NSDictionary *old = _sections;
    _sections = sections;
    _bar.hidden = !available;
    _results = results;
    _contexts = contexts;
    _songs.hidden = !available || !results.count;
    [_songs reloadData];
    NSString *message = nil;
    if (available && _tokens.count) {
        if (_cancel) message = SGL(@"settings.artist.disc.loading", @"Searching songs and collaborations…");
        else {
            if (!matches.count)
                message = [NSString stringWithFormat:SGL(@"liked.search.no_results", @"No results found for “%@”."), _search.text];
            if (_partial) {
                NSString *notice = SGL(@"settings.artist.disc.partial", @"Only some songs and collaborations were searched.");
                message = message ? [NSString stringWithFormat:@"%@\n%@", message, notice] : notice;
            }
        }
    }
    _empty.hidden = !message;
    _empty.text = message;
    _messageHeight = [self messageHeight];
    for (UIView *part in self.subviews) {
        if (!part.tag) continue;
        NSNumber *key = @(part.tag);
        part.hidden = !sections[key];
        if (![part isKindOfClass:UICollectionView.class]) continue;
        UICollectionView *rail = (id)part;
        if (![old[key] isEqual:sections[key]]) [rail reloadData];
        if (!_tokens.count && _offsets[key] && !part.hidden) {
            [rail layoutIfNeeded];
            CGPoint point = _offsets[key].CGPointValue;
            point.x = MIN(point.x, MAX(0, rail.contentSize.width - rail.bounds.size.width));
            rail.contentOffset = point;
        }
    }
    [self updateSelection];
    if (previous != self.height && _heightChanged) _heightChanged();
}
- (void)updateSelection {
    _actions.hidden = !_selection;
    [_mode setTitle:_selection ? SGL(@"common.cancel", @"Cancel") : SGL(@"settings.pixie.library.select", @"Select")
           forState:UIControlStateNormal];
    _all.enabled = _matches.count > 0;
    BOOL all = _selection && _all.enabled && [_matches isSubsetOfSet:_selection];
    [_all setTitle:all ? SGL(@"liked.none", @"Deselect All") : SGL(@"liked.all", @"Select All") forState:UIControlStateNormal];
    _count.text = _selection.count == 1 ? SGL(@"settings.artist.hidden_releases.selected_one", @"1 release selected")
        : [NSString stringWithFormat:SGL(@"settings.pixie.artist.selected_releases", @"%lu releases selected"), (unsigned long)_selection.count];
    _hide.enabled = _selection.count > 0;
    for (UICollectionView *rail in self.subviews)
        if ([rail isKindOfClass:UICollectionView.class] && !rail.hidden)
            for (SGRDiscCard *card in rail.visibleCells) [card updateCheck];
    [self setNeedsLayout];
}
- (void)toggleMode {
    _selection = _selection ? nil : [NSMutableSet set];
    [self updateSelection];
    if (_heightChanged) _heightChanged();
}
- (void)selectHeld:(NSString *)uri {
    if (![_matches containsObject:uri]) return;
    if (!_selection) [self toggleMode];
    [_selection addObject:uri];
    [self updateSelection];
}
- (void)editDate:(SGRDiscRecord *)item {
    NSDictionary *edit = SGRArtistReleaseOverrides(_artist)[@"releases"][item.uri];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:SGL(@"settings.artist.disc.date", @"Release date")
        message:SGL(@"settings.artist.disc.format", @"YYYY or YYYY-MM-DD. Leave blank to use Spotify’s date.")
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
        field.text = edit[@"date"];
        field.placeholder = SGL(@"menu.default", @"Default");
    }];
    UITextField *input = alert.textFields.firstObject;
    __block NSString *date = input.text;
    UIAlertAction *save = [UIAlertAction actionWithTitle:SGL(@"common.save", @"Save") style:UIAlertActionStyleDefault
        handler:^(UIAlertAction *action) {
            SGRArtistSetRelease(self.artist, item.uri, date.length ? date : nil, edit[@"type"]);
        }];
    [input addAction:[UIAction actionWithHandler:^(UIAction *action) {
        UITextField *field = action.sender;
        date = [field.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        save.enabled = !date.length || SGRReleaseDateValid(date);
    }] forControlEvents:UIControlEventEditingChanged];
    [alert addAction:save];
    presentEditor(alert, _bar);
}
- (void)editType:(SGRDiscRecord *)item {
    NSDictionary *edit = SGRArtistReleaseOverrides(_artist)[@"releases"][item.uri];
    NSDictionary *labels = typeLabels();
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:SGL(@"settings.artist.disc.type", @"Release type")
        message:item.title preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSString *type in [@[@""] arrayByAddingObjectsFromArray:SGRReleaseTypes()]) {
        NSString *title = labels[type] ?: SGL(@"menu.default", @"Default");
        [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            SGRArtistSetRelease(self.artist, item.uri, edit[@"date"], type.length ? type : nil);
        }]];
    }
    presentEditor(sheet, _bar);
}
- (void)editRelease:(NSString *)uri {
    if (![_matches containsObject:uri]) return;
    SGRDiscRecord *item = nil;
    for (SGRDiscRecord *other in _display) if ([other.uri isEqual:uri]) item = other;
    NSMutableArray *shelf = [NSMutableArray array];
    for (SGRDiscRecord *other in _display)
        if (other.kind == item.kind && !_hidden[other.uri] && (!other.appearance || [_matches containsObject:other.uri]))
            [shelf addObject:other.uri];
    NSUInteger index = [shelf indexOfObject:uri];
    NSDictionary *page = SGRArtistReleaseOverrides(_artist);
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:item.title message:item.year
        preferredStyle:UIAlertControllerStyleActionSheet];
    void (^option)(NSString *, dispatch_block_t) = ^(NSString *title, dispatch_block_t run) {
        [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            run();
        }]];
    };
    option(SGL(@"settings.artist.disc.date", @"Release date"), ^{ [self editDate:item]; });
    option(SGL(@"settings.artist.disc.type", @"Release type"), ^{ [self editType:item]; });
    void (^move)(NSUInteger) = ^(NSUInteger destination) {
        [shelf exchangeObjectAtIndex:index withObjectAtIndex:destination];
        NSArray *prefix = [shelf subarrayWithRange:NSMakeRange(0, MAX(index, destination) + 1)];
        SGRArtistSetReleaseOrder(self.artist, [prefix arrayByAddingObjectsFromArray:page[@"order"] ?: @[]]);
    };
    if (index) option(SGL(@"settings.artist.disc.earlier", @"Move earlier"), ^{ move(index - 1); });
    if (index + 1 < shelf.count) option(SGL(@"settings.artist.disc.later", @"Move later"), ^{ move(index + 1); });
    if (page[@"releases"][uri]) option(SGL(@"settings.artist.disc.reset", @"Reset release details"), ^{
        SGRArtistSetRelease(self.artist, uri, nil, nil);
    });
    if (page[@"order"]) option(SGL(@"settings.artist.disc.reset_order", @"Reset artist’s release order"), ^{
        SGRArtistSetReleaseOrder(self.artist, nil);
    });
    presentEditor(sheet, _bar);
}
- (void)toggleAll {
    if ([_matches isSubsetOfSet:_selection]) [_selection minusSet:_matches];
    else [_selection unionSet:_matches];
    [self updateSelection];
}
- (void)confirmHide {
    NSString *name;
    if (![_artist isEqual:SGRArtistPageArtist(SGRArtistPageOf(self), &name)]) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:_count.text
        message:SGL(@"settings.artist.hidden_releases.hide.message", @"Only on this artist’s page and its Show all list. Bring it back in Screens › Artists › Hidden releases.")
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:SGL(@"common.cancel", @"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:_hide.currentTitle style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        NSMutableDictionary *titles = [NSMutableDictionary dictionary];
        for (SGRDiscRecord *item in self->_records)
            if ([self.selection containsObject:item.uri]) titles[item.uri] = item.title;
        if (self.selection) [self toggleMode];
        SGRArtistSetReleasesHidden(self.artist, titles, name, YES);
    }]];
    SGPresentDark(alert);
    [SGTopController() presentViewController:alert animated:YES completion:nil];
}
- (NSArray *)sgr_releaseTitles {
    NSMutableArray *titles = [NSMutableArray array];
    for (SGRDiscRecord *item in _records) if (!item.appearance) [titles addObject:item.title];
    return titles;
}
- (CGFloat)messageHeight {
    if (_empty.hidden) return 0;
    CGFloat width = MAX(0, self.bounds.size.width - 2 * SGRSideMargin);
    return MAX(headingHeight, ceil([_empty sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height) + 2 * SGRGrid);
}
- (CGFloat)songHeight {
    return _songs.hidden ? 0 : MIN(4, _results.count) * _songs.rowHeight;
}
- (CGFloat)height {
    if (!_bar || _bar.hidden) return 0;
    return headingHeight * (1 + !!_selection) + _messageHeight + [self songHeight]
        + _sections.count * (headingHeight + coverSide + captionHeight);
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat y = 0;
    if (!_bar || _bar.hidden) return;
    CGFloat measured = [self messageHeight];
    if (_messageHeight != measured) {
        _messageHeight = measured;
        if (_heightChanged) _heightChanged();
    }
    for (UIView *control in @[_bar, _actions, _empty]) {
        if (control.hidden) continue;
        control.semanticContentAttribute = self.semanticContentAttribute;
        CGFloat height = control == _empty ? _messageHeight : headingHeight;
        control.frame = CGRectMake(SGRSideMargin, y, MAX(0, self.bounds.size.width - 2 * SGRSideMargin), height);
        y += height;
    }
    _songs.frame = CGRectMake(0, y, self.bounds.size.width, [self songHeight]);
    y += [self songHeight];
    for (UIView *part in self.subviews) {
        if (!part.tag || part.hidden) continue;
        part.semanticContentAttribute = self.semanticContentAttribute;
        CGFloat height = [part isKindOfClass:UIButton.class] ? headingHeight : coverSide + captionHeight;
        part.frame = CGRectMake(0, y, self.bounds.size.width, height);
        y += height;
    }
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    return _results.count;
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    SGRDiscSongCell *cell = [table dequeueReusableCellWithIdentifier:@"song" forIndexPath:path];
    SGRDiscCredit *track = _results[path.row];
    cell.songTitle.font = _songTitleFont;
    cell.songTitle.text = track.title;
    cell.credits.font = _songCreditsFont;
    cell.credits.text = [NSString stringWithFormat:@"%@ · %@", track.artists, _contexts[track.uri]];
    cell.accessibilityLabel = [NSString stringWithFormat:@"%@, %@", cell.songTitle.text, cell.credits.text];
    return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:NO];
    if (!_invalidated && [_artist isEqual:SGRArtistPageArtist(SGRArtistPageOf(self), NULL)])
        SGOpenSpotifyURI([NSURL URLWithString:_results[path.row].uri]);
}
- (NSInteger)collectionView:(UICollectionView *)list numberOfItemsInSection:(NSInteger)section {
    return _sections[@(list.tag)].count;
}
- (UICollectionViewCell *)collectionView:(UICollectionView *)list cellForItemAtIndexPath:(NSIndexPath *)path {
    SGRDiscCard *cell = [list dequeueReusableCellWithReuseIdentifier:@"release" forIndexPath:path];
    [cell show:_sections[@(list.tag)][path.item] owner:self];
    return cell;
}
- (void)collectionView:(UICollectionView *)list willDisplayCell:(UICollectionViewCell *)cell forItemAtIndexPath:(NSIndexPath *)path {
    [(SGRDiscCard *)cell updateCheck];
}
- (void)collectionView:(UICollectionView *)list didSelectItemAtIndexPath:(NSIndexPath *)path {
    [list deselectItemAtIndexPath:path animated:NO];
    if (![_artist isEqual:SGRArtistPageArtist(SGRArtistPageOf(self), NULL)]) return;
    NSString *uri = _sections[@(list.tag)][path.item].uri;
    if (!_selection) SGOpenSpotifyURI([NSURL URLWithString:uri]);
    else {
        if ([_selection containsObject:uri]) [_selection removeObject:uri];
        else [_selection addObject:uri];
        [self updateSelection];
    }
}
@end
