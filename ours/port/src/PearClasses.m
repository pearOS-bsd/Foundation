// SPDX-License-Identifier: BSD-2-Clause
// Classes of Apple's Foundation that frameworks of the system subclass: an image with such a subclass does not load
// without its superclass (tests/programs found them).  The classes are there with their place in the hierarchy; what
// is particular to them on macOS is not done.
#import <Foundation/Foundation.h>
#include <objc/runtime.h>

@interface NSObservationSource : NSObject {
    void *_pearReserved[4];
}
@end
@implementation NSObservationSource
@end

@interface NSCompletionCheckingResult : NSTextCheckingResult
@end
@implementation NSCompletionCheckingResult
@end

// The concrete mutable attributed string UIFoundation's text storage is built on: the primitives, over one of
// CoreFoundation's.  A subclass overrides them and calls through.  Every change is told to edited:range:changeInLength:
// as on macOS (mask 1: attributes, 2: characters, both for an attributed replacement): it does nothing here, and
// UIFoundation's notifying subclass hands it to the text storage, which moves the insertion point by it.
@interface NSConcreteMutableAttributedString : NSMutableAttributedString {
    CFMutableAttributedStringRef _storage;
    BOOL _needsIntents;
}
@end
@implementation NSConcreteMutableAttributedString
- (instancetype)initWithString:(NSString *)string attributes:(NSDictionary *)attributes {
    _storage = CFAttributedStringCreateMutable(NULL, 0);
    if (string.length) {
        CFAttributedStringReplaceString(_storage, CFRangeMake(0, 0), (CFStringRef)string);
        if (attributes) CFAttributedStringSetAttributes(_storage, CFRangeMake(0, string.length), (CFDictionaryRef)attributes, true);
        [self edited:2 range:NSMakeRange(0, 0) changeInLength:string.length];
    }
    return self;
}
- (void)edited:(NSUInteger)mask range:(NSRange)range changeInLength:(NSInteger)delta {}
- (BOOL)_mayRequireIntentResolution { return _needsIntents; }
- (void)_markRequiringIntentResolution { _needsIntents = YES; }
- (void)_markIntentsResolved { _needsIntents = NO; }
- (instancetype)init { return [self initWithString:@"" attributes:nil]; }
- (instancetype)initWithString:(NSString *)string { return [self initWithString:string attributes:nil]; }
- (instancetype)initWithAttributedString:(NSAttributedString *)other {
    _storage = CFAttributedStringCreateMutable(NULL, 0);
    [self pearReplace:NSMakeRange(0, 0) with:other];
    return self;
}
- (void)pearReplace:(NSRange)replaced with:(NSAttributedString *)other {
    NSString *string = [[other.string copy] autorelease];
    CFAttributedStringReplaceString(_storage, CFRangeMake(replaced.location, replaced.length), (CFStringRef)(string ?: @""));
    NSUInteger length = string.length;
    for (NSRange range = NSMakeRange(0, 0); NSMaxRange(range) < length;) {
        NSDictionary *attributes = [other attributesAtIndex:NSMaxRange(range) effectiveRange:&range];
        CFAttributedStringSetAttributes(_storage, CFRangeMake(replaced.location + range.location, range.length),
                                        (CFDictionaryRef)attributes, true);
    }
}
- (void)replaceCharactersInRange:(NSRange)range withAttributedString:(NSAttributedString *)other {
    // a subclass with primitives of its own gets the change through them
    if ([self methodForSelector:@selector(replaceCharactersInRange:withString:)] !=
        [NSConcreteMutableAttributedString instanceMethodForSelector:@selector(replaceCharactersInRange:withString:)]) {
        [super replaceCharactersInRange:range withAttributedString:other];
        return;
    }
    [self pearReplace:range with:other];
    [self edited:3 range:range changeInLength:(NSInteger)other.length - (NSInteger)range.length];
}
- (void)deleteCharactersInRange:(NSRange)range {
    [self replaceCharactersInRange:range withAttributedString:[[[NSAttributedString alloc] initWithString:@""] autorelease]];
}
- (void)dealloc {
    if (_storage) CFRelease(_storage);
    [super dealloc];
}
- (NSUInteger)length { return CFAttributedStringGetLength(_storage); }
- (NSString *)string { return (NSString *)CFAttributedStringGetString(_storage); }
- (NSDictionary *)attributesAtIndex:(NSUInteger)index effectiveRange:(NSRangePointer)range {
    if (index >= self.length) [NSException raise:NSRangeException format:@"index %lu out of bounds", (unsigned long)index];
    CFRange found;
    NSDictionary *attributes = (NSDictionary *)CFAttributedStringGetAttributes(_storage, index, &found);
    if (range) *range = NSMakeRange(found.location, found.length);
    return attributes;
}
- (void)replaceCharactersInRange:(NSRange)range withString:(NSString *)string {
    NSInteger delta = (NSInteger)string.length - (NSInteger)range.length;
    CFAttributedStringReplaceString(_storage, CFRangeMake(range.location, range.length), (CFStringRef)string);
    [self edited:2 range:range changeInLength:delta];
}
- (void)setAttributes:(NSDictionary *)attributes range:(NSRange)range {
    CFAttributedStringSetAttributes(_storage, CFRangeMake(range.location, range.length),
                                    (CFDictionaryRef)(attributes ?: @{}), true);
    if (range.length)
        [self edited:1 range:range changeInLength:0];
}
@end

@interface NSPinyinString : NSString {
    NSString *_string;
}
@end
@implementation NSPinyinString
- (instancetype)initWithCharacters:(const unichar *)characters length:(NSUInteger)length {
    _string = [[NSString alloc] initWithCharacters:characters length:length];
    return self;
}
- (NSUInteger)length { return _string.length; }
- (unichar)characterAtIndex:(NSUInteger)index { return [_string characterAtIndex:index]; }
- (void)dealloc {
    [_string release];
    [super dealloc];
}
@end

@interface _NSDispatchData : NSData
@end
@implementation _NSDispatchData
@end

// the private delegate of a connection (LaunchServices and ViewBridge set one); NSXPCConnection.m calls it
@interface NSXPCConnection (PearDelegate)
@end
@implementation NSXPCConnection (PearDelegate)
- (id)delegate { return objc_getAssociatedObject(self, @selector(delegate)); }
- (void)setDelegate:(id)delegate {
    objc_setAssociatedObject(self, @selector(delegate), delegate, OBJC_ASSOCIATION_ASSIGN);
}
@end

#include <pthread.h>
#include <dlfcn.h>
#include <sys/errno.h>
#include <unistd.h>

// a readers/writer lock; frameworks of the system add categories to it
@interface NSMultiReadUniWriteLock : NSObject <NSLocking> {
    pthread_rwlock_t *_lock;
    NSString *_name;
}
@end
@implementation NSMultiReadUniWriteLock
- (instancetype)init {
    _lock = calloc(1, sizeof *_lock);
    pthread_rwlock_init(_lock, NULL);
    return self;
}
- (void)dealloc {
    pthread_rwlock_destroy(_lock);
    free(_lock);
    [_name release];
    [super dealloc];
}
- (NSString *)name { return _name; }
- (void)setName:(NSString *)name {
    if (name == _name) return;
    [_name release];
    _name = [name copy];
}
- (void)lockForReading { pthread_rwlock_rdlock(_lock); }
- (void)lockForWriting { pthread_rwlock_wrlock(_lock); }
- (void)lock { [self lockForWriting]; }
- (void)unlock { pthread_rwlock_unlock(_lock); }
- (BOOL)tryLockForReading { return pthread_rwlock_tryrdlock(_lock) == 0; }
- (BOOL)tryLockForWriting { return pthread_rwlock_trywrlock(_lock) == 0; }
static BOOL lockBefore(int (*attempt)(pthread_rwlock_t *), pthread_rwlock_t *lock, NSDate *limit) {
    for (;;) {
        if (attempt(lock) == 0) return YES;
        if (limit.timeIntervalSinceNow <= 0) return NO;
        usleep(1000);
    }
}
- (BOOL)lockForReadingBeforeDate:(NSDate *)limit { return lockBefore(pthread_rwlock_tryrdlock, _lock, limit); }
- (BOOL)lockForWritingBeforeDate:(NSDate *)limit { return lockBefore(pthread_rwlock_trywrlock, _lock, limit); }
@end

// The framework of that name, opened for the frameworks that link others only when they are used (UIFoundation's
// readers, for one); inside another framework when that one is named
void *_NSSoftLinkingLoadFramework(NSString *umbrella, NSString *name) {
    NSArray *folders = umbrella
        ? @[ [NSString stringWithFormat:@"/System/Library/Frameworks/%@.framework/Frameworks", umbrella],
             [NSString stringWithFormat:@"/System/Library/PrivateFrameworks/%@.framework/Frameworks", umbrella] ]
        : @[ @"/System/Library/Frameworks", @"/System/Library/PrivateFrameworks" ];
    for (NSString *folder in folders) {
        NSString *path = [NSString stringWithFormat:@"%@/%@.framework/%@", folder, name, name];
        void *image = dlopen(path.fileSystemRepresentation, RTLD_LAZY | RTLD_FIRST);
        if (image) return image;
    }
    NSLog(@"_NSSoftLinkingLoadFramework: no framework %@", name);
    return NULL;
}

// private to macOS's handoff machinery: the delegate is kept, nothing calls it
@interface NSUserActivity (PearDelegate)
@end
@implementation NSUserActivity (PearDelegate)
- (void)_setFrameworkDelegate:(id)delegate {
    objc_setAssociatedObject(self, @selector(_frameworkDelegate), delegate, OBJC_ASSOCIATION_ASSIGN);
}
- (id)_frameworkDelegate { return objc_getAssociatedObject(self, @selector(_frameworkDelegate)); }
@end

// classes AppKit and UIFoundation name; loaded, their own behaviour not written yet
@interface NSBigMutableString : NSMutableString
@end
@implementation NSBigMutableString
@end
// An array of objects stored as runs: an object and how many places in a row it fills (TextKit keeps layout
// fragments by character range in one).  Neighbouring runs join when they hold the very same object.
typedef struct {
    NSUInteger length;
    id object;
} PearRun;

@interface NSRLEArray : NSObject <NSCopying, NSMutableCopying> {
    @public
    PearRun *_runs;
    NSUInteger _used, _room, _count;
}
@end

static void splice(NSRLEArray *a, NSRange range, id object, NSUInteger length, BOOL insert) {
    NSRange r = range;
    if (insert) r.length = 0;
    if (NSMaxRange(r) > a->_count) [NSException raise:NSRangeException format:@"NSMutableRLEArray: Out of bounds"];
    PearRun *out = malloc((a->_used + 3) * sizeof(PearRun));
    NSUInteger used = 0, at = 0;
#define PUT(n, o) do { \
        if ((n) == 0) break; \
        if (used && out[used - 1].object == (o)) out[used - 1].length += (n); \
        else out[used++] = (PearRun){(n), [(o) retain]}; \
    } while (0)
    for (NSUInteger i = 0; i < a->_used; i++) {
        NSUInteger end = at + a->_runs[i].length;
        if (at < r.location) PUT(MIN(end, r.location) - at, a->_runs[i].object);
        at = end;
    }
    PUT(length, object);
    at = 0;
    for (NSUInteger i = 0; i < a->_used; i++) {
        NSUInteger end = at + a->_runs[i].length;
        if (end > NSMaxRange(r)) PUT(end - MAX(at, NSMaxRange(r)), a->_runs[i].object);
        at = end;
    }
#undef PUT
    for (NSUInteger i = 0; i < a->_used; i++) [a->_runs[i].object release];
    free(a->_runs);
    a->_runs = out;
    a->_used = used;
    a->_count = a->_count - r.length + length;
}

@implementation NSRLEArray
- (void)dealloc {
    for (NSUInteger i = 0; i < _used; i++) [_runs[i].object release];
    free(_runs);
    [super dealloc];
}
- (NSUInteger)count { return _count; }
- (id)objectAtIndex:(NSUInteger)index effectiveRange:(NSRange *)range runIndex:(NSUInteger *)runIndex {
    NSUInteger at = 0;
    for (NSUInteger i = 0; i < _used; i++) {
        if (index < at + _runs[i].length) {
            if (range) *range = NSMakeRange(at, _runs[i].length);
            if (runIndex) *runIndex = i;
            return _runs[i].object;
        }
        at += _runs[i].length;
    }
    [NSException raise:NSRangeException format:@"NSMutableRLEArray objectAtIndex:effectiveRange:: Out of bounds"];
    return nil;
}
- (id)objectAtIndex:(NSUInteger)index effectiveRange:(NSRange *)range {
    return [self objectAtIndex:index effectiveRange:range runIndex:NULL];
}
- (id)objectAtRunIndex:(NSUInteger)index length:(NSUInteger *)length {
    if (index >= _used) [NSException raise:NSRangeException format:@"NSRLEArray objectAtRunIndex:length:: Out of bounds"];
    if (length) *length = _runs[index].length;
    return _runs[index].object;
}
- (id)copyWith:(Class)cls {
    NSRLEArray *copy = [[cls alloc] init];
    for (NSUInteger i = 0; i < _used; i++) splice(copy, NSMakeRange(copy->_count, 0), _runs[i].object, _runs[i].length, NO);
    return copy;
}
- (id)copyWithZone:(NSZone *)zone { return [self copyWith:[NSRLEArray class]]; }
- (id)mutableCopyWithZone:(NSZone *)zone { return [self copyWith:NSClassFromString(@"NSMutableRLEArray")]; }
@end

@interface NSMutableRLEArray : NSRLEArray
@end
@implementation NSMutableRLEArray
- (void)insertObject:(id)object range:(NSRange)range { splice(self, range, object, range.length, YES); }
- (void)deleteObjectsInRange:(NSRange)range { if (range.length) splice(self, range, nil, 0, NO); }
- (void)replaceObjectsInRange:(NSRange)range withObject:(id)object length:(NSUInteger)length {
    if (range.length) splice(self, range, object, length, NO);
}
- (void)_setBlockCapacity:(NSUInteger)capacity {}
@end
@interface NSEmojiCheckingResult : NSTextCheckingResult
@end
@implementation NSEmojiCheckingResult
@end
@interface NSZipFileArchive : NSObject
@end
@implementation NSZipFileArchive
@end

// named by the localized number format attribute; no behaviour yet
@interface NSLocalizedNumberFormatRule : NSObject
@end
@implementation NSLocalizedNumberFormatRule
@end
