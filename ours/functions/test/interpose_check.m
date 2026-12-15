/* interpose_check.m -- run with and without DYLD_INSERT_LIBRARIES=libpearFoundationFunctions.dylib.
 * Prints which image each Foundation symbol really comes from (dladdr on the address the
 * program itself sees) and a few results; the two runs must print the same results, and
 * the image of every line must change from Foundation to libpearFoundationFunctions. */
#import <Foundation/Foundation.h>
#include <dlfcn.h>
extern NSRect apple_NSUnionRect(NSRect, NSRect) __asm("_NSUnionRect");
extern NSString *apple_NSStringFromRect(NSRect) __asm("_NSStringFromRect");
extern NSArray *apple_NSSearchPathForDirectoriesInDomains(NSSearchPathDirectory, NSSearchPathDomainMask, BOOL) __asm("_NSSearchPathForDirectoriesInDomains");
extern NSString *const apple_NSFileType __asm("_NSFileType");
static const char *img(const void *p) { Dl_info i; return dladdr(p, &i) && i.dli_fname ? strrchr(i.dli_fname, '/') ? strrchr(i.dli_fname, '/') + 1 : i.dli_fname : "?"; }
int main(void) {
    @autoreleasepool {
        void *fns[] = {(void *)apple_NSUnionRect, (void *)apple_NSStringFromRect, (void *)apple_NSSearchPathForDirectoriesInDomains, (void *)&apple_NSFileType};
        const char *nm[] = {"NSUnionRect", "NSStringFromRect", "NSSearchPathForDirectoriesInDomains", "&NSFileType"};
        for (int i = 0; i < 4; i++) printf("symbol %-38s image %s\n", nm[i], img(fns[i]));
        NSRect u = apple_NSUnionRect(NSMakeRect(0, 0, 10, 10), NSMakeRect(5, 5, 10, 10));
        printf("result union %s\n", apple_NSStringFromRect(u).UTF8String);
        printf("result paths %s\n", [apple_NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, NSAllDomainsMask, YES) componentsJoinedByString:@"|"].UTF8String);
        printf("result NSFileType %s\n", apple_NSFileType.UTF8String);
        NSLog(@"NSLog line %d", 7);
    }
    return 0;
}
