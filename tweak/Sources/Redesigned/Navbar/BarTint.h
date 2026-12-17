#import "Core/SGPrefs.h"
#import "Core/SGGlass.h"
#import "Core/SGLocalize.h"
#import "Settings/SGModPage.h"
#import "Redesigned/Kit/SGRAccent.h"
#import <objc/runtime.h>

#define SGRKeyTabTint @"spotifyglass.redesign.navbar.tintRGB"
#define SGRKeyMiniTint @"spotifyglass.redesign.nowPlayingBar.tintRGB"
#define SGRKeyMiniTintMode @"spotifyglass.redesign.nowPlayingBar.tintMode"

typedef NS_ENUM(NSInteger, SGRMiniTintMode) {
    SGRMiniTintDefault, SGRMiniTintArtwork, SGRMiniTintCustom
};

static inline NSInteger SGRMiniTintRGB(void) {
    return SGInt(SGRKeyMiniTint, SGRDefaultAccent);
}

static inline NSString *SGRBarTintTitle(void) {
    return SGL(@"settings.appearance.glass_tint.title", @"Glass tint");
}

// A stretched pixel keeps a picked brand green out of the accent hook on CALayer backgrounds.
static inline UIImage *SGRBarTintImage(UIColor *color) {
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
    format.scale = 1;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(1, 1) format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        CGContextSetFillColorWithColor(context.CGContext, color.CGColor);
        CGContextFillRect(context.CGContext, CGRectMake(0, 0, 1, 1));
    }];
}

static inline UIImageView *SGRBarTintSwatch(NSInteger rgb) {
    UIImageView *swatch = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, 20, 20)];
    swatch.image = SGRBarTintImage(SGColorRGB(rgb));
    swatch.clipsToBounds = YES;
    swatch.layer.cornerRadius = 5;
    swatch.layer.borderWidth = 1;
    swatch.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.3].CGColor;
    return swatch;
}

// Keep UIKit's platter effect intact: handing it a replacement changes its optics even after a reset.
static inline const void *SGRBarFilmKey(void) {
    return sel_registerName("sgr_barTintFilm");
}

static inline void SGRPlaceBarFilm(UIView *pane, UIColor *color, CGFloat radius, BOOL platter) {
    UIImageView *film = objc_getAssociatedObject(pane, SGRBarFilmKey());
    if (!color) {
        if (film) {
            [film removeFromSuperview];
            if ([pane isKindOfClass:UIVisualEffectView.class] && [pane conformsToProtocol:@protocol(SGAdaptiveGlass)]) {
                UIVisualEffectView *blur = (id)pane;
                blur.contentView.hidden = !blur.effect;
            }
            objc_setAssociatedObject(pane, SGRBarFilmKey(), nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return;
    }
    UIView *host = pane;
    if ([pane isKindOfClass:UIVisualEffectView.class]) {
        host = ((UIVisualEffectView *)pane).contentView;
        // The legacy blur hides its otherwise empty content when it switches to a solid fill.
        if ([pane conformsToProtocol:@protocol(SGAdaptiveGlass)]) host.hidden = NO;
    }
    if (!film) {
        film = [UIImageView new];
        film.clipsToBounds = YES;
        film.userInteractionEnabled = NO;
        film.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        film.layer.cornerCurve = kCACornerCurveContinuous;
        objc_setAssociatedObject(pane, SGRBarFilmKey(), film, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (film.superview != host) {
        if (platter) [host insertSubview:film atIndex:0];
        else [host addSubview:film];
    }
    if (!CGRectEqualToRect(film.frame, pane.bounds)) film.frame = pane.bounds;
    film.layer.cornerRadius = radius;
    if (![objc_getAssociatedObject(film, SGRBarFilmKey()) isEqual:color]) {
        film.image = SGRBarTintImage(color);
        objc_setAssociatedObject(film, SGRBarFilmKey(), color, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

static inline void SGRCopyBarFilm(UIView *pane, UIView *copy) {
    UIView *film = objc_getAssociatedObject(pane, SGRBarFilmKey());
    if (film) SGRPlaceBarFilm(copy, objc_getAssociatedObject(film, SGRBarFilmKey()), film.layer.cornerRadius, NO);
}

static inline UIColor *SGRBarFilmColor(UIColor *color) {
    if (!color) return nil;
    if (!UIAccessibilityIsReduceTransparencyEnabled()) return [color colorWithAlphaComponent:0.22];
    CGFloat r, g, b;
    [color getRed:&r green:&g blue:&b alpha:NULL];
    const CGFloat shade = 0.32;
    return [UIColor colorWithRed:r*shade green:g*shade blue:b*shade alpha:1];
}

static inline void SGRTintTabPane(UIView *pane, BOOL platter) {
    NSInteger rgb = SGInt(SGRKeyTabTint, -1);
    SGRPlaceBarFilm(pane, rgb < 0 ? nil : SGRBarFilmColor(SGColorRGB(rgb)), pane.bounds.size.height / 2, platter);
}
