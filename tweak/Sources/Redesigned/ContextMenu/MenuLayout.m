#import "MenuLayout.h"
#import "Core/SGLocalize.h"

static NSString *const kTitlePrefix = @"spotify.title:";
static const NSUInteger kCatalogLimit = 128;

static NSString *trim(id value) {
    return [value isKindOfClass:NSString.class] ? [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] : nil;
}

static BOOL reserved(NSString *layoutKey, NSString *identifier) {
    return [layoutKey isEqual:SGRKeyPlayerMenuLayout] && identifier && [@[@"9", @"11", @"19", @"18", @"7"] containsObject:identifier];
}

static BOOL usableID(NSString *identifier) {
    return identifier.length && ![identifier isEqual:@"0"] && ![identifier isEqual:@"Components.UI.ContextMenuRow"];
}

static BOOL spotifyKey(NSString *layoutKey, NSString *key) {
    BOOL byID = [key hasPrefix:SGRSpotifyIDPrefix];
    if (!byID && ![key hasPrefix:kTitlePrefix]) return NO;
    NSString *suffix = [key substringFromIndex:byID ? SGRSpotifyIDPrefix.length : kTitlePrefix.length];
    return suffix.length && [suffix isEqual:trim(suffix)] && (!byID || (usableID(suffix) && !reserved(layoutKey, suffix)));
}

static NSCountedSet *sharedIdentifiers(NSArray *catalog) {
    NSCountedSet *counts = [NSCountedSet new];
    for (NSDictionary *entry in catalog) {
        NSString *shared = trim(entry[@"sharedID"]);
        if (shared.length && ![counts containsObject:shared]) [counts addObject:shared];
    }
    return counts;
}

static NSCountedSet *storedIdentifiers(NSArray *groups, NSArray *catalog, NSCountedSet *titles) {
    NSCountedSet *counts = sharedIdentifiers(catalog);
    for (NSArray *group in groups) {
        if (![group isKindOfClass:NSArray.class]) continue;
        for (NSDictionary *row in group) {
            if (![row isKindOfClass:NSDictionary.class] || !trim(row[@"title"]).length) continue;
            [titles addObject:trim(row[@"title"])];
            NSString *identifier = trim(row[@"identifier"]);
            if (identifier.length) [counts addObject:identifier];
        }
    }
    return counts;
}

NSString *SGRSpotifyMenuKey(NSString *layoutKey, NSString *title, NSString *identifier, NSCountedSet *identifiers) {
    title = trim(title);
    identifier = trim(identifier);
    if (!title.length || reserved(layoutKey, identifier)) return nil;
    if (usableID(identifier) && [identifiers countForObject:identifier] == 1)
        return [SGRSpotifyIDPrefix stringByAppendingString:identifier];
    return [kTitlePrefix stringByAppendingString:title];
}

static NSArray *mergeRows(NSString *layoutKey, NSArray *catalog, NSArray *groups, NSMutableDictionary *replacements) {
    NSMutableArray *incoming = [NSMutableArray array];
    NSCountedSet *counts = storedIdentifiers(groups, catalog, nil);
    for (NSArray *group in groups) {
        if (![group isKindOfClass:NSArray.class]) continue;
        for (NSDictionary *row in group) {
            if (![row isKindOfClass:NSDictionary.class]) continue;
            NSString *key = SGRSpotifyMenuKey(layoutKey, row[@"title"], row[@"identifier"], counts);
            if (!key) continue;
            NSString *identifier = trim(row[@"identifier"]);
            NSString *title = trim(row[@"title"]);
            if (usableID(identifier) && [counts countForObject:identifier] > 1)
                [incoming addObject:@{@"key": key, @"title": title, @"sharedID": identifier}];
            else [incoming addObject:@{@"key": key, @"title": title}];
        }
    }
    NSSet *incomingKeys = [NSSet setWithArray:[incoming valueForKey:@"key"]];
    NSMutableArray *entries = [catalog mutableCopy];
    NSMutableArray *keys = [[catalog valueForKey:@"key"] mutableCopy];
    for (NSDictionary *entry in incoming) {
        NSString *key = entry[@"key"];
        NSUInteger index = [keys indexOfObject:key];
        if (index == NSNotFound) {
            index = [entries indexOfObjectPassingTest:^BOOL(NSDictionary *old, NSUInteger idx, BOOL *stop) {
                return ![incomingKeys containsObject:old[@"key"]] && [trim(old[@"title"]) isEqual:entry[@"title"]];
            }];
            if (index == NSNotFound) {
                [keys addObject:key];
                [entries addObject:entry];
                continue;
            }
            replacements[keys[index]] = key;
            keys[index] = key;
        }
        entries[index] = entry;
    }
    if (entries.count > kCatalogLimit) [entries removeObjectsInRange:NSMakeRange(0, entries.count - kCatalogLimit)];
    return entries;
}

static NSString *catalogKey(NSString *layoutKey) {
    if ([layoutKey isEqual:SGRKeyAlbumMenuLayout]) return SGRKeyAlbumMenuCatalog;
    if ([layoutKey isEqual:SGRKeyPlaylistMenuLayout]) return SGRKeyPlaylistMenuCatalog;
    return SGRKeyPlayerMenuCatalog;
}

static NSArray *menuCatalog(NSString *layoutKey) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSArray *stored = [defaults arrayForKey:catalogKey(layoutKey)];
    if (!stored && [layoutKey isEqual:SGRKeyPlayerMenuLayout])
        return mergeRows(layoutKey, @[], [defaults arrayForKey:SGRKeyPlayerMenuRows @".track"], nil);
    NSMutableArray *valid = [NSMutableArray array];
    for (NSDictionary *entry in stored) {
        if ([entry isKindOfClass:NSDictionary.class] && [entry[@"key"] isKindOfClass:NSString.class]
            && spotifyKey(layoutKey, entry[@"key"]) && trim(entry[@"title"]).length) [valid addObject:entry];
    }
    return valid;
}

NSCountedSet *SGRMenuIdentifiers(NSString *layoutKey) {
    return sharedIdentifiers(menuCatalog(layoutKey));
}

NSCountedSet *SGRStoredMenuIdentifiers(NSArray *groups, NSCountedSet *titles) {
    return storedIdentifiers(groups, menuCatalog(SGRKeyPlayerMenuLayout), titles);
}

void SGRRecordMenuRows(NSString *layoutKey, NSArray *groups) {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSMutableDictionary *replacements = [NSMutableDictionary dictionary];
    NSArray *catalog = mergeRows(layoutKey, menuCatalog(layoutKey), groups, replacements);
    if (replacements.count) {
        NSDictionary *saved = [defaults dictionaryForKey:layoutKey];
        NSMutableDictionary *layout = [saved mutableCopy];
        NSMutableSet *placed = [NSMutableSet set];
        for (NSString *section in @[@"main", @"more"]) {
            if ([saved[section] isKindOfClass:NSArray.class]) [placed addObjectsFromArray:saved[section]];
        }
        for (NSString *section in @[@"main", @"more"]) {
            if (![saved[section] isKindOfClass:NSArray.class]) continue;
            NSMutableArray *items = [saved[section] mutableCopy];
            for (NSUInteger i = 0; i < items.count; i++) {
                NSString *key = replacements[items[i]];
                if (key && ![placed containsObject:key]) items[i] = key;
            }
            layout[section] = items;
        }
        if (saved && ![layout isEqual:saved]) [defaults setObject:layout forKey:layoutKey];
    }
    if (![catalog isEqual:[defaults arrayForKey:catalogKey(layoutKey)]])
        [defaults setObject:catalog forKey:catalogKey(layoutKey)];
}

static NSArray *defaultOrder(NSString *layoutKey) {
    if (![layoutKey isEqual:SGRKeyPlayerMenuLayout]) return @[@"spotify", SGRMenuBulkTranslate];
    return @[@"save", @"hide", @"chapters", @"spotify", @"sound", @"audioEffects", @"songCard", @"blockSong",
             @"lyricsPiP", @"queue", @"lyricsSearch", @"lyricsStyle", @"background", @"lyricsSource"];
}

static SGRMenuLayout *normalizedLayout(NSString *layoutKey, NSDictionary *stored) {
    NSMutableArray *missing = [defaultOrder(layoutKey) mutableCopy];
    NSMutableSet *placed = [NSMutableSet set];
    NSMutableDictionary *layout = [NSMutableDictionary dictionary];
    for (NSString *section in @[@"main", @"more"]) {
        NSMutableArray *items = [NSMutableArray array];
        NSArray *saved = stored[section];
        if ([saved isKindOfClass:NSArray.class]) {
            for (id item in saved) {
                if (![item isKindOfClass:NSString.class] || [placed containsObject:item]) continue;
                if (![missing containsObject:item] && !spotifyKey(layoutKey, item)) continue;
                [placed addObject:item];
                [items addObject:item];
                [missing removeObject:item];
            }
        }
        layout[section] = items;
    }
    [layout[@"main"] addObjectsFromArray:missing];
    return layout;
}

SGRMenuLayout *SGRMenuLayoutForKey(NSString *layoutKey) {
    return normalizedLayout(layoutKey, [NSUserDefaults.standardUserDefaults dictionaryForKey:layoutKey]);
}

BOOL SGRMenuLayoutValid(NSString *layoutKey, NSDictionary *layout) {
    SGRMenuLayout *normalized = normalizedLayout(layoutKey, layout);
    if ([normalized isEqual:layout]) return YES;
    // Older page backups can lack only the new built-in. Keep rejecting duplicate or missing Spotify slots.
    if ([layoutKey isEqual:SGRKeyPlayerMenuLayout] || ![normalized[@"main"].lastObject isEqual:SGRMenuBulkTranslate]) return NO;
    NSMutableArray *legacy = [normalized[@"main"] mutableCopy];
    [legacy removeLastObject];
    return [layout isEqual:@{@"main":legacy, @"more":normalized[@"more"]}];
}

BOOL SGRMenuLayoutIsDefault(NSString *layoutKey, SGRMenuLayout *layout) {
    return !layout[@"more"].count && [layout[@"main"] isEqualToArray:defaultOrder(layoutKey)];
}

SGRMenuLayout *SGRMenuEditorLayout(NSString *layoutKey, NSMutableDictionary<NSString *, NSString *> *spotifyTitles) {
    SGRMenuLayout *layout = SGRMenuLayoutForKey(layoutKey);
    NSString *section = [layout[@"more"] containsObject:@"spotify"] ? @"more" : @"main";
    NSMutableArray *items = [layout[section] mutableCopy];
    NSUInteger index = [items indexOfObject:@"spotify"];
    for (NSDictionary *entry in menuCatalog(layoutKey)) {
        NSString *key = entry[@"key"];
        if (!spotifyTitles[key] && ![layout[@"main"] containsObject:key] && ![layout[@"more"] containsObject:key])
            [items insertObject:key atIndex:index++];
        spotifyTitles[key] = entry[@"title"];
    }
    for (NSArray *saved in layout.allValues) {
        for (NSString *key in saved) {
            if (spotifyTitles[key]) continue;
            if ([key hasPrefix:kTitlePrefix]) spotifyTitles[key] = [key substringFromIndex:kTitlePrefix.length];
            if ([key hasPrefix:SGRSpotifyIDPrefix])
                spotifyTitles[key] = [NSString stringWithFormat:SGL(@"menu.spotify_item_fallback", @"Spotify option (%@)"),
                    [key substringFromIndex:SGRSpotifyIDPrefix.length]];
        }
    }
    NSMutableDictionary *editor = [layout mutableCopy];
    editor[section] = items;
    return editor;
}

BOOL SGRShowMenuIcons(void) {
    id value = [NSUserDefaults.standardUserDefaults objectForKey:SGRKeyMenuIcons];
    return ![value respondsToSelector:@selector(boolValue)] || [value boolValue];
}
