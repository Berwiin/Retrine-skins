#import <UIKit/UIKit.h>

@interface SGCustomVideo : NSObject
+ (instancetype)shared;
- (UIMenu *)menuFrom:(UIView *)anchor sheet:(UIViewController *)sheet;
- (void)useCover:(UIView *(^)(void))cover motionChanged:(void (^)(UIView *video))changed;
- (void)refresh;
- (BOOL)fullscreen;
@end

static inline SGCustomVideo *SGCustomVideos(void) {
    return [NSClassFromString(@"SGCustomVideo") shared];
}
