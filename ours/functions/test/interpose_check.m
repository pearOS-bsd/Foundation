/* interpose_check.m -- run with and without DYLD_INSERT_LIBRARIES=libpearFoundationFunctions.dylib.
 * Prints which image each Foundation symbol really comes from (dladdr on the address the
 * program itself sees) and a few results; the two runs must print the same results, and
 * the image of every line must change from Foundation to libpearFoundationFunctions. */
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <objc/runtime.h>
extern NSRect apple_NSUnionRect(NSRect, NSRect) __asm("_NSUnionRect");
extern NSString *apple_NSStringFromRect(NSRect) __asm("_NSStringFromRect");
extern NSArray *apple_NSSearchPathForDirectoriesInDomains(NSSearchPathDirectory, NSSearchPathDomainMask, BOOL) __asm("_NSSearchPathForDirectoriesInDomains");
extern NSString *const apple_NSFileType __asm("_NSFileType");
static const char *img(const void *p) { Dl_info i; return dladdr(p, &i) && i.dli_fname ? strrchr(i.dli_fname, '/') ? strrchr(i.dli_fname, '/') + 1 : i.dli_fname : "?"; }
int main(void) {
    @autoreleasepool {
        void *fns[] = {(void *)apple_NSUnionRect, (void *)apple_NSStringFromRect, (void *)apple_NSSearchPathForDirectoriesInDomains, (void *)&apple_NSFileType};
        const char *nm[] = {"NSUnionRect", "NSStringFromRect", "NSSearchPathForDirectoriesInDomains", "&NSFileType"};
        {   /* Apple's class with our methods: the implementation must come from our dylib */
            Class c = NSClassFromString(@"NSAssertionHandler");
            printf("method -[NSAssertionHandler handleFailureInFunction:...] image %s\n", img((const void *)class_getMethodImplementation(c, @selector(handleFailureInFunction:file:lineNumber:description:))));
            printf("method +[NSAssertionHandler currentHandler] image %s\n", img((const void *)class_getMethodImplementation(object_getClass(c), @selector(currentHandler))));
            @try { [[NSAssertionHandler currentHandler] handleFailureInFunction:@"f" file:@"x.c" lineNumber:3 description:@"boom %d", 1]; } @catch (NSException *e) { printf("result assert %s %s %s\n", e.name.UTF8String, e.reason.UTF8String, [[e.userInfo description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "].UTF8String); }
            printf("method -[NSProcessInfo processName] image %s\n", img((const void *)class_getMethodImplementation(object_getClass([NSProcessInfo processInfo]), @selector(processName))));
            printf("method -[NSProcessInfo physicalMemory] image %s\n", img((const void *)class_getMethodImplementation(object_getClass([NSProcessInfo processInfo]), @selector(physicalMemory))));
            printf("result processInfo %s %d %s\n", [NSProcessInfo processInfo].processName.UTF8String, [NSProcessInfo processInfo].processorCount > 0, [NSProcessInfo processInfo].operatingSystemVersionString.UTF8String);
            printf("method +[NSPropertyListSerialization propertyListWithData:...] image %s\n", img((const void *)class_getMethodImplementation(object_getClass(NSClassFromString(@"NSPropertyListSerialization")), @selector(propertyListWithData:options:format:error:))));
            { NSData *d = [NSPropertyListSerialization dataWithPropertyList:@{@"a": @[@1, @"two"]} format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL]; NSPropertyListFormat f; id r = [NSPropertyListSerialization propertyListWithData:d options:0 format:&f error:NULL]; printf("result plist %lu bytes format %ld %s\n", (unsigned long)d.length, (long)f, [[r description] stringByReplacingOccurrencesOfString:@"\n" withString:@" "].UTF8String); }
            printf("result handler class %s\n", object_getClassName([NSAssertionHandler currentHandler]));
        }
        for (int i = 0; i < 4; i++) printf("symbol %-38s image %s\n", nm[i], img(fns[i]));
        NSRect u = apple_NSUnionRect(NSMakeRect(0, 0, 10, 10), NSMakeRect(5, 5, 10, 10));
        printf("result union %s\n", apple_NSStringFromRect(u).UTF8String);
        printf("result paths %s\n", [apple_NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, NSAllDomainsMask, YES) componentsJoinedByString:@"|"].UTF8String);
        printf("result NSFileType %s\n", apple_NSFileType.UTF8String);
        NSLog(@"NSLog line %d", 7);
    }
    return 0;
}
