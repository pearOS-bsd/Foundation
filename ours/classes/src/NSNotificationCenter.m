/* NSNotificationCenter.m -- see NSNotificationCenter.h.  Observed on macOS 26.7.2: delivery is
 * synchronous on the posting thread, in registration order, from a snapshot taken when the
 * notification is posted; the sender is matched by identity; an observer can be registered
 * more than once; observers are not retained (they are removed when they die).
 * Copyright (c) pearOS contributors. BSD-2-Clause. */
#import "NSNotificationCenter.h"
#include <os/lock.h>
#import <objc/message.h>

@implementation NSNotification {
    NSNotificationName _name; id _object; NSDictionary *_userInfo;
}
+ (instancetype)notificationWithName:(NSNotificationName)n object:(id)o { return [[self alloc] initWithName:n object:o userInfo:nil]; }
+ (instancetype)notificationWithName:(NSNotificationName)n object:(id)o userInfo:(NSDictionary *)u { return [[self alloc] initWithName:n object:o userInfo:u]; }
- (instancetype)initWithName:(NSNotificationName)n object:(id)o userInfo:(NSDictionary *)u {
    if (n == nil) return nil;
    self = [super init];
    if (self) { _name = [n copy]; _object = o; _userInfo = [u copy]; }
    return self;
}
- (NSNotificationName)name { return _name; }
- (id)object { return _object; }
- (NSDictionary *)userInfo { return _userInfo; }
- (id)copyWithZone:(NSZone *)z { return self; }
- (BOOL)isEqual:(id)o {
    if (o == self) return YES;
    if (![o isKindOfClass:[NSNotification class]]) return NO;
    NSNotification *n = o;
    return [_name isEqual:n->_name] && (_object == n->_object || [_object isEqual:n->_object]) && (_userInfo == n->_userInfo || [_userInfo isEqual:n->_userInfo]);
}
- (NSUInteger)hash { return [_name hash] ^ [_object hash] ^ [_userInfo hash]; }
+ (BOOL)supportsSecureCoding { return YES; }
- (void)encodeWithCoder:(NSCoder *)c {
    [c encodeObject:_name forKey:@"NS.name"]; [c encodeObject:_object forKey:@"NS.object"]; [c encodeObject:_userInfo forKey:@"NS.userinfo"];
}
- (instancetype)initWithCoder:(NSCoder *)c {
    return [self initWithName:[c decodeObjectOfClass:[NSString class] forKey:@"NS.name"] object:[c decodeObjectForKey:@"NS.object"]
                     userInfo:[c decodeObjectOfClass:[NSDictionary class] forKey:@"NS.userinfo"]];
}
- (NSString *)description {
    if (_userInfo == nil) return [NSString stringWithFormat:@"%@ %p {name = %@; object = %@}", NSStringFromClass([self class]), self, _name, _object];
    return [NSString stringWithFormat:@"%@ %p {name = %@; object = %@; userInfo = %@}", NSStringFromClass([self class]), self, _name, _object, _userInfo];
}
@end

@interface PFNotifEntry : NSObject {
@public
    __weak id observer; SEL sel; NSString *name; id object;   /* object: unretained */
    void (^block)(NSNotification *); NSOperationQueue *queue; BOOL removed;
}
@end
@implementation PFNotifEntry @end

@implementation NSNotificationCenter {
    NSMutableArray<PFNotifEntry *> *_entries;
    os_unfair_lock _lock;
}
+ (NSNotificationCenter *)defaultCenter { static NSNotificationCenter *c; static dispatch_once_t o; dispatch_once(&o, ^{ c = [[NSNotificationCenter alloc] init]; }); return c; }
- (instancetype)init { self = [super init]; if (self) { _entries = [NSMutableArray array]; _lock = OS_UNFAIR_LOCK_INIT; } return self; }

- (void)addObserver:(id)observer selector:(SEL)sel name:(NSNotificationName)name object:(id)object {
    PFNotifEntry *e = [PFNotifEntry new];
    e->observer = observer; e->sel = sel; e->name = [name copy]; e->object = object;
    os_unfair_lock_lock(&_lock); [_entries addObject:e]; os_unfair_lock_unlock(&_lock);
}
- (id <NSObject>)addObserverForName:(NSNotificationName)name object:(id)object queue:(NSOperationQueue *)queue usingBlock:(void (^)(NSNotification *))block {
    PFNotifEntry *e = [PFNotifEntry new];
    e->name = [name copy]; e->object = object; e->block = [block copy]; e->queue = queue;
    os_unfair_lock_lock(&_lock); [_entries addObject:e]; os_unfair_lock_unlock(&_lock);
    return e;   /* the token is the registration; removeObserver:token removes it */
}
- (void)postNotification:(NSNotification *)n {
    if (n == nil) [NSException raise:NSInvalidArgumentException format:@"*** -[%@ postNotification:]: notification is nil", NSStringFromClass([self class])];
    os_unfair_lock_lock(&_lock);
    NSArray<PFNotifEntry *> *snap = [_entries copy];
    os_unfair_lock_unlock(&_lock);
    for (PFNotifEntry *e in snap) {
        if (e->removed) continue;
        if (e->name && ![e->name isEqualToString:n.name]) continue;
        if (e->object && e->object != n.object) continue;
        if (e->block) {
            if (e->queue && e->queue != [NSOperationQueue currentQueue]) { void (^b)(NSNotification *) = e->block; [e->queue addOperationWithBlock:^{ b(n); }]; }
            else e->block(n);
        } else {
            id o = e->observer;
            if (o && e->sel) ((void (*)(id, SEL, id))objc_msgSend)(o, e->sel, n);
        }
    }
}
- (void)postNotificationName:(NSNotificationName)name object:(id)object { if (name) [self postNotification:[[NSNotification alloc] initWithName:name object:object userInfo:nil]]; }   /* a nil name posts nothing */
- (void)postNotificationName:(NSNotificationName)name object:(id)object userInfo:(NSDictionary *)ui { if (name) [self postNotification:[[NSNotification alloc] initWithName:name object:object userInfo:ui]]; }
- (void)removeObserver:(id)observer { [self removeObserver:observer name:nil object:nil]; }
- (void)removeObserver:(id)observer name:(NSNotificationName)name object:(id)object {
    if (observer == nil) return;
    os_unfair_lock_lock(&_lock);
    NSMutableArray *keep = [NSMutableArray array];
    for (PFNotifEntry *e in _entries) {
        BOOL match = (e == observer || e->observer == observer) && (!name || [e->name isEqualToString:name]) && (!object || e->object == object);
        if (match) e->removed = YES; else if (e->observer || e->block) [keep addObject:e];
    }
    _entries = keep;
    os_unfair_lock_unlock(&_lock);
}
@end
