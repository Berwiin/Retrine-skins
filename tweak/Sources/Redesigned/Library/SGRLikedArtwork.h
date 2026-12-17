#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static inline UIImage *SGRLikedArtwork(void) {
    static UIImage *image;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat defaultFormat];
        format.scale = 4;
        format.opaque = YES;
        UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(100, 100) format:format];
        image = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
            const CGFloat colors[] = {
                0.16, 0.67, 1.00, 1,
                0.25, 0.35, 0.94, 1,
                0.58, 0.20, 0.83, 1
            };
            CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
            CGGradientRef gradient = CGGradientCreateWithColorComponents(space, colors, NULL, 3);
            CGContextDrawLinearGradient(context.CGContext, gradient, CGPointZero, CGPointMake(100, 100), 0);
            CGGradientRelease(gradient);
            CGColorSpaceRelease(space);

            UIBezierPath *heart = [UIBezierPath bezierPath];
            [heart moveToPoint:CGPointMake(50, 75)];
            [heart addCurveToPoint:CGPointMake(22, 42) controlPoint1:CGPointMake(46, 73) controlPoint2:CGPointMake(22, 57)];
            [heart addCurveToPoint:CGPointMake(50, 34) controlPoint1:CGPointMake(22, 25) controlPoint2:CGPointMake(41, 21)];
            [heart addCurveToPoint:CGPointMake(78, 42) controlPoint1:CGPointMake(59, 21) controlPoint2:CGPointMake(78, 25)];
            [heart addCurveToPoint:CGPointMake(50, 75) controlPoint1:CGPointMake(78, 57) controlPoint2:CGPointMake(54, 73)];
            [UIColor.whiteColor setFill];
            [heart fill];
        }];
    });
    return image;
}

static inline void SGRPlaceLikedArtwork(UIView *owner, UIView *slot, CGRect frame, CGFloat radius) {
    static char key;
    CALayer *badge = objc_getAssociatedObject(owner, &key);
    if (!slot || CGRectIsEmpty(frame)) {
        [badge removeFromSuperlayer];
        return;
    }
    if (!badge) {
        badge = [CALayer layer];
        badge.contents = (__bridge id)SGRLikedArtwork().CGImage;
        badge.cornerCurve = kCACornerCurveContinuous;
        badge.masksToBounds = YES;
        objc_setAssociatedObject(owner, &key, badge, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (badge.superlayer != slot.layer) [slot.layer addSublayer:badge];
    badge.frame = frame;
    badge.cornerRadius = radius;
    [CATransaction commit];
}
