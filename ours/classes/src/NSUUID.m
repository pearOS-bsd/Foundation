/* NSUUID.m -- see NSUUID.h.  Copyright (c) pearOS contributors. BSD-2-Clause. */
#import "NSUUID.h"
#include <string.h>
#include <stdlib.h>
#include <stdio.h>
#include <fcntl.h>
#include <unistd.h>

static void pfRandom(void *p, size_t n) {
    int fd = open("/dev/urandom", O_RDONLY);
    ssize_t got = fd >= 0 ? read(fd, p, n) : -1;
    if (fd >= 0) close(fd);
    if (got != (ssize_t)n) for (size_t i = 0; i < n; i++) ((unsigned char *)p)[i] = (unsigned char)rand();
}

@implementation NSUUID
+ (instancetype)UUID { return [[self alloc] init]; }
- (instancetype)init {   /* random: version 4, variant 10 */
    self = [super init];
    if (self) { pfRandom(_b, 16); _b[6] = (_b[6] & 0x0f) | 0x40; _b[8] = (_b[8] & 0x3f) | 0x80; }
    return self;
}
- (instancetype)initWithUUIDBytes:(const uuid_t)bytes {
    self = [super init];
    if (self) { if (bytes) memcpy(_b, bytes, 16); else memset(_b, 0, 16); }
    return self;
}
static int hexv(int c) { return c >= '0' && c <= '9' ? c - '0' : c >= 'a' && c <= 'f' ? c - 'a' + 10 : c >= 'A' && c <= 'F' ? c - 'A' + 10 : -1; }
- (instancetype)initWithUUIDString:(NSString *)string {
    const char *s = [string UTF8String];
    if (!s || strlen(s) != 36) return nil;
    uuid_t out; int o = 0;
    for (int i = 0; i < 36; i++) {
        if (i == 8 || i == 13 || i == 18 || i == 23) { if (s[i] != '-') return nil; continue; }
        int h = hexv((unsigned char)s[i]), l;
        if (h < 0) return nil;
        l = hexv((unsigned char)s[++i]);
        if (l < 0 || i == 8 || i == 13 || i == 18 || i == 23) return nil;
        out[o++] = (unsigned char)(h << 4 | l);
    }
    return [self initWithUUIDBytes:out];
}
- (void)getUUIDBytes:(uuid_t)u { memcpy(u, _b, 16); }
- (NSString *)UUIDString {
    return [NSString stringWithFormat:@"%02X%02X%02X%02X-%02X%02X-%02X%02X-%02X%02X-%02X%02X%02X%02X%02X%02X",
            _b[0], _b[1], _b[2], _b[3], _b[4], _b[5], _b[6], _b[7], _b[8], _b[9], _b[10], _b[11], _b[12], _b[13], _b[14], _b[15]];
}
- (NSComparisonResult)compare:(NSUUID *)o {
    int c = memcmp(_b, o->_b, 16);
    return c < 0 ? NSOrderedAscending : c > 0 ? NSOrderedDescending : NSOrderedSame;
}
- (BOOL)isEqual:(id)o { return o == self || ([o isKindOfClass:[NSUUID class]] && memcmp(_b, ((NSUUID *)o)->_b, 16) == 0); }
- (NSUInteger)hash { NSUInteger h; memcpy(&h, _b, sizeof h); NSUInteger g; memcpy(&g, _b + 8, sizeof g); return h ^ g; }
- (id)copyWithZone:(NSZone *)z { return self; }
- (NSString *)description { return [self UUIDString]; }
+ (BOOL)supportsSecureCoding { return YES; }
- (void)encodeWithCoder:(NSCoder *)c { [c encodeBytes:_b length:16 forKey:@"NS.uuidbytes"]; }
- (instancetype)initWithCoder:(NSCoder *)c {
    NSUInteger n = 0; const uint8_t *p = [c decodeBytesForKey:@"NS.uuidbytes" returnedLength:&n];
    uuid_t z = {0};
    return [self initWithUUIDBytes:(p && n >= 16) ? p : z];
}
@end
