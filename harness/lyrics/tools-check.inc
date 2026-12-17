#import "Redesigned/Player/PlayerLyricLine.h"

extern BOOL SGHarnessLooking, SGHarnessMissing, SGHarnessOffer;
extern NSString *SGHarnessImported, *SGHarnessOfferTrack;
extern NSString *SGHarnessCompletedLookup;
extern BOOL SGHarnessOfflineRead;
extern BOOL SGRPlayerLyricsAvailable(void);
extern void (^SGHarnessRetryLyrics)(NSString *);

static UIButton *toolNamed(UIView *view, NSString *title) {
    if (view.hidden) return nil;
    if ([view isKindOfClass:UIButton.class]) {
        UIButton *button = (UIButton *)view;
        if ([button.configuration.title isEqual:title] || [button.currentTitle isEqual:title]) return button;
    }
    for (UIView *child in view.subviews) {
        UIButton *button = toolNamed(child, title);
        if (button) return button;
    }
    return nil;
}

static void subtitleChecks(void) {
    SGKaraokeLine *line = sungLine(0, @"별");
    SGKaraokeLine *generated = sungLine(0, @"byeol");
    check(!SGRPlayerLineReading(line, nil, YES) && !SGRPlayerLineReading(line, generated, NO),
          @"cover line omits unavailable or disabled pronunciation");
    check([SGRPlayerLineReading(line, generated, YES) isEqual:@"byeol"], @"cover line accepts the prepared reading");
    line.pronunciation = sungLine(0, @"  byul  ");
    NSString *reading = SGRPlayerLineReading(line, generated, YES);
    UIFont *font = [UIFont systemFontOfSize:15];
    check([SGRPlayerLineSubtitle(@"star", reading, 300, font) isEqual:@"star · byul"],
          @"cover line fits translation and trimmed source reading on one row");
    check([SGRPlayerLineSubtitle(@"star", reading, 35, font) isEqual:@"star"],
          @"a narrow slot keeps the translation rather than cutting it off for pronunciation");
    CGFloat secondary = 18;
    check(SGRPlayerCompactRows(60, 22, &secondary) == 2 && secondary == 0,
          @"cover floor and two lyric rows take precedence over the reading");
    line.pronunciation = sungLine(0, @"별!");
    check(!SGRPlayerLineReading(line, nil, YES), @"a reading repeating the lyric is not drawn");
}

static void toolsChecks(UIWindow *window) {
    subtitleChecks();
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSDictionary *saved = [defaults dictionaryWithValuesForKeys:@[SGRKeyLyricsLook, SGKeyLyricsDelay]];
    [defaults removeObjectForKey:SGRKeyLyricsLook];
    [defaults setInteger:0 forKey:SGKeyLyricsDelay];
    NSString *track = @"tools";
    SGHarnessPlayingTrack = track;
    SGHarnessStartClock(2050, 0, -1, 0);
    SGKaraokeKeepLines(track, nil);
    UIViewController *root = [UIViewController new];
    window.rootViewController = root;
    [window makeKeyAndVisible];
    SGRKaraokeView *view = [[SGRKaraokeView alloc] initWithFrame:CGRectMake(0, 0, 360, 600)];
    view.traitOverrides.displayScale = 2;
    view.sizePlace = SGRLyricsPlacePlayer;
    [root.view addSubview:view];
    [view tick];
    check(view.hidden && !SGRPlayerLyricsAvailable(), @"an unknown lookup is not a confirmed miss");
    SGHarnessLooking = YES;
    [view tick];
    check(!SGRPlayerLyricsAvailable() && extrasLabel(view, @"Loading lyrics…") && !toolNamed(view, @"Retry"),
          @"pending Spotify lookup does not enable a missing-lyrics action");
    SGHarnessLooking = NO;
    SGHarnessCompletedLookup = track;
    [NSNotificationCenter.defaultCenter postNotificationName:SGKaraokeLinesKeptNotification object:track];
    check(SGRPlayerLyricsAvailable() && extrasWait(^BOOL {
        return toolNamed(view, @"Retry").enabled && toolNamed(view, @"Import LRC…").enabled;
    }), @"Spotify-only miss enables player recovery without a provider miss or load failure");
    SGHarnessPlayingTrack = @"unresolved";
    [view tick];
    check(!SGRPlayerLyricsAvailable() && view.hidden, @"a completed Spotify miss does not follow a track switch");
    SGHarnessPlayingTrack = track;
    SGHarnessOfflineRead = YES;
    [view tick];
    check(!SGRPlayerLyricsAvailable() && !toolNamed(view, @"Retry"), @"reload suppresses the previous miss during the disk lookup");
    SGHarnessOfflineRead = NO;
    SGHarnessCompletedLookup = nil;
    SGHarnessMissing = YES;
    [view tick];
    UIButton *retry = toolNamed(view, @"Retry");
    check(!view.hidden && retry.enabled, @"confirmed miss offers retry");
    __block NSString *retried;
    SGHarnessRetryLyrics = ^(NSString *key) { retried = key; SGHarnessLooking = YES; };
    [retry sendActionsForControlEvents:UIControlEventTouchUpInside];
    check([retried isEqual:track] && extrasLabel(view, @"Loading lyrics…") && !toolNamed(view, @"Retry"),
          @"retry requests this song and shows loading without a second retry");
    SGHarnessLooking = SGHarnessMissing = NO;
    SGHarnessRetryLyrics = nil;
    SGKaraokeKeepLines(track, @[]);
    [view tick];
    [toolNamed(view, @"Import LRC…") sendActionsForControlEvents:UIControlEventTouchUpInside];
    UIDocumentPickerViewController *picker = [sg_sheet isKindOfClass:UIDocumentPickerViewController.class] ? (id)sg_sheet : nil;
    SGHarnessPlayingTrack = @"next";
    [picker.delegate documentPicker:picker didPickDocumentsAtURLs:@[[NSURL fileURLWithPath:@"/fixture.lrc"]]];
    check([SGHarnessImported isEqual:track], @"instrumental import links to the song that opened Files even after a skip");
    sg_sheet = nil;
    SGHarnessPlayingTrack = track;
    [toolNamed(view, @"Lyrics source & sync") sendActionsForControlEvents:UIControlEventTouchUpInside];
    sg_sheet.view.traitOverrides.displayScale = 2;
    UIButton *source = toolNamed(sg_sheet.view, @"Lyrics Source");
    check([itemIn(source.menu, @"Imported lyrics").subtitle isEqual:@"fixture.lrc"],
          @"the source panel names the currently linked file");
    UIViewController *panel = sg_sheet;
    [toolNamed(panel.view, @"Import LRC…") sendActionsForControlEvents:UIControlEventPrimaryActionTriggered];
    picker = [sg_sheet isKindOfClass:UIDocumentPickerViewController.class] ? (id)sg_sheet : nil;
    [picker.delegate documentPicker:picker didPickDocumentsAtURLs:@[[NSURL fileURLWithPath:@"/replacement.lrc"]]];
    sg_sheet = panel;
    check([itemIn(source.menu, @"Imported lyrics").subtitle isEqual:@"replacement.lrc"],
          @"the open panel updates the file before another provider answers");
    UIAction *pending = (id)itemIn(source.menu, @"Studio");
    check([SGHarnessOfferTrack isEqual:track] && (pending.attributes & UIMenuElementAttributesDisabled),
          @"sheet asks for live offers and pending sources are unavailable");
    SGHarnessOffer = YES;
    extern NSNotificationName const SGLyricsOffersDidChangeNotification;
    [NSNotificationCenter.defaultCenter postNotificationName:SGLyricsOffersDidChangeNotification object:track];
    UIAction *offer = (id)itemIn(source.menu, @"Studio");
    check(!offer.attributes && tap(offer) && [(UIAction *)itemIn(source.menu, @"Studio") state] == UIMenuElementStateOn,
          @"a live offer becomes selectable and displays its selection");
    UIView *(^row)(NSInteger) = ^UIView *(NSInteger i) { return [view valueForKey:@"shown"][@(i)]; };
    check(extrasWait(^BOOL { return [row(0).accessibilityLabel isEqual:@"Studio verse"]; }),
          @"switching away from the linked file displays the other provider");
    UIAction *file = (id)itemIn(source.menu, @"Imported lyrics");
    check([file.subtitle isEqual:@"replacement.lrc"] && !file.attributes && tap(file) &&
          [(UIAction *)itemIn(source.menu, @"Imported lyrics") state] == UIMenuElementStateOn &&
          extrasWait(^BOOL { return [row(0).accessibilityLabel isEqual:@"replacement.lrc"]; }),
          @"selecting Imported after switching providers renders the replacement, not the cached original");
    check(tap(itemIn(source.menu, @"Automatic")) && [(UIAction *)itemIn(source.menu, @"Automatic") state] == UIMenuElementStateOn,
          @"automatic source selection clears the pick");
    NSMutableArray *lines = [NSMutableArray array];
    for (NSInteger i = 0; i < 8; i++) [lines addObject:sungLine(i * 1000, @"Verse")];
    SGKaraokeKeepLines(track, lines);
    [NSNotificationCenter.defaultCenter postNotificationName:SGKaraokeLinesKeptNotification object:track];
    check(extrasWait(^BOOL { return row(4) && !view.hidden && !toolNamed(view, @"Retry"); }),
          @"incoming lyrics replace the recovery actions");
    check(CGRectGetMinY(row(2).frame) == 168 && row(4).alpha == 1, @"untouched viewport keeps the 28 percent anchor and full context");
    view.anchorTop = 90;
    [view layoutIfNeeded];
    check(CGRectGetMinY(row(2).frame) == 90, @"untouched player honors the host anchor");
    SGRLyricsLook look = SGRLyricsLookNow();
    look.anchor = SGRLyricsAnchorCenter;
    look.context = SGRLyricsContextCompact;
    SGRSetLyricsLook(look, nil);
    check(extrasWait(^BOOL {
        return row(4) && fabs(CGRectGetMidY(row(2).frame) - 300) < 2 && row(3).alpha == 1 && row(4).alpha < 1;
    }), @"center and one neighboring line apply live");
    look.anchor = SGRLyricsAnchorTop;
    look.context = SGRLyricsContextBalanced;
    SGRSetLyricsLook(look, nil);
    check(extrasWait(^BOOL {
        return CGRectGetMinY(row(2).frame) == 60 && row(5).alpha == 1 && row(6) && row(6).alpha < 1;
    }), @"top and three neighboring lines apply live");
    [toolNamed(sg_sheet.view, @"+100") sendActionsForControlEvents:UIControlEventPrimaryActionTriggered];
    check(extrasLabel(sg_sheet.view, @"+100 ms") && extrasWait(^BOOL {
        return (row(1).accessibilityTraits & UIAccessibilityTraitSelected) != 0;
    }), @"song offset moves the displayed line back immediately");
    [toolNamed(sg_sheet.view, @"Reset") sendActionsForControlEvents:UIControlEventPrimaryActionTriggered];
    check(!SGRLyricsSyncSummary(track) && extrasWait(^BOOL {
        return (row(2).accessibilityTraits & UIAccessibilityTraitSelected) != 0;
    }), @"reset restores the playback line");
    [view removeFromSuperview];
    SGKaraokeKeepLines(track, @[]);
    UIView *native = [UIView new];
    [root.view addSubview:native];
    SGRKaraokeView *page = [[SGRKaraokeView alloc] initWithFrame:view.frame];
    page.nativeLyricsFallback = YES;
    page.traitOverrides.displayScale = 2;
    [root.view addSubview:page];
    [page tick];
    check(page.hidden && native.alpha == 1, @"native full screen keeps its own lyrics when the keeper has none");
    [page removeFromSuperview];
    [native removeFromSuperview];
    sg_sheet = nil;
    SGHarnessPlayingTrack = nil;
    for (NSString *key in saved)
        if (saved[key] == NSNull.null) [defaults removeObjectForKey:key];
        else [defaults setObject:saved[key] forKey:key];
}
