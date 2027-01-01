// SPDX-License-Identifier: BSD-2-Clause
// What the frameworks Finder loads import from Foundation.  The functions are written from Apple's behaviour
// (macOS 26.7.2, decompiled); the classes are only the names and places in the hierarchy that loading needs.
#import <Foundation/Foundation.h>
#include <malloc/malloc.h>
#include <stdarg.h>
#include <objc/runtime.h>

NSString *const NSImageURLAttributeName = @"NSImageURL";
BOOL NSDeallocateZombies = NO;

// Allocation events are recorded only under the debugging switch that is off here.
void NSRecordAllocationEvent(int event, id object) {}

static const char *pearUnimplemented;
__attribute__((noreturn)) void NSUnimplemented_(const char *what) {
    pearUnimplemented = what;
    __builtin_trap();
}

void _NSRequestConcreteObject(id self, SEL selector) {
    [NSException raise:NSInvalidArgumentException
                format:@"*** initialization method -%s cannot be sent to an abstract object of class %@: Create a concrete instance!",
                       sel_getName(selector), NSStringFromClass([self class])];
}

NSString *_NSNewStringByAppendingStrings(NSZone *zone, NSString *first, ...) {
    NSMutableString *result = [[NSMutableString alloc] init];
    va_list list;
    va_start(list, first);
    for (NSString *string = first; string != nil; string = va_arg(list, NSString *)) [result appendString:string];
    va_end(list);
    NSString *copy = [result copy];
    [result release];
    return copy;
}

// errno of a file operation as the Cocoa error macOS makes of it
NSError *_NSErrorWithFilePathErrnoVariantAndExtraUserInfo(NSInteger error, id path, BOOL reading, NSString *variant,
                                                          NSDictionary *extra) {
    NSInteger code;
    if (reading) {
        code = error == EPERM || error == EACCES ? NSFileReadNoPermissionError
             : error == ENOENT ? NSFileReadNoSuchFileError
             : error == EFBIG ? NSFileReadTooLargeError
             : error == ENAMETOOLONG ? NSFileReadInvalidFileNameError : NSFileReadUnknownError;
    } else {
        code = error == EPERM || error == EACCES ? NSFileWriteNoPermissionError
             : error == ENOENT ? NSFileNoSuchFileError
             : error == EEXIST ? NSFileWriteFileExistsError
             : error == ENOSPC || error == EDQUOT ? NSFileWriteOutOfSpaceError
             : error == EROFS ? NSFileWriteVolumeReadOnlyError
             : error == ENAMETOOLONG ? NSFileWriteInvalidFileNameError : NSFileWriteUnknownError;
    }
    NSMutableDictionary *info = [NSMutableDictionary dictionary];
    info[NSUnderlyingErrorKey] = [NSError errorWithDomain:NSPOSIXErrorDomain code:error userInfo:nil];
    if (variant) info[@"NSUserStringVariant"] = @[variant];
    if (path) info[[path isKindOfClass:[NSURL class]] ? NSURLErrorKey : NSFilePathErrorKey] = path;
    [info addEntriesFromDictionary:extra ?: @{}];
    return [NSError errorWithDomain:NSCocoaErrorDomain code:code userInfo:info];
}

// CoreData asks for the observation info of several key paths at once: not done.
void *_NSKeyValueCreateImplicitObservationInfo(void) {
    [NSException raise:NSInternalInconsistencyException format:@"_NSKeyValueCreateImplicitObservationInfo is not implemented"];
    return NULL;
}

#define PEAR_NAME_ONLY(name) \
    @interface name : NSObject \
    @end \
    @implementation name \
    @end

PEAR_NAME_ONLY(_NSAttributedStringGrammarInflection)
PEAR_NAME_ONLY(_NSAuxiliaryUndoManagerReference)
PEAR_NAME_ONLY(_NSLocalizedStringResource)
PEAR_NAME_ONLY(_NSStringFormattingOptions)
PEAR_NAME_ONLY(NSFileProviderService)
PEAR_NAME_ONLY(NSItemRepresentationLoadResult)
PEAR_NAME_ONLY(NSObservableKeyPath)
PEAR_NAME_ONLY(NSObserverKeyPath)

@interface NSConcreteAttributedString : NSAttributedString {
    CFAttributedStringRef _string;
}
@end
@implementation NSConcreteAttributedString
- (instancetype)initWithString:(NSString *)string attributes:(NSDictionary *)attributes {
    _string = CFAttributedStringCreate(NULL, (CFStringRef)(string ?: @""), (CFDictionaryRef)attributes);
    return self;
}
- (instancetype)init { return [self initWithString:@"" attributes:nil]; }
- (instancetype)initWithString:(NSString *)string { return [self initWithString:string attributes:nil]; }
- (instancetype)initWithAttributedString:(NSAttributedString *)other {
    CFMutableAttributedStringRef copy = CFAttributedStringCreateMutable(NULL, 0);
    CFAttributedStringReplaceString(copy, CFRangeMake(0, 0), (CFStringRef)other.string);
    for (NSRange range = NSMakeRange(0, 0); NSMaxRange(range) < other.length;) {
        NSDictionary *attributes = [other attributesAtIndex:NSMaxRange(range) effectiveRange:&range];
        CFAttributedStringSetAttributes(copy, CFRangeMake(range.location, range.length), (CFDictionaryRef)attributes, true);
    }
    _string = copy;
    return self;
}
- (void)dealloc {
    if (_string) CFRelease(_string);
    [super dealloc];
}
- (NSString *)string { return (NSString *)CFAttributedStringGetString(_string); }
- (NSDictionary *)attributesAtIndex:(NSUInteger)index effectiveRange:(NSRangePointer)range {
    if (index >= (NSUInteger)CFAttributedStringGetLength(_string))
        [NSException raise:NSRangeException format:@"index %lu out of bounds", (unsigned long)index];
    CFRange found;
    NSDictionary *attributes = (NSDictionary *)CFAttributedStringGetAttributes(_string, index, &found);
    if (range) *range = NSMakeRange(found.location, found.length);
    return attributes;
}
@end

// A dispatch data object is handed out as NSData (-[NSFileHandle readDataUpToLength:error:]); macOS makes it a subclass
// of NSData.  It is immutable: a copy is the object.
static id pearSelf(id self, SEL _cmd, void *zone) { return [self retain]; }

__attribute__((constructor)) static void pearDispatchData(void) {
    Class data = objc_getClass("OS_dispatch_data");
    if (data == Nil) return;
    class_setSuperclass(data, [NSData class]);
    class_addMethod(data, @selector(copyWithZone:), (IMP)pearSelf, "@@:^v");
}
