#import <Foundation/Foundation.h>

#define SGRKeyMenuIcons @"spotifyglass.redesign.menuIcons"
#define SGRKeyPlayerMenuLayout @"spotifyglass.redesign.playerMenuLayout"
#define SGRKeyPlayerMenuRows @"spotifyglass.redesign.player.menuRows"
#define SGRKeyPlayerMenuCatalog @"spotifyglass.redesign.player.menuCatalog"
#define SGRKeyAlbumMenuLayout @"spotifyglass.redesign.albumMenuLayout"
#define SGRKeyPlaylistMenuLayout @"spotifyglass.redesign.playlistMenuLayout"
#define SGRKeyAlbumMenuCatalog @"spotifyglass.redesign.album.menuCatalog"
#define SGRKeyPlaylistMenuCatalog @"spotifyglass.redesign.playlist.menuCatalog"
#define SGRSpotifyIDPrefix @"spotify.id:"
#define SGRMenuBulkTranslate @"bulkTranslate"

typedef NSDictionary<NSString *, NSArray<NSString *> *> SGRMenuLayout;
SGRMenuLayout *SGRMenuLayoutForKey(NSString *layoutKey);
BOOL SGRMenuLayoutIsDefault(NSString *layoutKey, SGRMenuLayout *layout);
BOOL SGRMenuLayoutValid(NSString *layoutKey, NSDictionary *layout);
NSCountedSet *SGRMenuIdentifiers(NSString *layoutKey);
NSCountedSet *SGRStoredMenuIdentifiers(NSArray *groups, NSCountedSet *titles);
NSString *SGRSpotifyMenuKey(NSString *layoutKey, NSString *title, NSString *identifier, NSCountedSet *identifiers);
void SGRRecordMenuRows(NSString *layoutKey, NSArray *groups);
SGRMenuLayout *SGRMenuEditorLayout(NSString *layoutKey, NSMutableDictionary<NSString *, NSString *> *spotifyTitles);
BOOL SGRShowMenuIcons(void);
