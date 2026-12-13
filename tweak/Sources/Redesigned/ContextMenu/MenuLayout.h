#import <Foundation/Foundation.h>

#define SGRKeyMenuIcons @"spotifyglass.redesign.menuIcons"
#define SGRKeyPlayerMenuLayout @"spotifyglass.redesign.playerMenuLayout"
#define SGRKeyPlayerMenuRows @"spotifyglass.redesign.player.menuRows"
#define SGRKeyPlayerMenuCatalog @"spotifyglass.redesign.player.menuCatalog"
#define SGRSpotifyIDPrefix @"spotify.id:"

typedef NSDictionary<NSString *, NSArray<NSString *> *> SGRMenuLayout;
SGRMenuLayout *SGRPlayerMenuLayout(void);
BOOL SGRPlayerMenuLayoutIsDefault(SGRMenuLayout *layout);
NSCountedSet *SGRPlayerMenuIdentifiers(void);
NSCountedSet *SGRStoredMenuIdentifiers(NSArray *groups, NSCountedSet *titles);
NSString *SGRSpotifyMenuKey(NSString *title, NSString *identifier, NSCountedSet *identifiers);
void SGRRecordPlayerMenuRows(NSArray *groups);
SGRMenuLayout *SGRPlayerMenuEditorLayout(NSMutableDictionary<NSString *, NSString *> *spotifyTitles);
BOOL SGRShowMenuIcons(void);
