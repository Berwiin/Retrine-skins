#import <UIKit/UIKit.h>

#define SGKeyLikedPullSearch @"spotifyglass.likedSongs.pullSearch"

@interface SGLikedSearch : NSObject
- (instancetype)initWithPage:(UIViewController *)page list:(UICollectionView *)list;
- (void)detach;
@end
