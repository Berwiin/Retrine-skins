#import "BarSwipe.h"
#import "Redesigned/Kit/SGRTokens.h"
#import "Shared/Haptics/Haptics.h"
#import "Shared/Player/SGLastTrack.h"
#import "Shared/Player/PlayerState.h"

static const CGFloat kPageMidpoint = 0.5;

@implementation SGRBarSwipe {
    __weak UIScrollView *_pager;
    __weak UIView *_artwork;
    CADisplayLink *_link;
    CGFloat _startX, _pageWidth;
    NSInteger _armed;
    BOOL _released, _blocked;
    NSString *_startURI;
    SPTPlayerTrack *_next, *_previous;
    UIView *_clip, *_outgoing;
    UIImageView *_forward, *_back;
    CALayer *_mask;
}

- (UIView *)preview { return _clip; }

- (void)reset {
    [_link invalidate];
    _link = nil;
    [_clip removeFromSuperview];
    if (_mask && _artwork.layer.mask == _mask) _artwork.layer.mask = nil;
    _clip = _outgoing = nil;
    _forward = _back = nil;
    _mask = nil;
    _previous = _next = nil;
    _startURI = nil;
    _released = _blocked = NO;
    _armed = 0;
}

- (void)followPager:(UIScrollView *)pager artwork:(UIView *)artwork {
    if (_pager != pager) {
        [self reset];
        [_pager.panGestureRecognizer removeTarget:self action:@selector(panned:)];
        _pager = pager;
        [pager.panGestureRecognizer addTarget:self action:@selector(panned:)];
    }
    if (_artwork != artwork) {
        [self reset];
        _artwork = artwork;
    }
}

- (UIImageView *)preview:(SPTPlayerTrack *)track {
    if (![track isKindOfClass:NSClassFromString(@"SPTPlayerTrack")]) return nil;
    SGShownTrack *shown = SGShownTrackUpcoming(track);
    if (!shown) return nil;
    UIImageView *picture = [[UIImageView alloc] initWithFrame:_clip.bounds];
    picture.contentMode = UIViewContentModeScaleAspectFill;
    picture.clipsToBounds = YES;
    [_clip addSubview:picture];
    __weak UIImageView *target = picture;
    SGShownTrackArtwork(shown, ^(UIImage *image) { target.image = image; });
    return picture;
}

- (void)drawProgress:(CGFloat)progress {
    UIView *art = _artwork;
    if (!art.window || CGRectIsEmpty(art.bounds)) return;
    if (!_clip) {
        if (art.layer.mask || progress == 0) return;
        _outgoing = [art snapshotViewAfterScreenUpdates:NO];
        if (!_outgoing) return;
        _clip = [[UIView alloc] initWithFrame:art.frame];
        _clip.userInteractionEnabled = NO;
        _clip.accessibilityElementsHidden = YES;
        _clip.clipsToBounds = YES;
        _clip.layer.cornerRadius = art.layer.cornerRadius;
        _clip.layer.cornerCurve = art.layer.cornerCurve;
        [_clip addSubview:_outgoing];
        [art.superview insertSubview:_clip aboveSubview:art];
        _mask = [CALayer layer];
        art.layer.mask = _mask;
    }
    if (progress > 0 && _next) {
        _forward = [self preview:_next];
        _next = nil;
    }
    if (progress < 0 && _previous) {
        _back = [self preview:_previous];
        _previous = nil;
    }
    _forward.hidden = progress <= 0;
    _back.hidden = progress >= 0;
    UIImageView *incoming = progress > 0 ? _forward : _back;
    BOOL fade = SGRReduceMotion();
    CGFloat amount = MIN(1, fabs(progress));
    CGFloat distance = fade ? 0 : _clip.bounds.size.width * (progress > 0 ? 1 : -1);
    _outgoing.frame = CGRectOffset(_clip.bounds, -distance * amount, 0);
    incoming.frame = CGRectOffset(_clip.bounds, distance * (1 - amount), 0);
    _outgoing.alpha = fade ? 1 - amount : 1;
    incoming.alpha = fade ? amount : 1;
}

// The native collection scrolls both title pages and ControlHaptics supplies its detent.
// Sample that same offset through deceleration, never a second pan or skip command.
- (void)sample:(CADisplayLink *)link {
    UIScrollView *pager = _pager;
    if (!pager.window || pager.bounds.size.width != _pageWidth) {
        [self reset];
        return;
    }
    CGFloat progress = (pager.contentOffset.x - _startX) / _pageWidth;
    NSInteger armed = fabs(progress) < kPageMidpoint ? 0 : progress > 0 ? 1 : -1;
    if (armed != _armed) {
        _armed = armed;
        SGPrepareFeedback(armed ? SGFeedbackSkip : SGFeedbackRelease);
    }
    if (_released && !pager.isDragging && !pager.isDecelerating) {
        NSString *uri = [SGPlayerState().track.URI description];
        BOOL changed = _startURI && uri && ![_startURI isEqualToString:uri];
        SGFeedback result = changed || armed ? SGFeedbackSkip : _blocked ? SGFeedbackEdge : SGFeedbackRelease;
        [self reset];
        SGPlayFeedback(result);
        return;
    }
    [self drawProgress:progress];
}

- (void)panned:(UIPanGestureRecognizer *)pan {
    UIScrollView *pager = _pager;
    if (pan != pager.panGestureRecognizer) return;
    if (pan.state == UIGestureRecognizerStateBegan) {
        [self reset];
        CGPoint velocity = [pan velocityInView:pager];
        if (fabs(velocity.x) <= fabs(velocity.y) || pager.bounds.size.width <= 0) return;
        _pageWidth = pager.bounds.size.width;
        _startX = round(pager.contentOffset.x / _pageWidth) * _pageWidth;
        SPTPlayerState *state = SGPlayerState();
        _startURI = [state.track.URI description];
        _next = state.future.firstObject;
        _previous = state.reverse.lastObject;
        if (pager.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft) {
            SPTPlayerTrack *swap = _next;
            _next = _previous;
            _previous = swap;
        }
        SGPrepareFeedback(SGFeedbackDetent);
        _link = [CADisplayLink displayLinkWithTarget:self selector:@selector(sample:)];
        [_link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    }
    if (!_link) return;
    if (pan.state == UIGestureRecognizerStateEnded) {
        CGFloat drag = -[pan translationInView:pager].x;
        UIEdgeInsets inset = pager.adjustedContentInset;
        _blocked = fabs(drag) >= _pageWidth * kPageMidpoint &&
            (drag > 0 ? _startX + _pageWidth >= pager.contentSize.width + inset.right : _startX <= -inset.left);
        _released = YES;
    } else if (pan.state == UIGestureRecognizerStateCancelled || pan.state == UIGestureRecognizerStateFailed) {
        [self reset];
        SGPlayFeedback(SGFeedbackRelease);
    } else [self sample:_link];
}
@end
