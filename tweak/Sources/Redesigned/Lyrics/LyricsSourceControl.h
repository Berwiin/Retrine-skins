#import <UIKit/UIKit.h>

@interface SGRLyricsSourceControl : UIStackView
- (instancetype)initWithTrack:(NSString *)track;
+ (BOOL)missing:(NSString *)track;
+ (void)importForTrack:(NSString *)track;
@end

static inline Class SGRLyricsSourcesControlClass(void) {
    return NSClassFromString(@"SGRLyricsSourceControl");
}
