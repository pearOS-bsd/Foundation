// SPDX-License-Identifier: BSD-2-Clause
// Methods that programs and frameworks of the system send to classes of Foundation and that darling-foundation does
// not have (measure: selectors referenced by images that import the class).  Behaviour observed on macOS 26.7.2
// (tests/parity/foundation_parity.m, section methodsByUse).
#import <Foundation/Foundation.h>
#include <objc/runtime.h>
#include <xpc/xpc.h>
#include <unistd.h>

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
- (NSData *)XMLData { return [[self XMLStringWithOptions:0] dataUsingEncoding:NSUTF8StringEncoding]; }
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
- (NSString *)serviceName { return _serviceName.length ? _serviceName : nil; }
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

// private, and answers nothing (type v24@0:8d16): it returns when the operation finishes or the time is over
@implementation NSOperation (PearTimeout)
- (void)waitUntilFinishedOrTimeout:(NSTimeInterval)timeout {
    NSDate *end = [NSDate dateWithTimeIntervalSinceNow:timeout];
    while (!self.finished && end.timeIntervalSinceNow > 0) usleep(1000);
}
@end

// the content type is the attribute set's: without a set there is none, also after setting one (as macOS)
static char attributeSetKey;

@implementation NSUserActivity (PearAttributes)
- (id)contentAttributeSet { return objc_getAssociatedObject(self, &attributeSetKey); }
- (void)setContentAttributeSet:(id)set {
    objc_setAssociatedObject(self, &attributeSetKey, set, OBJC_ASSOCIATION_RETAIN);
}
- (NSString *)contentType { return [[self contentAttributeSet] valueForKey:@"contentType"]; }
- (void)setContentType:(NSString *)type { [[self contentAttributeSet] setValue:type forKey:@"contentType"]; }
@end

// types as macOS 26.7.2: Q and i.  The preferred architecture is the machine's when the executable has it, 0 without one
@implementation NSBundle (PearByUse)
- (unsigned long long)versionNumber {
    CFBundleRef bundle = CFBundleCreate(NULL, (CFURLRef)self.bundleURL);
    if (!bundle) return 0;
    UInt32 version = CFBundleGetVersionNumber(bundle);
    CFRelease(bundle);
    return version;
}
- (int)_preferredExecutableArchitecture {
#if defined(__arm64__)
    int native = 0x0100000c;
#else
    int native = 0x01000007;
#endif
    return [self.executableArchitectures containsObject:@(native)] ? native : 0;
}
@end

static char userInfoKey;

@implementation NSItemProvider (PearUserInfo)
- (NSDictionary *)userInfo { return objc_getAssociatedObject(self, &userInfoKey); }
- (void)setUserInfo:(NSDictionary *)info { objc_setAssociatedObject(self, &userInfoKey, info, OBJC_ASSOCIATION_COPY); }
@end

@implementation NSString (PearItemProviderTypes)
- (NSArray *)writableTypeIdentifiersForItemProvider { return [[self class] writableTypeIdentifiersForItemProvider]; }
@end

// the formatter codes itself already (NSFormatter's and its own keys)
@implementation NSPersonNameComponentsFormatter (PearSecureCoding)
+ (BOOL)supportsSecureCoding { return YES; }
@end
