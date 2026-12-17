#import "SGGlassNotice.h"
#import "Core/SGGlass.h"
#import "Core/SGLocalize.h"

@implementation SGGlassNotice {
    UIVisualEffectView *_glass;
    UIStackView *_content;
    NSString *_symbol;
    BOOL _leaving;
}

+ (void)showIn:(UIWindow *)window title:(NSString *)title detail:(NSString *)detail symbol:(NSString *)symbol {
    if (!window) return;
    NSString *message = detail.length ? [NSString stringWithFormat:@"%@, %@", title, detail] : title;
    SGGlassNotice *notice;
    for (UIView *view in window.subviews) {
        if ([view isKindOfClass:self]) {
            notice = (SGGlassNotice *)view;
            break;
        }
    }
    if (notice) [NSObject cancelPreviousPerformRequestsWithTarget:notice selector:@selector(dismiss) object:nil];
    if (!notice || notice->_leaving || ![notice.accessibilityLabel isEqual:message] || ![notice->_symbol isEqual:symbol]) {
        [notice removeFromSuperview];
        notice = [self new];
        notice.accessibilityLabel = message;
        [notice presentIn:window title:title detail:detail symbol:symbol];
        UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, message);
    }
    NSTimeInterval readingTime = detail.length ? 2.5 : 4;
    [notice performSelector:@selector(dismiss) withObject:nil afterDelay:readingTime inModes:@[NSRunLoopCommonModes]];
}

- (void)presentIn:(UIWindow *)window title:(NSString *)title detail:(NSString *)detail symbol:(NSString *)symbol {
    self.userInteractionEnabled = NO;
    self.isAccessibilityElement = YES;
    self.accessibilityHint = SGL(@"settings.album.queue.notice.hint", @"Double-tap to dismiss.");
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.translatesAutoresizingMaskIntoConstraints = NO;
    [window addSubview:self];

    _glass = [[UIVisualEffectView alloc] initWithEffect:nil];
    _glass.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self addSubview:_glass];
    _symbol = [symbol copy];
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol]];
    icon.preferredSymbolConfiguration = [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightSemibold];
    icon.tintColor = UIColor.whiteColor;
    icon.contentMode = UIViewContentModeScaleAspectFit;

    BOOL contrast = self.traitCollection.accessibilityContrast == UIAccessibilityContrastHigh;
    UIStackView *words = [UIStackView new];
    words.axis = UILayoutConstraintAxisVertical;
    words.spacing = 2;
    UILabel *heading = [UILabel new];
    heading.text = title;
    heading.numberOfLines = 0;
    heading.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleSubheadline]
        scaledFontForFont:[UIFont systemFontOfSize:15 weight:UIFontWeightSemibold]];
    heading.textColor = UIColor.whiteColor;
    [words addArrangedSubview:heading];
    if (detail.length) {
        UILabel *caption = [UILabel new];
        caption.text = detail;
        caption.numberOfLines = 0;
        caption.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
        caption.textColor = [UIColor colorWithWhite:1 alpha:contrast ? 1 : 0.82];
        [words addArrangedSubview:caption];
    }
    _content = [[UIStackView alloc] initWithArrangedSubviews:@[icon, words]];
    _content.alignment = UIStackViewAlignmentCenter;
    _content.spacing = 11;
    _content.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_content];
    UILayoutGuide *safe = window.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [self.centerYAnchor constraintEqualToAnchor:safe.centerYAnchor],
        [self.widthAnchor constraintLessThanOrEqualToAnchor:safe.widthAnchor constant:-32],
        [self.widthAnchor constraintLessThanOrEqualToConstant:380],
        [self.heightAnchor constraintLessThanOrEqualToAnchor:safe.heightAnchor],
        [_content.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:20],
        [_content.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-20],
        [_content.topAnchor constraintEqualToAnchor:self.topAnchor constant:13],
        [_content.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-13],
        [icon.widthAnchor constraintEqualToConstant:24],
        [icon.heightAnchor constraintEqualToConstant:24],
    ]];
    [window layoutIfNeeded];
    UIVisualEffect *effect = nil;
    UIColor *fill = UIColor.clearColor;
    if (UIAccessibilityIsReduceTransparencyEnabled() || contrast) {
        fill = contrast ? UIColor.blackColor : [UIColor colorWithWhite:0.14 alpha:1];
    } else {
        effect = SGGlassEffect();
        // Keep white type readable even over light artwork.
        if ([effect respondsToSelector:@selector(setTintColor:)]) [(id)effect setTintColor:[UIColor colorWithWhite:0 alpha:0.48]];
    }
    _content.alpha = 0;
    [self animateShown:YES effect:effect fill:fill];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    _glass.frame = self.bounds;
    SGShapeGlass(_glass, 26, self.bounds.size.height <= 68);
}

- (void)animateShown:(BOOL)shown effect:(UIVisualEffect *)effect fill:(UIColor *)fill {
    BOOL still = UIAccessibilityIsReduceMotionEnabled();
    CGAffineTransform tucked = CGAffineTransformMakeScale(0.92, 0.92);
    if (shown && !still) self.transform = tucked;
    void (^changes)(void) = ^{
        self.transform = shown || still ? CGAffineTransformIdentity : tucked;
        self->_glass.effect = effect;
        self->_glass.backgroundColor = fill;
        self->_content.alpha = shown ? 1 : 0;
    };
    void (^finish)(BOOL) = ^(BOOL finished) {
        if (!shown) [self removeFromSuperview];
    };
    UIViewAnimationOptions options = UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction;
    if (still) {
        [UIView animateWithDuration:0.2 delay:0 options:options animations:changes completion:finish];
    } else {
        [UIView animateWithDuration:shown ? 0.42 : 0.28 delay:0 usingSpringWithDamping:0.86 initialSpringVelocity:0
                            options:options animations:changes completion:finish];
    }
}

- (void)dismiss {
    if (_leaving) return;
    _leaving = YES;
    [self animateShown:NO effect:nil fill:UIColor.clearColor];
}

- (BOOL)accessibilityActivate {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(dismiss) object:nil];
    [self dismiss];
    return YES;
}
@end
