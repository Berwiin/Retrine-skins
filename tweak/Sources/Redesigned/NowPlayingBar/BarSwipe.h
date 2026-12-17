#import <UIKit/UIKit.h>

@interface SGRBarSwipe : NSObject
@property(nonatomic, readonly) UIView *preview;
- (void)followPager:(UIScrollView *)pager artwork:(UIView *)artwork;
- (void)reset;
@end
