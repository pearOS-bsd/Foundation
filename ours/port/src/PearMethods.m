// SPDX-License-Identifier: BSD-2-Clause
// Methods that programs and frameworks of the system send to classes of Foundation and that darling-foundation does
// not have (measure: selectors referenced by images that import the class).  Behaviour observed on macOS 26.7.2
// (tests/parity/foundation_parity.m, section methodsByUse).
#import <Foundation/Foundation.h>
#include <objc/runtime.h>
#include <xpc/xpc.h>

@implementation NSString (PearPercentEscapes)
- (NSString *)stringByRemovingPercentEscapes {
    return [self stringByReplacingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
}
- (NSString *)stringByAddingPercentEscapes {
    return [self stringByAddingPercentEscapesUsingEncoding:NSUTF8StringEncoding];
}
@end

@implementation NSSortDescriptor (PearShort)
- (instancetype)initWithKey:(NSString *)key {
    return [self initWithKey:key ascending:YES selector:@selector(compare:)];
}
@end

@implementation NSIndexPath (PearEmpty)
+ (instancetype)indexPath {
    return [[[self alloc] initWithIndexes:NULL length:0] autorelease];
}
@end

@implementation NSThread (PearRunLoop)
- (NSRunLoop *)runLoop {
    // only the thread that asks and the main thread are known here
    if ([self isEqual:[NSThread currentThread]]) return [NSRunLoop currentRunLoop];
    return [self isMainThread] ? [NSRunLoop mainRunLoop] : nil;
}
@end

@implementation NSProcessInfo (PearTranslated)
- (BOOL)isTranslated { return NO; }
// macOS 26 takes the new arguments and keeps answering the old ones
- (void)setArguments:(NSArray *)arguments {}
@end

@implementation NSMapTable (PearByUse)
- (NSArray *)allKeys {
    NSMutableArray *keys = [NSMutableArray arrayWithCapacity:self.count];
    for (id key in self) [keys addObject:key];
    return keys;
}
- (NSArray *)allValues {
    NSMutableArray *values = [NSMutableArray arrayWithCapacity:self.count];
    for (id key in self) {
        id value = [self objectForKey:key];
        if (value) [values addObject:value];
    }
    return values;
}
- (void)removeAllItems { [self removeAllObjects]; }
- (id)mutableCopyWithZone:(NSZone *)zone { return [self copyWithZone:zone]; }
@end

@implementation NSHashTable (PearByUse)
- (void)removeItem:(id)object { [self removeObject:object]; }
- (void)removeAllItems { [self removeAllObjects]; }
- (id)mutableCopyWithZone:(NSZone *)zone { return [self copyWithZone:zone]; }
@end

@implementation NSScanner (PearCopy)
- (id)copyWithZone:(NSZone *)zone {
    NSScanner *copy = [[NSScanner allocWithZone:zone] initWithString:self.string];
    copy.charactersToBeSkipped = self.charactersToBeSkipped;
    copy.caseSensitive = self.caseSensitive;
    copy.locale = self.locale;
    copy.scanLocation = self.scanLocation;
    return copy;
}
@end

// with nothing to leave out, the description itself
@implementation NSNumber (PearRedacted)
- (NSString *)redactedDescription { return [self description]; }
@end
@implementation NSError (PearRedacted)
- (NSString *)redactedDescription { return [self description]; }
@end

@implementation NSXMLNode (PearData)
- (NSData *)XMLData { return [self XMLDataWithOptions:0]; }
@end

static char delayKey, preregisteredKey;

@implementation NSBackgroundActivityScheduler (PearByUse)
- (NSTimeInterval)delay { return [objc_getAssociatedObject(self, &delayKey) doubleValue]; }
- (void)setDelay:(NSTimeInterval)delay {
    objc_setAssociatedObject(self, &delayKey, @(delay), OBJC_ASSOCIATION_RETAIN);
}
- (BOOL)isPreregistered { return [objc_getAssociatedObject(self, &preregisteredKey) boolValue]; }
- (void)setPreregistered:(BOOL)flag {
    objc_setAssociatedObject(self, &preregisteredKey, @(flag), OBJC_ASSOCIATION_RETAIN);
}
@end

@implementation NSXPCListener (PearByUse)
- (NSString *)serviceName { return _serviceName; }
- (instancetype)initWithServiceName:(NSString *)name { return [self initWithMachServiceName:name]; }
@end

@implementation NSXPCInterface (PearVersion)
- (NSInteger)version { return 1; }
@end

@implementation NSXPCConnection (PearByUse)
- (instancetype)initWithEndpoint:(NSXPCListenerEndpoint *)endpoint { return [self initWithListenerEndpoint:endpoint]; }
+ (void)beginTransaction { xpc_transaction_begin(); }
+ (void)endTransaction { xpc_transaction_end(); }
@end
