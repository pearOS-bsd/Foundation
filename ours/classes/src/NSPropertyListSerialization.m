/* NSPropertyListSerialization.m -- see the header.  Copyright (c) pearOS contributors. BSD-2-Clause. */
#import "NSPropertyListSerialization.h"
#include <CoreFoundation/CoreFoundation.h>

@implementation NSPropertyListSerialization
+ (BOOL)propertyList:(id)plist isValidForFormat:(NSPropertyListFormat)format {
    return plist && CFPropertyListIsValid((__bridge CFPropertyListRef)plist, (CFPropertyListFormat)format);
}

+ (NSData *)dataWithPropertyList:(id)plist format:(NSPropertyListFormat)format options:(NSPropertyListWriteOptions)opt error:(NSError **)error {
    CFErrorRef cferr = NULL;
    CFDataRef d = CFPropertyListCreateData(kCFAllocatorDefault, (__bridge CFPropertyListRef)plist, (CFPropertyListFormat)format, opt, error ? &cferr : NULL);
    if (error) *error = (__bridge_transfer NSError *)cferr;
    return (__bridge_transfer NSData *)d;
}

+ (id)propertyListWithData:(NSData *)data options:(NSPropertyListReadOptions)opt format:(NSPropertyListFormat *)format error:(NSError **)error {
    if (data == nil) [NSException raise:NSInvalidArgumentException format:@"data parameter is nil"];
    CFErrorRef cferr = NULL; CFPropertyListFormat f = 0;
    CFPropertyListRef r = CFPropertyListCreateWithData(kCFAllocatorDefault, (__bridge CFDataRef)data, opt, &f, error ? &cferr : NULL);
    if (format && r) *format = (NSPropertyListFormat)f;   /* untouched on error */
    if (error) *error = (__bridge_transfer NSError *)cferr;
    return (__bridge_transfer id)r;
}

+ (NSInteger)writePropertyList:(id)plist toStream:(NSOutputStream *)stream format:(NSPropertyListFormat)format options:(NSPropertyListWriteOptions)opt error:(NSError **)error {
    CFErrorRef cferr = NULL;
    CFIndex n = CFPropertyListWrite((__bridge CFPropertyListRef)plist, (__bridge CFWriteStreamRef)stream, (CFPropertyListFormat)format, opt, error ? &cferr : NULL);
    if (error) *error = (__bridge_transfer NSError *)cferr;
    return n;
}

+ (id)propertyListWithStream:(NSInputStream *)stream options:(NSPropertyListReadOptions)opt format:(NSPropertyListFormat *)format error:(NSError **)error {
    CFErrorRef cferr = NULL; CFPropertyListFormat f = 0;
    CFPropertyListRef r = CFPropertyListCreateWithStream(kCFAllocatorDefault, (__bridge CFReadStreamRef)stream, 0, opt, &f, error ? &cferr : NULL);
    if (format && r) *format = (NSPropertyListFormat)f;   /* untouched on error */
    if (error) *error = (__bridge_transfer NSError *)cferr;
    return (__bridge_transfer id)r;
}

@end
