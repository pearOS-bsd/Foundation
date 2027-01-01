/* PearCompat.m -- small SPI that upstream expects from darling-corefoundation and ours does not have.
 * Copyright (c) pearOS contributors.  BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <CoreFoundation/CoreFoundation.h>
#include <xpc/xpc.h>
#import <objc/runtime.h>

// the NSRunLoop of a run loop.  Our CoreFoundation makes it itself (_CFRunLoopGet2); this is the store for the case
// that it has none yet.  The run loop objects of CoreFoundation live as long as their threads, so the entry stays.
CFTypeRef _CFRunLoopSet2(CFRunLoopRef rl, CFTypeRef (*provider)(CFRunLoopRef)) {
    static CFMutableDictionaryRef loops;
    static NSObject *lock;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        lock = [NSObject new];
        loops = CFDictionaryCreateMutable(NULL, 0, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    });
    @synchronized(lock) {
        CFTypeRef object = CFDictionaryGetValue(loops, rl);
        if (!object) {
            object = provider(rl);
            if (object) {
                CFDictionarySetValue(loops, rl, object);
                CFRelease(object);
            }
        }
        return object;
    }
}

// code signing requirements of XPC peers cannot be checked here: a requirement is never met
bool _xpc_connection_peer_meets_requirement(xpc_connection_t connection, const char *requirement) {
    return false;
}

// private calls of CFCharacterSet.c that CoreFoundation keeps hidden.  The first byte of the info word holds the
// "mutable" bit; compacting and unpacking a set only changes how it is stored.
Boolean __CFCharacterSetIsMutable(CFCharacterSetRef set) {
    return (((const uint8_t *)set)[8] & 0x01) != 0;
}
void CFCharacterSetCompact(CFMutableCharacterSetRef set) {}
void CFCharacterSetFast(CFMutableCharacterSetRef set) {}

// Foundation's class versions (NSCoder's); macOS adds them to NSObject from Foundation
@interface NSObject (PearVersion)
+ (NSInteger)version;
+ (void)setVersion:(NSInteger)version;
@end
@implementation NSObject (PearVersion)
+ (NSInteger)version {
    return class_getVersion(self);
}
+ (void)setVersion:(NSInteger)version {
    class_setVersion(self, (int)version);
}
@end

// -description of a collection asks each string for its property list form: bare when it is only ASCII letters and
// digits, else quoted and escaped (observed on macOS 26)
@implementation NSString (PearStringRepresentation)
- (NSString *)_stringRepresentation {
    NSUInteger length = self.length;
    for (NSUInteger i = 0; i < length; i++) {
        unichar c = [self characterAtIndex:i];
        if (!((c >= '0' && c <= '9') || (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z')))
            return [self quotedStringRepresentation];
    }
    return length ? self : @"\"\"";
}
@end

// ExtensionFoundation (which CoreFoundation loads on demand) subclasses this class of Foundation's: it has to exist for
// the image to load.  Extension hosting itself is not done.
@interface _NSExtensionContextVendor : NSObject
@end
@implementation _NSExtensionContextVendor
// a program that hosts or provides extensions (Finder) asks to listen for them at start; nothing connects here
+ (void)_startListening {}
+ (void)_startListening:(BOOL)flag {}
@end

// The property list methods of before 10.6, which AppKit still calls: the error comes back as a description that the
// caller owns.
@implementation NSPropertyListSerialization (PearDeprecated)
+ (id)propertyListFromData:(NSData *)data
          mutabilityOption:(NSPropertyListMutabilityOptions)option
                    format:(NSPropertyListFormat *)format
          errorDescription:(NSString **)description {
    NSError *error = nil;
    id plist = [self propertyListWithData:data options:option format:format error:&error];
    if (description)
        *description = plist ? nil : [[[error userInfo] objectForKey:@"NSDebugDescription"] copy];
    return plist;
}

+ (NSData *)dataFromPropertyList:(id)plist
                          format:(NSPropertyListFormat)format
                errorDescription:(NSString **)description {
    NSError *error = nil;
    NSData *data = [self dataWithPropertyList:plist format:format options:0 error:&error];
    if (description)
        *description = data ? nil : [[[error userInfo] objectForKey:@"NSDebugDescription"] copy];
    return data;
}
@end
