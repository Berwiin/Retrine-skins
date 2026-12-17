#import "Shared/LyricsSources/LyricsCache.h"

enum { SGTranslationMemoLimit = 32 };

typedef struct {
    NSMutableDictionary<NSString *, NSDictionary *> *answers;
    SGLyricsRecency order;
} SGTranslationMemo;

static inline void SGTranslationMemoSave(SGTranslationMemo *memo, NSString *key, NSDictionary *answer) {
    if (!memo->answers) {
        memo->answers = [NSMutableDictionary dictionary];
        memo->order.limit = SGTranslationMemoLimit;
    }
    SGLyricsCachePut(memo->answers, &memo->order, key, answer);
}

static inline void SGTranslationMemoClear(SGTranslationMemo *memo) {
    SGLyricsCacheClear(memo->answers, &memo->order);
}

static inline NSArray *SGTranslationMemoRead(SGTranslationMemo *memo, NSString *key, NSArray *texts,
                                             NSString *model, NSString *base) {
    NSDictionary *cached = key ? memo->answers[key] : nil;
    if (![cached[@"texts"] isEqual:texts] || (model && ![cached[@"model"] isEqual:model]) ||
        (base && ![cached[@"base"] isEqual:base])) return nil;
    SGLyricsCacheTouch(&memo->order, key);
    return cached[@"translations"];
}
