#import "BarSwipe.h"
#import "Shared/AnimatedArtwork/SGAlbumCovers.h"
#import "Shared/SGMediaClock.h"
#import "Redesigned/Kit/SGRTokens.h"
#import "Redesigned/Player/PlayerTrackMotion.h"
#import "Shared/Haptics/Haptics.h"
#import "Shared/Player/SGLastTrack.h"
#import "Shared/Player/PlayerState.h"

static const CGFloat kPageMidpoint = 0.5;
// A rejected skip or a local file may never supply a tagged image.
static const NSTimeInterval kSwipeHandoffSeconds = 3;

static BOOL singleNativeCover(UIView *view, UIImageView **host) {
    if (view.hidden || view.alpha <= 0 || [view conformsToProtocol:@protocol(SGAlbumCoverPresentation)]) return YES;
    if ([view isKindOfClass:UIImageView.class]) {
        if (*host) return NO;
        *host = (UIImageView *)view;
    }
    for (UIView *child in view.subviews) if (!singleNativeCover(child, host)) return NO;
    return YES;
}

@implementation SGRBarSwipe {
    __weak UIScrollView *_pager;
    __weak UIView *_artwork;
    CADisplayLink *_link;
    CGFloat _startX, _pageWidth;
    NSInteger _armed;
    BOOL _released, _blocked;
    CFTimeInterval _settlingSince, _settleDuration, _handoffDeadline;
    CGFloat _progress, _target;
    NSString *_startURI, *_playingURI, *_destinationURI, *_carriedURI;
    SPTPlayerTrack *_current, *_next, *_previous;
    UIView *_clip, *_outgoing;
    UIImageView *_forward, *_back;
    UIView *_textClip, *_outgoingText, *_forwardText, *_backText;
    CALayer *_mask, *_textMask;
    NSUInteger _generation;
}

- (UIView *)preview { return _clip; }
- (UIView *)metadataPreview { return _textClip; }

- (void)clearGesture {
    ++_generation;
    _destinationURI = nil;
    _handoffDeadline = 0;
    _released = _blocked = NO;
    _settlingSince = 0;
    _progress = _target = 0;
    _armed = 0;
}

- (void)stopFollowing {
    [_link invalidate];
    _link = nil;
    _current = _previous = _next = nil;
}

- (void)releaseMetadata {
    [_textClip removeFromSuperview];
    if (_textMask && _pager.layer.mask == _textMask) _pager.layer.mask = nil;
    _textClip = _outgoingText = _forwardText = _backText = nil;
    _textMask = nil;
}

- (void)reset {
    [self clearGesture];
    SGRTrackMotion(nil, nil);
    [self stopFollowing];
    [self releaseMetadata];
    [_clip removeFromSuperview];
    if (_mask && _artwork.layer.mask == _mask) _artwork.layer.mask = nil;
    _clip = _outgoing = nil;
    _forward = _back = nil;
    _mask = nil;
    _startURI = _carriedURI = nil;
}

- (void)followPager:(UIScrollView *)pager artwork:(UIView *)artwork {
    if (_pager != pager) {
        [self reset];
        [_pager.panGestureRecognizer removeTarget:self action:@selector(panned:)];
        _pager = pager;
        _playingURI = [SGPlayerState().track.URI description];
        [pager.panGestureRecognizer addTarget:self action:@selector(panned:)];
    }
    if (_artwork != artwork) {
        [self reset];
        _artwork = artwork;
    }
    [self refreshArtwork];
}

- (void)trackChanged:(SPTPlayerTrack *)track visible:(BOOL)visible {
    NSString *uri = [track.URI description];
    if (_destinationURI) {
        if (visible) [self refreshArtwork];
        else [self reset];
        return;
    }
    if ([_playingURI isEqual:uri]) return;
    BOOL changed = _playingURI && uri;
    _playingURI = uri;
    if (_link && visible && uri && (_released || _settlingSince || _carriedURI || [_startURI isEqual:uri] ||
                                    [[_next.URI description] isEqual:uri] || [[_previous.URI description] isEqual:uri])) return;
    [self reset];
    if (!changed || !visible || !_pager.window || _pager.dragging || _pager.decelerating) return;
    if (@available(iOS 17.4, *)) if (_pager.scrollAnimating) return;
    SGRTrackMotion(_artwork, _pager);
}

- (void)load:(SPTPlayerTrack *)track into:(UIImageView *)picture {
    SGShownTrack *shown = SGShownTrackUpcoming(track);
    if (!shown) return;
    __weak UIImageView *target = picture;
    NSUInteger generation = _generation;
    SGShownTrackArtwork(shown, ^(UIImage *image) {
        if (generation == self->_generation && image) target.image = image;
    });
}

- (UIImageView *)preview:(SPTPlayerTrack *)track {
    UIImageView *picture = [[UIImageView alloc] initWithFrame:_clip.bounds];
    picture.contentMode = UIViewContentModeScaleAspectFill;
    picture.clipsToBounds = YES;
    [_clip addSubview:picture];
    [self load:track into:picture];
    return picture;
}

- (void)followFrames {
    if (_link) return;
    _link = [CADisplayLink displayLinkWithTarget:self selector:@selector(sample:)];
    [_link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}

- (void)refreshArtwork {
    if (!_destinationURI) return;
    if (!_artwork.window || !_pager.window || !_clip.window) {
        [self reset];
        return;
    }
    SPTPlayerTrack *track = SGPlayerState().track;
    NSString *uri = [track.URI description];
    _playingURI = uri;
    if (!uri || ([_startURI isEqual:uri] && ![_destinationURI isEqual:uri])) {
        if (SG_MEDIA_CLOCK() >= _handoffDeadline) [self reset];
        return;
    }
    _startURI = nil;
    BOOL superseded = ![_destinationURI isEqual:uri];
    if (superseded) {
        ++_generation;
        _destinationURI = uri;
        _handoffDeadline = SG_MEDIA_CLOCK() + kSwipeHandoffSeconds;
    }
    UIImageView *host = nil;
    BOOL unique = singleNativeCover(_artwork, &host);
    SGRBarCoverOwnership ownership = !unique ? SGRBarCoverMismatch :
        host ? [self ownershipOf:host forTrack:track] : SGRBarCoverUntagged;
    if (ownership == SGRBarCoverOwned) {
        [self reset];
        return;
    }
    if (superseded) {
        [self load:track into:(UIImageView *)_outgoing];
        [self followFrames];
    }
    if (SG_MEDIA_CLOCK() < _handoffDeadline) return;
    // A stale tagged bitmap cannot be revealed on a timer. Keep only the still, rechecking on reports and layout.
    if (ownership == SGRBarCoverMismatch) [self stopFollowing];
    else [self reset];
}

static void drawPair(UIView *clip, UIView *outgoing, UIView *incoming, CGFloat progress, BOOL fade) {
    CGFloat amount = MIN(1, fabs(progress));
    CGFloat distance = fade ? 0 : clip.bounds.size.width * (progress > 0 ? 1 : -1);
    outgoing.frame = CGRectOffset(clip.bounds, -distance * amount, 0);
    incoming.frame = CGRectOffset(clip.bounds, distance * (1 - amount), 0);
    outgoing.alpha = fade ? 1 - amount : 1;
    incoming.alpha = fade ? amount : 1;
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
    if (!_pager.layer.mask && !_textClip) {
        _outgoingText = SGRBarPreviewText(_current, _pager, _startX);
        if (_outgoingText) {
            _textClip = [[UIView alloc] initWithFrame:_pager.frame];
            _textClip.clipsToBounds = YES;
            _textClip.userInteractionEnabled = NO;
            _textClip.accessibilityElementsHidden = YES;
            [_textClip addSubview:_outgoingText];
            [_pager.superview insertSubview:_textClip aboveSubview:_pager];
            _textMask = [CALayer layer];
            _pager.layer.mask = _textMask;
        }
    }
    if (progress > 0 && _next && !_forward) _forward = [self preview:_next];
    if (progress < 0 && _previous && !_back) _back = [self preview:_previous];
    if (progress > 0 && _textClip && !_forwardText) {
        _forwardText = SGRBarPreviewText(_next, _pager, _startX + _pageWidth);
        if (_forwardText) [_textClip addSubview:_forwardText];
    }
    if (progress < 0 && _textClip && !_backText) {
        _backText = SGRBarPreviewText(_previous, _pager, _startX - _pageWidth);
        if (_backText) [_textClip addSubview:_backText];
    }
    _forwardText.hidden = _forward.hidden = progress <= 0;
    _backText.hidden = _back.hidden = progress >= 0;
    BOOL fade = SGRReduceMotion();
    drawPair(_clip, _outgoing, progress > 0 ? _forward : _back, progress, fade);
    drawPair(_textClip, _outgoingText, progress > 0 ? _forwardText : _backText, progress, fade);
}

- (void)finishSettle {
    _settlingSince = 0;
    SPTPlayerTrack *destination = _target > 0 ? _next : _previous;
    _destinationURI = _target ? [destination.URI description] : _carriedURI;
    if (!_clip || !_destinationURI) {
        [self reset];
        return;
    }
    [self drawProgress:_target];
    [self releaseMetadata];
    // Keep the cover on screen as the next drag's starting point, not the stale native bitmap underneath it.
    if (_target != 0) {
        _outgoing = _target > 0 ? _forward : _back;
    }
    _carriedURI = nil;
    for (UIView *view in _clip.subviews) if (view != _outgoing) [view removeFromSuperview];
    _forward = _back = nil;
    _handoffDeadline = SG_MEDIA_CLOCK() + kSwipeHandoffSeconds;
    [self refreshArtwork];
}

- (void)settle:(CGFloat)target feedback:(SGFeedback)feedback {
    SGPlayFeedback(feedback);
    _target = target;
    if (!_clip || _progress == target || SGRReduceMotion()) {
        [self finishSettle];
        return;
    }
    _settleDuration = SGRMotionToken(SGRMotionFade, SGRCurrentMotion()).duration * fabs(_target - _progress);
    _settlingSince = SG_MEDIA_CLOCK();
}

- (BOOL)atEdgeForDrag:(CGFloat)drag {
    UIEdgeInsets inset = _pager.adjustedContentInset;
    return drag > 0 ? _startX + _pageWidth >= _pager.contentSize.width + inset.right : _startX <= -inset.left;
}

// The native pager owns the detent and the skip. Follow its offset through deceleration.
- (void)sample:(CADisplayLink *)link {
    UIScrollView *pager = _pager;
    if (link != _link) return;
    if (!pager.window || !_artwork.window || pager.bounds.size.width != _pageWidth) {
        [self reset];
        return;
    }
    if (_destinationURI) {
        [self refreshArtwork];
        return;
    }
    if (_settlingSince) {
        CGFloat remaining = 1 - (SG_MEDIA_CLOCK() - _settlingSince) / _settleDuration;
        if (remaining <= 0) [self finishSettle];
        else [self drawProgress:_target + (_progress - _target) * remaining * remaining * remaining];
        return;
    }
    CGFloat progress = (pager.contentOffset.x - _startX) / _pageWidth;
    CGFloat drag = -[pager.panGestureRecognizer translationInView:pager].x / _pageWidth;
    BOOL edge = [self atEdgeForDrag:drag];
    if (edge && !progress && !_released) progress = drag / (1 + fabs(drag) / kPageMidpoint);
    NSInteger armed = fabs(progress) < kPageMidpoint ? 0 : progress > 0 ? 1 : -1;
    if (armed != _armed) {
        _armed = armed;
        SGPrepareFeedback(armed ? SGFeedbackSkip : SGFeedbackRelease);
    }
    if (_released && !pager.isDragging && !pager.isDecelerating) {
        NSString *uri = [SGPlayerState().track.URI description];
        BOOL changed = _startURI && uri && ![_startURI isEqualToString:uri];
        BOOL committed = changed || (armed && !_blocked);
        CGFloat target = committed ? (armed ?: (drag > 0 ? 1 : -1)) : 0;
        [self settle:target feedback:committed ? SGFeedbackSkip : _blocked ? SGFeedbackEdge : SGFeedbackRelease];
        return;
    }
    _progress = MAX(-1, MIN(1, progress));
    [self drawProgress:_progress];
}

- (void)panned:(UIPanGestureRecognizer *)pan {
    UIScrollView *pager = _pager;
    if (pan != pager.panGestureRecognizer) return;
    if (pan.state == UIGestureRecognizerStateBegan) {
        CGPoint velocity = [pan velocityInView:pager];
        if (fabs(velocity.x) <= fabs(velocity.y) || pager.bounds.size.width <= 0) return;
        if (_settlingSince) [self finishSettle];
        if (_destinationURI) {
            _carriedURI = _destinationURI;
            [self clearGesture];
        } else {
            [self reset];
        }
        _pageWidth = pager.bounds.size.width;
        _startX = round(pager.contentOffset.x / _pageWidth) * _pageWidth;
        SPTPlayerState *state = SGPlayerState();
        _startURI = _playingURI = [state.track.URI description];
        _current = state.track;
        Class track = NSClassFromString(@"SPTPlayerTrack");
        _next = [state.future.firstObject isKindOfClass:track] ? state.future.firstObject : nil;
        _previous = [state.reverse.lastObject isKindOfClass:track] ? state.reverse.lastObject : nil;
        if (pager.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft) {
            SPTPlayerTrack *swap = _next;
            _next = _previous;
            _previous = swap;
        }
        SGPrepareFeedback(SGFeedbackDetent);
        [self followFrames];
    }
    if (!_link || _destinationURI) return;
    if (pan.state == UIGestureRecognizerStateEnded) {
        CGFloat drag = -[pan translationInView:pager].x;
        _blocked = fabs(drag) >= _pageWidth * kPageMidpoint && [self atEdgeForDrag:drag];
        _released = YES;
    } else if (pan.state == UIGestureRecognizerStateCancelled || pan.state == UIGestureRecognizerStateFailed) {
        [self settle:0 feedback:SGFeedbackRelease];
    } else [self sample:_link];
}
@end
