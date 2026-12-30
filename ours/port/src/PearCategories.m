// SPDX-License-Identifier: BSD-2-Clause
// Methods macOS's Foundation adds to classes that CoreFoundation owns (tools/measure/categories.m lists them), in the
// order programs use them.  tests/parity (categories section) compares them with Apple's.
#import <Foundation/Foundation.h>
#include <CoreFoundation/CoreFoundation.h>
#include <objc/runtime.h>

// --- property lists as files ----------------------------------------------------------------------------------------

static id readPropertyList(NSURL *url, Class wanted, BOOL mutableContainers, NSError **error) {
    NSData *data = [NSData dataWithContentsOfURL:url options:0 error:error];
    if (!data) return nil;
    id plist = [NSPropertyListSerialization propertyListWithData:data
                                                         options:mutableContainers ? NSPropertyListMutableContainers : NSPropertyListImmutable
                                                          format:NULL error:error];
    if (plist && ![plist isKindOfClass:wanted]) {
        if (error) *error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSPropertyListReadCorruptError userInfo:nil];
        return nil;
    }
    return plist;
}

static BOOL writePropertyList(id object, NSURL *url, BOOL atomically, NSError **error) {
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:object format:NSPropertyListXMLFormat_v1_0 options:0
                                                              error:error];
    return data && [data writeToURL:url options:atomically ? NSDataWritingAtomic : 0 error:error];
}

// -init... on the placeholder of a container class: the object read is returned instead, retained
#define CONTENTS(cls, Short, mutable) \
    - (instancetype)initWithContentsOfFile:(NSString *)path { \
        id read = path ? readPropertyList([NSURL fileURLWithPath:path], [cls class], mutable, NULL) : nil; \
        [self release]; \
        return (id)[read retain]; \
    } \
    - (instancetype)initWithContentsOfURL:(NSURL *)url { \
        id read = url ? readPropertyList(url, [cls class], mutable, NULL) : nil; \
        [self release]; \
        return (id)[read retain]; \
    } \
    + (instancetype)Short##WithContentsOfFile:(NSString *)path { \
        return path ? readPropertyList([NSURL fileURLWithPath:path], [cls class], mutable, NULL) : nil; \
    } \
    + (instancetype)Short##WithContentsOfURL:(NSURL *)url { \
        return url ? readPropertyList(url, [cls class], mutable, NULL) : nil; \
    }

#define WRITING \
    - (BOOL)writeToFile:(NSString *)path atomically:(BOOL)atomically { \
        return path && writePropertyList(self, [NSURL fileURLWithPath:path], atomically, NULL); \
    } \
    - (BOOL)writeToURL:(NSURL *)url atomically:(BOOL)atomically { return writePropertyList(self, url, atomically, NULL); } \
    - (BOOL)writeToURL:(NSURL *)url error:(NSError **)error { return writePropertyList(self, url, YES, error); }

@implementation NSArray (PearPropertyList)
CONTENTS(NSArray, array, NO)
WRITING
+ (instancetype)arrayWithContentsOfURL:(NSURL *)url error:(NSError **)error {
    return readPropertyList(url, [NSArray class], NO, error);
}
- (NSData *)sortedArrayHint { return nil; }
- (NSArray *)sortedArrayUsingFunction:(NSInteger (*)(id, id, void *))comparator context:(void *)context hint:(NSData *)hint {
    return [self sortedArrayUsingFunction:comparator context:context];
}
@end

@implementation NSMutableArray (PearPropertyList)
CONTENTS(NSMutableArray, array, YES)
@end

@implementation NSDictionary (PearPropertyList)
CONTENTS(NSDictionary, dictionary, NO)
WRITING
- (instancetype)initWithContentsOfURL:(NSURL *)url error:(NSError **)error {
    id read = readPropertyList(url, [NSDictionary class], NO, error);
    [self release];
    return (id)[read retain];
}
+ (instancetype)dictionaryWithContentsOfURL:(NSURL *)url error:(NSError **)error {
    return readPropertyList(url, [NSDictionary class], NO, error);
}
@end

@implementation NSMutableDictionary (PearPropertyList)
CONTENTS(NSMutableDictionary, dictionary, YES)
- (instancetype)initWithContentsOfURL:(NSURL *)url error:(NSError **)error {
    id read = readPropertyList(url, [NSDictionary class], YES, error);
    [self release];
    return (id)[read retain];
}
@end

// --- numbers --------------------------------------------------------------------------------------------------------

// for subclasses of NSNumber that give -objCType and -getValue: (CoreFoundation's numbers have their own accessors)
static double asDouble(NSNumber *n) {
    union { char c; unsigned char C; short s; unsigned short S; int i; unsigned I; long l; unsigned long L;
            long long q; unsigned long long Q; float f; double d; BOOL B; } v = {0};
    [n getValue:&v];
    switch (*n.objCType) {
        case 'c': return v.c;
        case 'C': return v.C;
        case 's': return v.s;
        case 'S': return v.S;
        case 'i': return v.i;
        case 'I': return v.I;
        case 'l': return v.l;
        case 'L': return v.L;
        case 'q': return v.q;
        case 'Q': return v.Q;
        case 'f': return v.f;
        case 'B': return v.B;
        default: return v.d;
    }
}

static long long asInteger(NSNumber *n) {
    if (*n.objCType == 'q' || *n.objCType == 'Q' || *n.objCType == 'l' || *n.objCType == 'L') {
        long long v = 0;
        [n getValue:&v];
        return v;
    }
    return (long long)asDouble(n);
}

@implementation NSNumber (PearAccessors)
- (BOOL)boolValue { return asDouble(self) != 0; }
- (char)charValue { return (char)asInteger(self); }
- (unsigned char)unsignedCharValue { return (unsigned char)asInteger(self); }
- (short)shortValue { return (short)asInteger(self); }
- (unsigned short)unsignedShortValue { return (unsigned short)asInteger(self); }
- (int)intValue { return (int)asInteger(self); }
- (unsigned int)unsignedIntValue { return (unsigned int)asInteger(self); }
- (long)longValue { return (long)asInteger(self); }
- (unsigned long)unsignedLongValue { return (unsigned long)asInteger(self); }
- (long long)longLongValue { return asInteger(self); }
- (unsigned long long)unsignedLongLongValue { return (unsigned long long)asInteger(self); }
- (float)floatValue { return (float)asDouble(self); }
- (double)doubleValue { return asDouble(self); }
- (NSString *)descriptionWithLocale:(id)locale {
    if (!locale) return self.stringValue;
    NSNumberFormatter *f = [[[NSNumberFormatter alloc] init] autorelease];
    f.locale = locale;
    f.numberStyle = NSNumberFormatterDecimalStyle;
    f.usesGroupingSeparator = NO;
    f.maximumFractionDigits = 17;
    return [f stringFromNumber:self];
}
@end

// --- character sets -------------------------------------------------------------------------------------------------

@implementation NSCharacterSet (PearCount)
- (NSUInteger)count {
    NSUInteger n = 0;
    for (uint8_t plane = 0; plane <= 16; plane++) {
        if (![self hasMemberInPlane:plane]) continue;
        for (UTF32Char c = (UTF32Char)plane << 16; c < ((UTF32Char)plane + 1) << 16; c++)
            if ([self longCharacterIsMember:c]) n++;
    }
    return n;
}
- (BOOL)isEmpty {
    for (uint8_t plane = 0; plane <= 16; plane++)
        if ([self hasMemberInPlane:plane]) return NO;
    return YES;
}
@end

// --- strings --------------------------------------------------------------------------------------------------------

@implementation NSString (PearOld)
- (instancetype)initWithCString:(const char *)bytes {
    return [self initWithCString:bytes encoding:[NSString defaultCStringEncoding]];
}
- (instancetype)initWithCString:(const char *)bytes length:(NSUInteger)length {
    return [self initWithBytes:bytes length:length encoding:[NSString defaultCStringEncoding]];
}
- (instancetype)initWithCStringNoCopy:(char *)bytes length:(NSUInteger)length freeWhenDone:(BOOL)freeBytes {
    return [self initWithBytesNoCopy:bytes length:length encoding:[NSString defaultCStringEncoding] freeWhenDone:freeBytes];
}
- (NSDecimal)decimalValue { return [NSDecimalNumber decimalNumberWithString:self].decimalValue; }
@end

@implementation NSMutableString (PearOld)
- (void)replaceCharactersInRange:(NSRange)range withCharacters:(const unichar *)characters length:(NSUInteger)length {
    [self replaceCharactersInRange:range withString:[NSString stringWithCharacters:characters length:length]];
}
- (void)appendCharacters:(const unichar *)characters length:(NSUInteger)length {
    [self appendString:[NSString stringWithCharacters:characters length:length]];
}
@end

// --- timers, null ---------------------------------------------------------------------------------------------------

@implementation NSTimer (PearOrder)
- (NSInteger)order { return CFRunLoopTimerGetOrder((CFRunLoopTimerRef)self); }
@end

@implementation NSNull (PearCoding)
- (instancetype)initWithCoder:(NSCoder *)coder {
    [self release];
    return (id)[[NSNull null] retain];
}
- (void)encodeWithCoder:(NSCoder *)coder { }
+ (BOOL)supportsSecureCoding { return YES; }
@end

// AppKit gives number formatters the red of its colours (for negative values shown in red)
static id defaultRedColor;

@implementation NSNumberFormatter (PearRedColor)
+ (void)_setDefaultRedColor:(id)color {
    if (color != defaultRedColor) {
        [defaultRedColor release];
        defaultRedColor = [color retain];
    }
}
+ (id)_defaultRedColor { return defaultRedColor; }
@end

// no iCloud yet: no process has a ubiquity container
@implementation NSFileManager (PearUbiquity)
- (BOOL)_processHasUbiquityContainerEntitlement { return NO; }
@end

// the one of `languages` that suits the preferred ones best; nil when none has the language of a preferred one
@implementation NSLocale (PearMostPreferred)
+ (NSString *)mostPreferredLanguageOf:(NSArray *)languages withPreferredLanguages:(NSArray *)preferred
                             forUsage:(NSUInteger)usage options:(NSUInteger)options {
    for (NSString *wanted in preferred ?: [NSLocale preferredLanguages]) {
        NSString *language = [[wanted componentsSeparatedByCharactersInSet:
                                  [NSCharacterSet characterSetWithCharactersInString:@"-_"]] firstObject];
        for (NSString *candidate in languages) {
            NSString *other = [[candidate componentsSeparatedByCharactersInSet:
                                   [NSCharacterSet characterSetWithCharactersInString:@"-_"]] firstObject];
            if ([other isEqualToString:language])
                return [[NSBundle preferredLocalizationsFromArray:languages forPreferences:@[ wanted ]] firstObject] ?: candidate;
        }
    }
    return nil;
}
@end

// manual observation changes of a key path (AppKit's controllers): the observers ask the object for the values
@implementation NSObject (PearNotifyObservers)
- (void)_notifyObserversForKeyPath:(NSString *)path change:(NSDictionary *)change {
    // NSObject's own: NSController's willChange and didChange come back here
    static SEL will, did;
    will = @selector(willChangeValueForKey:);
    did = @selector(didChangeValueForKey:);
    ((void (*)(id, SEL, NSString *))class_getMethodImplementation([NSObject class], will))(self, will, path);
    ((void (*)(id, SEL, NSString *))class_getMethodImplementation([NSObject class], did))(self, did, path);
}
- (void)_notifyObserversOfChangeFromValuesForKeys:(NSDictionary *)from toValuesForKeys:(NSDictionary *)to {
    NSMutableSet *keys = [NSMutableSet setWithArray:from.allKeys ?: @[]];
    [keys addObjectsFromArray:to.allKeys ?: @[]];
    for (NSString *key in keys) [self _notifyObserversForKeyPath:key change:nil];
}
@end

@implementation NSBundle (PearLocalization)
- (NSString *)localizedStringForKey:(NSString *)key value:(NSString *)value table:(NSString *)table
                       localization:(NSString *)localization {
    if (localization) {
        NSString *path = [self pathForResource:table.length ? table : @"Localizable" ofType:@"strings" inDirectory:nil
                               forLocalization:localization];
        NSString *found = path ? [NSDictionary dictionaryWithContentsOfFile:path][key] : nil;
        if (found) return found;
    }
    return [self localizedStringForKey:key value:value table:table];
}
@end

// a file read that refuses more than `maxLength` bytes (LaunchServices' database seed)
@implementation NSData (PearMaxLength)
+ (instancetype)dataWithContentsOfURL:(NSURL *)url options:(NSDataReadingOptions)options maxLength:(NSUInteger)maxLength
                                error:(NSError **)error {
    NSNumber *size = nil;
    if (url.isFileURL && [url getResourceValue:&size forKey:NSURLFileSizeKey error:NULL] && size.unsignedIntegerValue > maxLength) {
        if (error) *error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileReadTooLargeError userInfo:@{ NSURLErrorKey : url }];
        return nil;
    }
    return [self dataWithContentsOfURL:url options:options error:error];
}
@end
