/* NSMisc.m -- NSFileTypeForHFSTypeCode, NSHFSTypeOfFile, NSZoneMalloc, NSZoneFree,
 * NSURLSessionTransferSizeUnknown.  Behaviour measured on macOS 26.7.2.
 * Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <stdlib.h>
#include "pear_rename.h"
#include "NSHFSTypeTable.inc"
#ifdef __APPLE__
#include <sys/xattr.h>
#endif

const int64_t NSURLSessionTransferSizeUnknown = -1;

/* "'APPL'": the four bytes of the code between quotes, shown with the Mac OS Roman characters
 * (table).  Apple builds a C string, so a zero byte ends it: trailing zero bytes are dropped
 * (all four zero gives "''"); a zero byte before a non-zero one cuts the text there and the
 * closing quote is lost ("'A" for 41 00 42 00). */
NSString *NSFileTypeForHFSTypeCode(unsigned int code) {
    unsigned char b[4] = {(unsigned char)(code >> 24), (unsigned char)(code >> 16), (unsigned char)(code >> 8), (unsigned char)code};
    int n = 4;
    while (n > 0 && b[n - 1] == 0) n--;
    unichar c[6]; int k = 0;
    c[k++] = '\'';
    BOOL cut = NO;
    for (int i = 0; i < n; i++) { if (b[i] == 0) { cut = YES; break; } c[k++] = kHFSChar[b[i]]; }
    if (!cut) c[k++] = '\'';
    return [NSString stringWithCharacters:c length:(NSUInteger)k];
}

/* The type code in the Finder info (xattr com.apple.FinderInfo, first four bytes) of a
 * plain file; nil for a directory, a missing path or nil; "''" when there is none. */
NSString *NSHFSTypeOfFile(NSString *path) {
    if (path == nil || [path length] == 0) return nil;
    struct stat sb;
    if (stat([path fileSystemRepresentation], &sb) != 0 || !S_ISREG(sb.st_mode)) return nil;
    unsigned char fi[32] = {0};
#ifdef __APPLE__
    getxattr([path fileSystemRepresentation], "com.apple.FinderInfo", fi, sizeof fi, 0, 0);
#endif
    return NSFileTypeForHFSTypeCode((unsigned)fi[0] << 24 | (unsigned)fi[1] << 16 | (unsigned)fi[2] << 8 | fi[3]);
}

void *NSZoneMalloc(NSZone *zone, NSUInteger size) { (void)zone; return malloc(size); }
void NSZoneFree(NSZone *zone, void *ptr) { (void)zone; free(ptr); }
