#import "PlayerMenuSettings.h"
#import "MenuLayout.h"
#import "Core/SGLocalize.h"
#import "Settings/SGPage.h"
#import "Settings/SGPageStyle.h"

@interface SGRMenuPage : SGPage
@property (nonatomic, copy) NSString *layoutKey;
@end

@implementation SGRMenuPage {
    NSArray<NSMutableArray<NSString *> *> *_sections;
    NSDictionary<NSString *, NSString *> *_titles;
    NSDictionary<NSString *, NSString *> *_spotifyTitles;
}

- (void)loadLayout {
    NSMutableDictionary *titles = [NSMutableDictionary dictionary];
    SGRMenuLayout *layout = SGRMenuEditorLayout(self.layoutKey, titles);
    _spotifyTitles = titles;
    _sections = @[[layout[@"main"] mutableCopy], [layout[@"more"] mutableCopy]];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:SGL(@"menu.reset", @"Reset to default")
        style:UIBarButtonItemStylePlain target:self action:@selector(reset)];
    self.tableView.allowsSelectionDuringEditing = YES;
    _titles = @{
        @"save": SGL(@"player.menu.add.save", @"Save to Your Library"),
        @"hide": SGL(@"menu.hide", @"Hide song"),
        @"chapters": SGL(@"menu.chapters", @"Chapters"),
        @"spotify": SGL(@"menu.spotify", @"Spotify options"),
        SGRMenuBulkTranslate: SGL(@"bulk.title", @"Translate Lyrics in Bulk"),
        @"sound": SGL(@"settings.player.sound_menu", @"Speed, Pitch & Reverb"),
        @"audioEffects": SGL(@"settings.main.audio_effects.title", @"Audio effects"),
        @"songCard": SGL(@"settings.player.song_card.menu", @"Share Song Card"),
        @"blockSong": SGL(@"settings.songblock.block", @"Block This Song"),
        @"lyricsPiP": SGL(@"menu.lyrics_pip", @"Lyrics Picture in Picture"),
        @"queue": SGL(@"settings.player.queue.menu", @"Playing Next"),
        @"lyricsSearch": SGL(@"settings.lyricstools.player.search", @"Search Lyrics"),
        @"lyricsStyle": SGL(@"settings.lyricsstyle.menu", @"Lyrics Style"),
        @"background": SGL(@"settings.player.background.a11y", @"Background"),
        @"lyricsSource": SGL(@"settings.lyricssources.pick.menu", @"Lyrics Source")
    };
    [self loadLayout];
    [self setEditing:YES animated:NO];
    [self.tableView reloadData];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    SGInsetForBars(self.tableView);
}

- (void)reset {
    [NSUserDefaults.standardUserDefaults removeObjectForKey:self.layoutKey];
    [self loadLayout];
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)table { return _sections.count; }

- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return _sections[section].count; }

- (UIView *)tableView:(UITableView *)table viewForHeaderInSection:(NSInteger)section {
    return SGSectionHeader(table, section ? SGL(@"menu.more", @"More") : SGL(@"menu.main", @"Main menu"));
}

- (CGFloat)tableView:(UITableView *)table heightForHeaderInSection:(NSInteger)section { return SGSectionHeaderHeight(); }

- (NSString *)tableView:(UITableView *)table titleForFooterInSection:(NSInteger)section {
    if (!section) return SGL(@"menu.edit_hint", @"Tap an item to move it between menus. Drag the handle to change its order.");
    if (_spotifyTitles.count) return nil;
    if ([self.layoutKey isEqual:SGRKeyAlbumMenuLayout])
        return SGL(@"menu.album_discover_hint", @"Open the ⋯ menu on an album to list its Spotify options here.");
    if ([self.layoutKey isEqual:SGRKeyPlaylistMenuLayout])
        return SGL(@"menu.playlist_discover_hint", @"Open the ⋯ menu on a playlist to list its Spotify options here.");
    return SGL(@"menu.spotify_discover_hint", @"Open the ⋯ menu on a song once to list individual Spotify options here.");
}

- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = SGDequeueCell(table, @"menuItem");
    NSString *key = _sections[path.section][path.row];
    NSString *title = _spotifyTitles[key] ?: _titles[key];
    if (_spotifyTitles.count && [key isEqual:@"spotify"]) title = SGL(@"menu.spotify_other", @"Other Spotify options");
    SGFillCell(cell, title, nil, nil, path.section ? @"plus.circle" : @"minus.circle");
    cell.showsReorderControl = YES;
    cell.accessibilityTraits |= UIAccessibilityTraitButton;
    return cell;
}

- (UITableViewCellEditingStyle)tableView:(UITableView *)table editingStyleForRowAtIndexPath:(NSIndexPath *)path {
    return UITableViewCellEditingStyleNone;
}

- (BOOL)tableView:(UITableView *)table shouldIndentWhileEditingRowAtIndexPath:(NSIndexPath *)path { return NO; }

- (void)moveItem:(NSIndexPath *)from to:(NSIndexPath *)to {
    NSString *item = _sections[from.section][from.row];
    [_sections[from.section] removeObjectAtIndex:from.row];
    [_sections[to.section] insertObject:item atIndex:to.row];
    [NSUserDefaults.standardUserDefaults setObject:@{@"main": _sections[0], @"more": _sections[1]} forKey:self.layoutKey];
}

- (void)tableView:(UITableView *)table moveRowAtIndexPath:(NSIndexPath *)from toIndexPath:(NSIndexPath *)to {
    [self moveItem:from to:to];
    if (from.section != to.section) dispatch_async(dispatch_get_main_queue(), ^{ [table reloadData]; });
}

- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    NSInteger section = 1 - path.section;
    NSIndexPath *to = [NSIndexPath indexPathForRow:_sections[section].count inSection:section];
    [table deselectRowAtIndexPath:path animated:NO];
    [self moveItem:path to:to];
    [table reloadData];
    [table scrollToRowAtIndexPath:to atScrollPosition:UITableViewScrollPositionNone animated:YES];
}
@end

UIViewController *SGRMenuSettingsPage(NSString *layoutKey, NSString *title) {
    SGRMenuPage *page = [[SGRMenuPage alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.layoutKey = layoutKey;
    page.title = title;
    return page;
}
