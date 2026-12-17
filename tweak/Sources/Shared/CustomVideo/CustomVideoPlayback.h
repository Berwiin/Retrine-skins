#import <AVFoundation/AVFoundation.h>
#import "CustomVideoStore.h"
#import "Shared/Player/PlayerState.h"

@interface SGCustomVideoPlayback : NSObject <SGPlayerStateObserver>
@property (nonatomic, readonly) AVPlayer *player;
@property (nonatomic) BOOL fullscreen;
@property (nonatomic, copy) BOOL (^visible)(NSString *key);
@property (nonatomic, copy) void (^display)(AVPlayer *player, BOOL failed);
- (instancetype)initWithStore:(SGCustomVideoStore *)store;
- (void)refresh;
@end
