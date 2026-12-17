extern NSNumber *SGHarnessReducedMotion;

@interface SGRKaraokeView (MotionCheck)
- (void)showPress:(BOOL)down;
- (void)glideTo:(NSInteger)ms;
- (void)restyle;
- (CGFloat)topOfLine:(NSInteger)index;
- (CGFloat)heightOfLine:(NSUInteger)index;
- (void)showLinesInSight;
@end

static CAAnimation *motionFor(CALayer *layer, NSString *path) {
    for (NSString *key in layer.animationKeys) {
        CAPropertyAnimation *motion = (id)[layer animationForKey:key];
        if ([motion isKindOfClass:CAPropertyAnimation.class] && [motion.keyPath hasPrefix:path]) return motion;
    }
    return nil;
}

static void motionChecks(UIWindow *window) {
    extern void SGHarnessPause(BOOL);
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSArray *keys = @[SGRKeyLyricsTranslation, SGRKeyLyricsTextOrder, SGRKeyLyricsPronunciation, SGKeyLyricsRomanised];
    NSDictionary *saved = [defaults dictionaryWithValuesForKeys:keys];
    [defaults setObject:@[@"lyrics", @"pronunciation", @"translation"] forKey:SGRKeyLyricsTextOrder];
    for (NSString *key in @[SGRKeyLyricsTranslation, SGRKeyLyricsPronunciation, SGKeyLyricsRomanised])
        [defaults setBool:NO forKey:key];
    SGHarnessReducedMotion = @NO;
    SGHarnessPlayingTrack = @"motion";
    SGKaraokeLine *first = sungLine(84000, @"First");
    first.translation = @"Uno";
    first.pronunciation = sungLine(84000, @"Reading");
    NSMutableArray *lines = [NSMutableArray arrayWithObjects:first, sungLine(86000, @"Second"), nil];
    ((SGKaraokeLine *)lines[1]).translation = [@"Word " stringByPaddingToLength:2000 withString:@"Word " startingAtIndex:0];
    for (NSInteger i = 0; i < 48; ++i) {
        SGKaraokeLine *line = sungLine(3723000 + i * 2000, @"Later");
        line.translation = @"Another verse";
        line.pronunciation = sungLine(line.start, @"Spoken reading");
        [lines addObject:line];
    }
    SGKaraokeKeepLines(SGHarnessPlayingTrack, lines);
    SGHarnessStartClock(84100, 0, -1, 0);
    SGHarnessPause(YES);
    UIViewController *root = [UIViewController new];
    window.rootViewController = root;
    [window makeKeyAndVisible];
    SGRKaraokeView *view = [[SGRKaraokeView alloc] initWithFrame:CGRectMake(0, 0, 560, 320)];
    view.traitOverrides.displayScale = 2;
    [root.view addSubview:view];
    autoTick(view);
    UIScrollView *scroll = [view valueForKey:@"scroll"];
    UIView *(^row)(NSInteger) = ^UIView *(NSInteger i) { return [view valueForKey:@"shown"][@(i)]; };
    HARNESS_AWAIT(row(2) && (row(0).accessibilityTraits & UIAccessibilityTraitSelected));
    CGFloat top = CGRectGetMinY(row(0).frame);
    CGFloat departingTop = CGRectGetMinY(row(2).frame);
    CFTimeInterval held = [scroll.layer convertTime:CACurrentMediaTime() fromLayer:nil];
    scroll.layer.speed = 0;
    scroll.layer.timeOffset = held;
    [defaults setBool:YES forKey:SGRKeyLyricsTranslation];
    [defaults setBool:YES forKey:SGRKeyLyricsPronunciation];
    [view restyle];
    HARNESS_AWAIT(extrasLabel(row(0), @"Uno") && row(1));
    check([motionFor(row(1).layer, @"position") isKindOfClass:CASpringAnimation.class] &&
          fabs(CGRectGetMinY(row(0).frame) - top) < 1 && motionFor(extrasLabel(row(0), @"Uno").layer, @"opacity"),
          @"translation and reading spring the next row while the sung words stay pinned");
    [CATransaction flush];
    [view showLinesInSight];
    CALayer *departing = row(2).layer.presentationLayer;
    check(departing && CGRectGetMinY(row(2).frame) > 2 * CGRectGetHeight(scroll.bounds) &&
          CGRectIntersectsRect(scroll.bounds, departing.frame) && fabs(CGRectGetMinY(departing.frame) - departingTop) < 1,
          @"an initially visible verse keeps its starting position even when its destination is several screens away");
    scroll.layer.timeOffset = held + 0.06;
    [CATransaction flush];
    UILabel *inserting = extrasLabel(row(0), @"Uno");
    CALayer *appearing = inserting.layer.presentationLayer;
    CGFloat initialY = appearing.position.y, initialAlpha = appearing.opacity, fullAlpha = inserting.alpha;
    UIView *outgoing = row(0);
    [defaults setBool:NO forKey:SGRKeyLyricsTranslation];
    [view restyle];
    HARNESS_AWAIT(row(0) && row(0) != outgoing);
    [CATransaction flush];
    UILabel *leaving = extrasLabel(row(0), @"Uno");
    CALayer *removing = leaving.layer.presentationLayer;
    check(initialAlpha > 0 && initialAlpha < fullAlpha && removing &&
          [motionFor(leaving.layer, @"position") isKindOfClass:CASpringAnimation.class] &&
          fabs(removing.position.y - initialY) < 1 && fabs(removing.opacity - initialAlpha) < 0.02,
          @"removal springs from the partially revealed translation's displayed position and opacity");
    scroll.layer.timeOffset = held + 0.10;
    [CATransaction flush];
    CGFloat reverseY = leaving.layer.presentationLayer.position.y, reverseAlpha = leaving.layer.presentationLayer.opacity;
    outgoing = row(0);
    [defaults setBool:YES forKey:SGRKeyLyricsTranslation];
    [view restyle];
    HARNESS_AWAIT(row(0) && row(0) != outgoing);
    [CATransaction flush];
    CALayer *resuming = extrasLabel(row(0), @"Uno").layer.presentationLayer;
    check(reverseAlpha > 0 && reverseAlpha < initialAlpha && resuming &&
          fabs(resuming.position.y - reverseY) < 1 && fabs(resuming.opacity - reverseAlpha) < 0.02 && !leaving.superview,
          @"reinsertion resumes the departing translation without flashing or keeping its old view");
    scroll.layer.speed = 1;
    scroll.layer.timeOffset = 0;
    HARNESS_AWAIT(!row(2));
    check(CGRectGetMinY(row(1).frame) < CGRectGetMaxY(scroll.bounds), @"settled reflow retires the offscreen verse but retains the visible neighbour");
    [scroll.delegate scrollViewWillBeginDragging:scroll];
    UILabel *time = [view valueForKey:@"browseTime"];
    check(!motionFor(row(1).layer, @"position") && [time.text isEqual:@"1:24"] && time.alpha == 1 &&
          !time.isAccessibilityElement && !time.userInteractionEnabled, @"drag settles reflow and shows a passive minute timestamp");
    view.semanticContentAttribute = UISemanticContentAttributeForceRightToLeft;
    [view layoutSubviews];
    BOOL clear = CGRectContainsRect(view.safeAreaLayoutGuide.layoutFrame, time.frame) && CGRectGetMaxX(time.frame) < 280;
    for (NSString *name in @[@"extrasBox", @"sing", @"statusBox"]) {
        UIView *control = [view valueForKey:name];
        if (control) clear &= !CGRectIntersectsRect(control.frame, time.frame);
    }
    check(clear, @"RTL landscape timestamp stays inside the safe area away from corner controls");
    SGHarnessReducedMotion = @YES;
    [defaults setBool:NO forKey:SGRKeyLyricsTranslation];
    [view restyle];
    HARNESS_AWAIT(row(0) && !extrasLabel(row(0), @"Uno") && row(2));
    check(!motionFor(row(1).layer, @"position") && extrasLabel(row(0), @"Reading"),
          @"Reduce Motion removes translation without springing the remaining reading");
    scroll.contentOffset = CGPointMake(0, CGRectGetMinY(row(2).frame) + 1);
    check([time.text isEqual:@"1:02:03"], @"scroll advances the timestamp to hours");
    [view followSong];
    check(!time.alpha && !motionFor(scroll.layer, @"bounds") && !scroll.contentOffset.y,
          @"Reduce Motion follows immediately and hides the timestamp");
    SGHarnessReducedMotion = @NO;
    [CATransaction flush];
    HARNESS_AWAIT(row(1) && row(1).layer.presentationLayer);
    SGHarnessTap *tap = [SGHarnessTap new];
    tap.point = [scroll convertPoint:CGPointMake(CGRectGetMidX(row(1).frame), CGRectGetMidY(row(1).frame)) toView:nil];
    id realTap = [view valueForKey:@"tap"];
    [view setValue:tap forKey:@"tap"];
    CGAffineTransform dim = row(1).transform;
    [view showPress:YES];
    CALayer *plate = [view valueForKey:@"pressPlate"];
    check(plate && plate.superlayer == row(1).layer && CGAffineTransformEqualToTransform(dim, row(1).transform),
          @"touch-down lights the dim row without changing its scale");
    [view showPress:NO];
    check(!plate.superlayer, @"touch cancellation clears the highlight");
    [view showPress:YES];
    plate = [view valueForKey:@"pressPlate"];
    [view setValue:realTap forKey:@"tap"];
    [scroll.delegate scrollViewWillBeginDragging:scroll];
    check(plate && !plate.superlayer && CGAffineTransformEqualToTransform(dim, row(1).transform),
          @"beginning a drag releases the press without resetting the dim transform");
    scroll.contentOffset = CGPointMake(0, 50);
    [view followSong];
    check([motionFor(scroll.layer, @"bounds") isKindOfClass:CASpringAnimation.class] &&
          !motionFor(row(1).layer, @"position") && !time.alpha && motionFor(time.layer, @"opacity"),
          @"automatic return has just the viewport spring and fades the timestamp");
    held = [scroll.layer convertTime:CACurrentMediaTime() fromLayer:nil];
    scroll.layer.speed = 0;
    scroll.layer.timeOffset = held;
    [CATransaction flush];
    scroll.layer.timeOffset = held + 0.08;
    [CATransaction flush];
    CGFloat boundaryY = row(1).layer.presentationLayer.position.y - scroll.layer.presentationLayer.bounds.origin.y;
    [view arrangeAt:86000 glide:NO];
    [CATransaction flush];
    CGFloat advancedY = row(1).layer.presentationLayer.position.y - scroll.layer.presentationLayer.bounds.origin.y;
    check(fabs(boundaryY - advancedY) < 1 && fabs(row(1).center.y - advancedY) > 1 &&
          (row(1).accessibilityTraits & UIAccessibilityTraitSelected), @"a focus advance during return preserves the displayed stack");
    scroll.layer.speed = 1;
    scroll.layer.timeOffset = 0;
    [scroll.delegate scrollViewWillBeginDragging:scroll];
    check(!motionFor(scroll.layer, @"bounds") && time.alpha == 1, @"re-grabbing interrupts the viewport spring");
    scroll.contentOffset = CGPointMake(0, 50);
    [view glideTo:86000];
    check(motionFor(scroll.layer, @"bounds") && !motionFor(row(1).layer, @"position") && !time.alpha,
          @"tap during browse returns on one spring");
    [scroll.delegate scrollViewWillBeginDragging:scroll];
    SGHarnessReducedMotion = @YES;
    [view followSong];
    SGHarnessReducedMotion = @NO;
    [view arrangeAt:84100 glide:NO];
    [CATransaction flush];
    CAAnimation *lead = motionFor(row(0).layer, @"position"), *later = motionFor(row(1).layer, @"position");
    check(lead && later && later.beginTime > lead.beginTime, @"normal playback still staggers the following row");
    for (NSNumber *paused in @[@YES, @NO]) {
        SGHarnessPause(paused.boolValue);
        [scroll.delegate scrollViewWillBeginDragging:scroll];
        NSInteger target = paused.boolValue ? 30 : 10;
        scroll.contentOffset = CGPointMake(0, [view topOfLine:target] - 120);
        [CATransaction flush];
        HARNESS_AWAIT(row(target - 1) && row(target) && row(target + 1));
        UIView *above = row(target - 1), *tapped = row(target), *below = row(target + 1);
        [view glideTo:((SGKaraokeLine *)lines[target]).start];
        BOOL populated = row(target - 1) == above && row(target) == tapped && row(target + 1) == below;
        [CATransaction flush];
        [view showLinesInSight];
        check(populated && row(target - 1) == above && row(target) == tapped && row(target + 1) == below &&
              (tapped.accessibilityTraits & UIAccessibilityTraitSelected),
              paused.boolValue ? @"distant paused seek keeps visible neighbours through rebase" :
                                 @"distant playing seek keeps visible neighbours through rebase");
    }
    SGHarnessPause(YES);
    SGHarnessStartClock(3739000, 0, -1, 0);
    [scroll.delegate scrollViewWillBeginDragging:scroll];
    scroll.contentOffset = CGPointMake(0, [view topOfLine:20] + 6);
    HARNESS_AWAIT(row(20) && row(21));
    [CATransaction flush];
    CGFloat (^baseline)(NSInteger) = ^CGFloat(NSInteger index) {
        UILabel *label = extrasLabel(row(index), @"Later");
        CALayer *layer = label.layer.presentationLayer;
        if (!layer || !view.layer.presentationLayer) return NAN;
        return [layer convertPoint:CGPointMake(0, label.font.ascender) toLayer:view.layer.presentationLayer].y;
    };
    CGFloat pinned = baseline(20);
    BOOL stable = [time.text isEqual:@"1:02:39"] && pinned > 0 && CGRectGetMinY(row(20).frame) < scroll.contentOffset.y;
    held = [scroll.layer convertTime:CACurrentMediaTime() fromLayer:nil];
    scroll.layer.speed = 0;
    scroll.layer.timeOffset = held;
    void (^toggle)(NSString *, BOOL, NSInteger) = ^(NSString *key, BOOL on, NSInteger index) {
        UIView *before = row(index);
        [defaults setBool:on forKey:key];
        [view restyle];
        HARNESS_AWAIT(row(index) && before != row(index));
        [CATransaction flush];
        scroll.layer.timeOffset += 0.06;
        [CATransaction flush];
    };
    for (NSNumber *on in @[@YES, @NO, @YES]) {
        toggle(SGRKeyLyricsTranslation, on.boolValue, 20);
        stable &= fabs(baseline(20) - pinned) < 1 && [time.text isEqual:@"1:02:39"] && time.alpha == 1;
    }
    check(stable, @"rapid translation reversals keep the clipped original baseline and timestamp far from the top");
    UILabel *original = extrasLabel(row(20), @"Later");
    scroll.contentOffset = CGPointMake(0, CGRectGetMaxY([original convertRect:original.bounds toView:scroll]) + 3);
    [CATransaction flush];
    CGFloat nextBaseline = baseline(21);
    NSString *beforeTime = time.text;
    CGFloat clipped = CGRectGetMaxY(row(20).frame) - scroll.contentOffset.y;
    CGFloat shift = row(21).layer.presentationLayer.position.y - row(21).center.y;
    toggle(SGRKeyLyricsTranslation, NO, 21);
    CGFloat afterTranslation = baseline(21);
    NSString *translatedTime = time.text;
    toggle(SGRKeyLyricsPronunciation, NO, 21);
    check(clipped > 0 && fabs(shift) > 1 && [beforeTime isEqual:@"1:02:41"] && [translatedTime isEqual:@"1:02:41"] &&
          [time.text isEqual:@"1:02:41"] && fabs(afterTranslation - nextBaseline) < 1 && fabs(baseline(21) - nextBaseline) < 1,
          [NSString stringWithFormat:@"a clipped preceding aside cannot take the next original's browse anchor on removal (clip %.2f shift %.2f, %@ %.2f → %@ %.2f → %@ %.2f)",
           clipped, shift, beforeTime, nextBaseline, translatedTime, afterTranslation, time.text, baseline(21)]);
    CALayer *moving = row(22).layer.presentationLayer;
    scroll.contentOffset = CGPointMake(0, CGRectGetMinY(moving.frame) + 4);
    [CATransaction flush];
    CGFloat returningY = baseline(22);
    BOOL displaced = fabs(moving.position.y - row(22).center.y) > 1 && [time.text isEqual:@"1:02:43"];
    [view followSong];
    [CATransaction flush];
    check(displaced && fabs(baseline(22) - returningY) < 1,
          @"starting a return from a moving original counts the reflow displacement once");
    [scroll.delegate scrollViewWillBeginDragging:scroll];
    scroll.layer.speed = 1;
    scroll.layer.timeOffset = 0;
    HARNESS_AWAIT(!motionFor(row(22).layer, @"position"));
    scroll.contentOffset = CGPointMake(0, [view topOfLine:43] - 40);
    HARNESS_AWAIT(row(43) && !row(11));
    BOOL (^covered)(CGFloat) = ^BOOL(CGFloat offset) {
        BOOL intersects = NO;
        for (NSUInteger i = 0; i < lines.count; i++) {
            CGFloat y = [view topOfLine:i];
            if (y >= offset + scroll.bounds.size.height || y + [view heightOfLine:i] <= offset) continue;
            if (row(i).superview != scroll) return NO;
            intersects = YES;
        }
        return intersects;
    };
    held = [scroll.layer convertTime:CACurrentMediaTime() fromLayer:nil];
    scroll.layer.speed = 0;
    scroll.layer.timeOffset = held;
    [view followSong];
    [CATransaction flush];
    CGFloat initialOffset = scroll.layer.presentationLayer.bounds.origin.y;
    check(initialOffset > scroll.bounds.size.height && covered(0) && covered(initialOffset),
          @"a distant automatic return populates its destination and starting viewport together");
    BOOL filled = YES, aligned = YES;
    for (NSNumber *elapsed in @[@0.05, @0.12, @0.19]) {
        scroll.layer.timeOffset = held + elapsed.doubleValue;
        [CATransaction flush];
        CGFloat offset = scroll.layer.presentationLayer.bounds.origin.y;
        [view showLinesInSight];
        filled &= offset > 0 && offset < initialOffset && covered(offset) && covered(0);
        aligned &= scroll.layer.mask.presentationLayer && fabs(CGRectGetMinY(scroll.layer.mask.presentationLayer.frame) - offset) < 1;
    }
    check(filled, @"skipping display frames mid-return leaves no missing upper rows or missing destination neighbours");
    check(aligned, @"the edge mask tracks the moving viewport on the compositor's timeline");
    [scroll.delegate scrollViewWillBeginDragging:scroll];
    BOOL grabbed = covered(scroll.contentOffset.y);
    [view followSong];
    [CATransaction flush];
    scroll.layer.timeOffset += 0.08;
    [CATransaction flush];
    [view showLinesInSight];
    check(grabbed && covered(0) && covered(scroll.layer.presentationLayer.bounds.origin.y),
          @"re-grabbing and resuming a return keeps both visible bands populated");
    scroll.layer.speed = 1;
    scroll.layer.timeOffset = 0;
    SGKaraokeLine *plain = sungLine(0, @"Plain");
    plain.timing = SGKaraokeTimingNone;
    SGHarnessPlayingTrack = @"motion-plain";
    SGKaraokeKeepLines(SGHarnessPlayingTrack, @[plain]);
    autoTick(view);
    HARNESS_AWAIT(view.untimed && row(0));
    [scroll.delegate scrollViewWillBeginDragging:scroll];
    check(!time.alpha, @"plain lyrics have no browse timestamp");
    [view removeFromSuperview];
    SGHarnessReducedMotion = nil;
    SGHarnessPause(NO);
    for (NSString *key in keys) {
        if (saved[key] == NSNull.null) [defaults removeObjectForKey:key];
        else [defaults setObject:saved[key] forKey:key];
    }
}
