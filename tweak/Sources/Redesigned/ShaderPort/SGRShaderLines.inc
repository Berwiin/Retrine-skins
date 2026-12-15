// Portions adapted from SpyGdev/Clover, commit 3c1fc529d5a4b653ba562360229e7c3407057da1 (GPL-3.0).
- (void)sg_restoreWords {
    for (UIView *row in _shaderState.hidden) {
        if (row.layer.mask == [_shaderState.hidden objectForKey:row]) row.layer.mask = nil;
    }
    _shaderState = nil;
}

- (UIView *)sg_shaderCanvas {
    return self.sizePlace == SGRLyricsPlacePlayer ? SGRPlayerField() : self.shaderCanvas;
}

- (NSArray<SGPortLine *> *)sg_shaderLines:(SGPortShader *)shader device:(id<MTLDevice>)device frame:(SGPortFrame *)frame {
    SGRShaderLyricsState *state = _shaderState;
    if (state.shader != shader) {
        [self sg_restoreWords];
        _shaderState = state = [SGRShaderLyricsState new];
        state.shader = shader;
        state.atlases = [NSMapTable weakToStrongObjectsMapTable];
        state.hidden = [NSMapTable weakToStrongObjectsMapTable];
    }
    NSInteger ms = SGKaraokePositionMs();
    frame->lineCount = _lines.count;
    frame->focusLine = _focus;
    frame->inBreak = _openBreak >= 0;
    frame->em = _fontSize;
    frame->margin = _margin;
    frame->anchor = [self restingAnchor];
    frame->timing = _plain ? 0 : _lines.firstObject.timing == SGKaraokeTimingWords ? 2 : 1;
    if (!_plain && ms >= 0) frame->position = (ms - SGKaraokeDelayMs()) * .001;
    NSMutableArray<SGPortLine *> *result = [NSMutableArray array];
    CALayer *scrollLayer = _scroll.layer.presentationLayer ?: _scroll.layer;
    CGFloat height = self.bounds.size.height;
    for (NSNumber *key in [_shown.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
        NSUInteger index = key.unsignedIntegerValue;
        SGRKaraokeLineView *row = _shown[key];
        if (index >= _lines.count) continue;
        SGKaraokeLine *line = row.line;
        CALayer *layer = row.layer.presentationLayer ?: row.layer;
        CGRect rect = CGRectOffset(layer.frame, -scrollLayer.bounds.origin.x, -scrollLayer.bounds.origin.y);
        if (!CGRectIntersectsRect(CGRectInset(self.bounds, 0, -height * .25), rect)) continue;
        SGRShaderAtlas *entry = [state.atlases objectForKey:row];
        if (entry && (entry.line != line || !CGSizeEqualToSize(entry.size, row.bounds.size) ||
                      entry.em != frame->em || entry.scale != frame->scale || entry.estimate != _sweepsEstimates ||
                      (entry.layout != state.layout && !matchesLayout(entry, row.lyricWords, line)))) {
            [state.atlases removeObjectForKey:row];
            entry = nil;
        }
        entry.layout = state.layout;
        SGPortLine *atlas = entry.texture;
        if (!atlas) {
            CALayer *mask = [state.hidden objectForKey:row];
            if (mask && row.layer.mask == mask) row.layer.mask = nil;
            if (mask) [state.hidden removeObjectForKey:row];
            if (!entry) prepareAtlas(state, row, row.lyricWords, line, device, frame->em, frame->scale, _sweepsEstimates);
            continue;
        }
        // Retrine draws highlights, readings and backing vocals outside _lyricWords.
        // Suppress the rendered row only once its replacement atlas is available.
        if (!row.layer.mask) {
            CALayer *mask = [CALayer layer];
            [state.hidden setObject:mask forKey:row];
            row.layer.mask = mask;
        }
        SGPortLineRecord record = atlas.record;
        record.rect = (simd_float4){rect.origin.x, rect.origin.y, rect.size.width, rect.size.height};
        record.scale = rect.size.width / MAX(1, row.bounds.size.width);
        record.index = index;
        record.distance = _plain ? 0 : (NSInteger)index - frame->focusLine;
        record.singing = _plain || (frame->position * 1000 >= line.start && frame->position * 1000 < line.end);
        record.opacity = _plain || _browsing || record.singing ? 1 : .55;
        CGFloat edge = MIN(CGRectGetMaxY(rect), height - CGRectGetMinY(rect));
        record.fade = fmax(0, fmin(1, edge / MAX(1, height * kEdgeFade)));
        record.start = line.start * .001;
        record.end = MAX(line.end, line.start + 1) * .001;
        record.sungEnd = SGKaraokeSungEnd(line) * .001;
        record.prevEnd = index > 0 ? _lines[index - 1].end * .001 : 0;
        record.nextStart = index + 1 < _lines.count ? _lines[index + 1].start * .001 : record.end;
        record.blur = row.blur;
        if (record.align != .5) record.align = row.right;
        record.side = line.align;
        record.lineTiming = line.timing == SGKaraokeTimingWords ? 2 : _plain ? 0 : 1;
        record.seed = ((line.start * 2654435761u + index) & 0xffff) / 65536.f;
        atlas.record = record;
        [atlas updateAt:_plain ? 0 : frame->position];
        [result addObject:atlas];
    }
    return result;
}
