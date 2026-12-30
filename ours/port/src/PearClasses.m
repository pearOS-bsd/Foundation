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

@interface NSConcreteMutableAttributedString : NSMutableAttributedString
@end
@implementation NSConcreteMutableAttributedString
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

// LaunchServices sets a delegate on its connections (a private property of macOS); it is kept, nothing calls it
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
@interface NSMutableRLEArray : NSObject
@end
@implementation NSMutableRLEArray
@end
@interface NSEmojiCheckingResult : NSTextCheckingResult
@end
@implementation NSEmojiCheckingResult
@end
@interface NSTextCheckingKeyEvent : NSObject
@end
@implementation NSTextCheckingKeyEvent
@end
@interface NSZipFileArchive : NSObject
@end
@implementation NSZipFileArchive
@end
