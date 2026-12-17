// The creator line of the playlist header (creatorIn in Redesigned/Playlist/PlaylistHeader.x): the name beside
// the facepile, whose own initial is a label of its own. This file includes the generated header source to reach
// the static function. Exits nonzero on the first failed check.
#import <UIKit/UIKit.h>
#import "../harness-wait.h"
#include "gen/PlaylistHeader.m"

@interface SGRCreatorFacepileView : UIView @end
@implementation SGRCreatorFacepileView @end

@interface _TtC35ListUXPlatform_FreeTierPlaylistImpl17FTPViewController : UIViewController @end
@implementation _TtC35ListUXPlatform_FreeTierPlaylistImpl17FTPViewController @end

static UILabel *label(NSString *text, UIView *parent) {
    UILabel *l = [UILabel new];
    l.text = text;
    [parent addSubview:l];
    return l;
}

// block > row > [facepile > initial, name]; the title label sits above the row, outside it.
static NSString *creatorWith(NSString *initial, NSString *name) {
    UIView *block = [UIView new], *row = [UIView new], *face = [SGRCreatorFacepileView new];
    [block addSubview:row];
    label(@"Title of the playlist", block);
    [row addSubview:face];
    if (initial) label(initial, face);
    if (name) label(name, row);
    return creatorIn(block);
}

static void expect(NSString *what, NSString *got, NSString *want) {
    if (got != want && ![got isEqualToString:want]) HARNESS_FAIL(@"%@: the creator reads %@, expected %@", what, got ?: @"nil", want ?: @"nil");
    NSLog(@"[harness] %@: creator %@", what, got ?: @"nil");
}

__attribute__((constructor(101))) static void sgr_creatorDefaults(void) {
    [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"spotifyglass.redesign"];
}

static UIImage *coverCopy(CGSize size) {
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
    format.scale = 3;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [UIColor.grayColor setFill];
        [context fillRect:(CGRect){CGPointZero, size}];
    }];
}

static void checkCollapsingCover(void) {
    SGRPlaylistHero *hero = [[SGRPlaylistHero alloc] initWithFrame:CGRectMake(0, 0, 390, 362)];
    CGRect rest = CGRectMake(0, 0, 238, 238);
    UIImageView *source = [[UIImageView alloc] initWithFrame:rest];
    [hero followCover:source];
    UIImage *original = coverCopy(rest.size);
    source.image = original;
    HARNESS_CHECK(hero.picture.image == original);
    UIViewController *page = [_TtC35ListUXPlatform_FreeTierPlaylistImpl17FTPViewController new];
    page.view = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 390, 844)];
    [page.view addSubview:hero];
    [page viewDidLayoutSubviews];
    [hero followCover:source];
    HARNESS_AWAIT(SGRPlaylistResolvedColor(hero) != nil);
    source.bounds = CGRectMake(0, 0, 204, 204);
    source.image = coverCopy(source.bounds.size);
    HARNESS_CHECK(hero.picture.image == original);
    source.bounds = CGRectMake(0, 0, 198, 593.0 / 3);
    source.image = coverCopy(source.bounds.size);
    [hero followCover:source];
    HARNESS_CHECK(hero.picture.image == original);
    source.bounds = rest;
    UIImage *edited = coverCopy(rest.size);
    source.image = edited;
    HARNESS_CHECK(hero.picture.image == edited);
    page.view.frame = CGRectMake(0, 0, 844, 390);
    source.bounds = CGRectMake(0, 0, 182, 182);
    UIImage *resized = coverCopy(source.bounds.size);
    source.image = resized;
    HARNESS_CHECK(hero.picture.image == resized);
}

int main(int argc, char *argv[]) {
    @autoreleasepool {
        checkCollapsingCover();
        expect(@"name with facepile initial", creatorWith(@"D", @"Darkk"), @"Darkk");
        expect(@"one letter name", creatorWith(@"X", @"X"), @"X");
        expect(@"one character name", creatorWith(@"林", @"林"), @"林");
        expect(@"facepile initial alone", creatorWith(@"D", nil), nil);
        expect(@"blank name", creatorWith(@"D", @"  "), nil);
        NSLog(@"[harness] PASS creator");
        fprintf(stderr, "[harness] PASS creator\n");
    }
    return 0;
}
