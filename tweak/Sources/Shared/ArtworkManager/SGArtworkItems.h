#import "SGArtworkStudio.h"

@interface SGArtworkItem : NSObject
@property (nonatomic, readonly) SGArtworkKind kind;
@property (nonatomic, readonly, copy) NSString *uri, *title, *artist;
@property (nonatomic, readonly) SGArtworkDesign design;
- (BOOL)matches:(NSString *)query filter:(SGArtworkKind)kind;
- (void)thumbnailWithAccent:(UIColor *)accent done:(void (^)(UIImage *))done;
@end

NSArray<SGArtworkItem *> *SGArtworkItems(NSError **error);
BOOL SGArtworkDelete(NSArray<SGArtworkItem *> *items, NSError **error);
NSString *SGArtworkCount(void);
