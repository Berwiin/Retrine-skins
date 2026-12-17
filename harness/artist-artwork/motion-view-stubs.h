// The catalog and still-photo checks do not attach a playing header to a window.
#import "../album/motion-player-double.h"
void SGRObserveVisibility(UIView *view, dispatch_block_t changed) {}
void (^ArtistPosterReply)(UIImage *);
void SGMotionPoster(NSURL *file, void (^done)(UIImage *)) { ArtistPosterReply = done; }
