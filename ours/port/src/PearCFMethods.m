/* PearCFMethods.m -- methods that Apple's CoreFoundation has on its classes and ours does not yet, and Foundation
 * needs.  Each is added only if the class lacks it, so a CoreFoundation that gains one wins.
 * Copyright (c) pearOS contributors.  BSD-2-Clause. */
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <CoreFoundation/CoreFoundation.h>

// NSTimer.m allocates one shared placeholder, so an initializer here must not release its receiver.
// What a run loop timer of CoreFoundation fires: -fire and -userInfo of the timer ask this object
@interface PearTimerInfo : NSObject {
    @public
    id target;
    SEL selector;
    id userInfo;
    void (^block)(NSTimer *);
}
@end
@implementation PearTimerInfo
- (void)dealloc {
    [target release];
    [userInfo release];
    [block release];
    [super dealloc];
}
- (id)_reefUserInfo {
    return userInfo;
}
- (void)_reefFireTimer:(NSTimer *)timer {
    @autoreleasepool {
        @try {
            if (block) block(timer);
            else [target performSelector:selector withObject:timer];
        } @catch (NSException *e) {
            NSLog(@"*** A timer raised: %@", e);
        }
    }
}
@end

static const void *keep(const void *info) { return [(id)info retain]; }
static void drop(const void *info) { [(id)info release]; }
static void fire(CFRunLoopTimerRef timer, void *info) {
    [(PearTimerInfo *)info _reefFireTimer:(NSTimer *)timer];
}

static id makeTimer(NSDate *date, NSTimeInterval interval, BOOL repeats, PearTimerInfo *info) {
    CFRunLoopTimerContext context = {0, info, keep, drop, NULL};
    // macOS takes 0.1 ms for a repeating interval that is not above zero
    if (!repeats) interval = 0;
    else if (!(interval > 0)) interval = 0.0001;
    id timer = (id)CFRunLoopTimerCreate(NULL, [date timeIntervalSinceReferenceDate], interval, 0, 0, fire, &context);
    [info release];
    return timer;
}

static id initWithTarget(id self, SEL _cmd, NSDate *date, NSTimeInterval interval, id target, SEL selector,
                         id userInfo, BOOL repeats) {
    PearTimerInfo *info = [PearTimerInfo new];
    info->target = [target retain];
    info->selector = selector;
    info->userInfo = [userInfo retain];
    return makeTimer(date, interval, repeats, info);
}

static id initWithBlock(id self, SEL _cmd, NSDate *date, NSTimeInterval interval, BOOL repeats,
                        void (^block)(NSTimer *)) {
    if (!block) {
        [self release];
        return nil;
    }
    PearTimerInfo *info = [PearTimerInfo new];
    info->block = [block copy];
    return makeTimer(date, interval, repeats, info);
}

static id initWithSignature(id self, SEL _cmd, NSMethodSignature *signature) {
    // an invocation that was only allocated has no frame for -dealloc to free
    object_dispose(self);
    return [[NSInvocation invocationWithMethodSignature:signature] retain];
}

static void add(const char *name, SEL sel, IMP imp, const char *types) {
    Class c = objc_lookUpClass(name);
    if (c && !class_getInstanceMethod(c, sel)) class_addMethod(c, sel, imp, types);
}

__attribute__((constructor)) static void addCoreFoundationMethods(void) {
    SEL target = @selector(initWithFireDate:interval:target:selector:userInfo:repeats:);
    SEL block = @selector(initWithFireDate:interval:repeats:block:);
    // NSTimer has abstract ones of these, which __NSCFTimer would inherit: they are replaced, not added to
    class_replaceMethod(objc_lookUpClass("NSTimer"), target, (IMP)initWithTarget, "@@:@d@:@c");
    class_replaceMethod(objc_lookUpClass("NSTimer"), block, (IMP)initWithBlock, "@@:@dc@?");
    add("NSInvocation", @selector(initWithMethodSignature:), (IMP)initWithSignature, "@@:@");
}

// NSObject's coding hooks, which every encoder asks for
@interface NSObject (PearCoding)
- (Class)classForCoder;
- (id)replacementObjectForCoder:(NSCoder *)coder;
- (id)awakeAfterUsingCoder:(NSCoder *)coder;
@end
@implementation NSObject (PearCoding)
- (Class)classForCoder {
    return [self class];
}
- (id)replacementObjectForCoder:(NSCoder *)coder {
    return self;
}
- (id)awakeAfterUsingCoder:(NSCoder *)coder {
    return self;
}
@end

// The class of CoreFoundation's calendar objects.  CoreFoundation built for use under Foundation leaves it to
// Foundation and names it in its bridging table, so it has to be registered for the type.
extern void _CFRuntimeBridgeClasses(CFTypeID type, const char *name);

@interface __NSCFCalendar : NSCalendar
@end
@implementation __NSCFCalendar
- (id)retain { return (id)CFRetain((CFTypeRef)self); }
- (oneway void)release { CFRelease((CFTypeRef)self); }
- (NSUInteger)retainCount { return CFGetRetainCount((CFTypeRef)self); }
- (BOOL)_tryRetain { return CFRetain((CFTypeRef)self) != NULL; }
- (NSUInteger)hash { return CFHash((CFTypeRef)self); }
- (BOOL)isEqual:(id)other { return other && CFEqual((CFTypeRef)self, (CFTypeRef)other); }
- (CFTypeID)_cfTypeID { return CFCalendarGetTypeID(); }
@end

// [[[date class] alloc] init...] on a date of CoreFoundation: start from a plain NSDate, whose initializers make a
// CFDate
static id allocDate(id self, SEL _cmd, NSZone *zone) {
    return class_createInstance(objc_lookUpClass("NSDate"), 0);
}

__attribute__((constructor)) static void bridgeFoundationClasses(void) {
    _CFRuntimeBridgeClasses(CFCalendarGetTypeID(), "__NSCFCalendar");
    class_addMethod(object_getClass(objc_lookUpClass("__NSCFDate")), @selector(allocWithZone:), (IMP)allocDate, "@@:^v");
}
