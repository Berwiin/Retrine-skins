// Portions adapted from SpyGdev/Clover, commit 3c1fc529d5a4b653ba562360229e7c3407057da1 (GPL-3.0).
#import "SGPortRenderer.h"
#import <AVFoundation/AVFoundation.h>

// Implemented in the redesigned layer. No player or layout lookup in the Metal renderer.
void SGRNeedSpectrumReader(BOOL need);
enum { SGPortBands = 24 };
uint64_t SGRShaderSound(float bands[SGPortBands], float spectrum[128], float wave[256]);
CGRect SGRShaderCover(UIView *host);
AVPlayerItem *SGRShaderMotionItem(void);
void SGPortOwnField(UIView *shader, UIView *field);
void SGPortCoverChanged(UIView *field);

@protocol SGPortLyricsHost <NSObject>
- (UIView *)sg_shaderCanvas;
- (NSArray<SGPortLine *> *)sg_shaderLines:(SGPortShader *)shader device:(id<MTLDevice>)device frame:(SGPortFrame *)frame;
- (void)sg_restoreWords;
@end
