// Portions adapted from SpyGdev/Clover, commit 3c1fc529d5a4b653ba562360229e7c3407057da1 (GPL-3.0).
#import "Shared/ShaderPort/Draft.h"
#import <Metal/Metal.h>
#import "../harness-fail.h"

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc != 2) return 2;
        NSString *problem = nil;
        HARNESS_CHECK(!CloverDraftPackage(NSData.data, &problem) && problem.length);
        NSData *data = CloverDraftPackage([NSData dataWithContentsOfFile:@(argv[1])], &problem);
        if (!data) { NSLog(@"%@", problem); return 1; }
        NSError *error = nil;
        NSDictionary *shader = [NSJSONSerialization JSONObjectWithData:data options:0 error:&error][@"shader"];
        HARNESS_CHECK([shader[@"name"] isEqual:@"Gradient"]);
        id<MTLLibrary> library = [MTLCreateSystemDefaultDevice() newLibraryWithSource:shader[@"msl"] options:nil error:&error];
        if (!library) HARNESS_FAIL(@"Draft compilation failed: %@", error);
        HARNESS_CHECK([library newFunctionWithName:@"cloverFragment"]);
    }
    return 0;
}
