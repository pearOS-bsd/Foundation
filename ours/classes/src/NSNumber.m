/* NSNumber.m -- see NSNumber.h.  Copyright (c) pearOS contributors. BSD-2-Clause. */
#import "NSNumber.h"
#include <math.h>
#include <float.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef __int128 pfI128;
static inline BOOL pfIsFloat(char t) { return t == 'f' || t == 'd'; }
static inline BOOL pfIsUnsigned64(const NSNumber *n) { return n->_type == 'Q' || (n->_type == 'I' && 0); }
/* value of an integer number as a 128 bit integer */
static pfI128 pfInt128(const NSNumber *n) {
    if (n->_type == 'Q') return (pfI128)n->_v.u;
    return (pfI128)n->_v.s;
}
static double pfDouble(const NSNumber *n) {
    if (n->_type == 'f') return (double)n->_v.f;
    if (n->_type == 'd') return n->_v.d;
    if (n->_type == 'Q') return (double)n->_v.u;
    return (double)n->_v.s;
}
/* the conversions of CFNumberGetValue: an integer to a narrower integer is cut (compat behaviour), a float is clamped to the target's range */
#define PF_CLAMP(T, MIN, MAX) do { \
    if (pfIsFloat(n->_type)) { double d = pfDouble(n); return (d < (double)(MIN)) ? (T)(MIN) : ((double)(MAX) < d) ? (T)(MAX) : (T)d; } \
    return (T)(n->_type == 'Q' ? (int64_t)n->_v.u : n->_v.s); } while (0)
static inline int64_t pfI64(const NSNumber *n) {
    if (pfIsFloat(n->_type)) { double d = pfDouble(n); return (d < -9223372036854775808.0) ? INT64_MIN : (9223372036854775807.0 <= d) ? INT64_MAX : (int64_t)d; }
    return n->_type == 'Q' ? (int64_t)n->_v.u : n->_v.s;
}

/* the hash of a double as CoreFoundation makes it (see NSDate.m) */
static NSUInteger pfD2U(double x) {
    if (x >= 9223372036854775808.0) return (NSUInteger)x;
    if (x > -9223372036854775808.0) return (NSUInteger)(long long)x;
    return (NSUInteger)0x8000000000000000ULL;
}
static NSUInteger pfHashDouble(double v) {
    double d = v < 0 ? -v : v;
    double dInt = floor(d + 0.5);
    NSUInteger integral = 2654435761U * (NSUInteger)fmod(dInt, (double)ULONG_MAX);
    return (NSUInteger)(integral + pfD2U((d - dInt) * (double)ULONG_MAX));
}

@implementation NSNumber
- (instancetype)pfInitType:(char)t s:(int64_t)s { _type = t; _v.s = s; return self; }
- (instancetype)initWithChar:(char)v { return [self pfInitType:'c' s:v]; }
- (instancetype)initWithUnsignedChar:(unsigned char)v { return [self pfInitType:'C' s:v]; }
- (instancetype)initWithShort:(short)v { return [self pfInitType:'s' s:v]; }
- (instancetype)initWithUnsignedShort:(unsigned short)v { return [self pfInitType:'S' s:v]; }
- (instancetype)initWithInt:(int)v { return [self pfInitType:'i' s:v]; }
- (instancetype)initWithUnsignedInt:(unsigned int)v { return [self pfInitType:'I' s:v]; }
- (instancetype)initWithLong:(long)v { return [self pfInitType:'q' s:v]; }
- (instancetype)initWithUnsignedLong:(unsigned long)v { self = [self pfInitType:'Q' s:0]; _v.u = v; return self; }
- (instancetype)initWithLongLong:(long long)v { return [self pfInitType:'q' s:v]; }
- (instancetype)initWithUnsignedLongLong:(unsigned long long)v { self = [self pfInitType:'Q' s:0]; _v.u = v; return self; }
- (instancetype)initWithFloat:(float)v { self = [self pfInitType:'f' s:0]; _v.f = v; return self; }
- (instancetype)initWithDouble:(double)v { self = [self pfInitType:'d' s:0]; _v.d = v; return self; }
- (instancetype)initWithBool:(BOOL)v { self = [self pfInitType:'c' s:v ? 1 : 0]; _bool = YES; return self; }
- (instancetype)initWithInteger:(NSInteger)v { return [self pfInitType:'q' s:v]; }
- (instancetype)initWithUnsignedInteger:(NSUInteger)v { return [self initWithUnsignedLongLong:v]; }
+ (NSNumber *)numberWithChar:(char)v { return [[self alloc] initWithChar:v]; }
+ (NSNumber *)numberWithUnsignedChar:(unsigned char)v { return [[self alloc] initWithUnsignedChar:v]; }
+ (NSNumber *)numberWithShort:(short)v { return [[self alloc] initWithShort:v]; }
+ (NSNumber *)numberWithUnsignedShort:(unsigned short)v { return [[self alloc] initWithUnsignedShort:v]; }
+ (NSNumber *)numberWithInt:(int)v { return [[self alloc] initWithInt:v]; }
+ (NSNumber *)numberWithUnsignedInt:(unsigned int)v { return [[self alloc] initWithUnsignedInt:v]; }
+ (NSNumber *)numberWithLong:(long)v { return [[self alloc] initWithLong:v]; }
+ (NSNumber *)numberWithUnsignedLong:(unsigned long)v { return [[self alloc] initWithUnsignedLong:v]; }
+ (NSNumber *)numberWithLongLong:(long long)v { return [[self alloc] initWithLongLong:v]; }
+ (NSNumber *)numberWithUnsignedLongLong:(unsigned long long)v { return [[self alloc] initWithUnsignedLongLong:v]; }
+ (NSNumber *)numberWithFloat:(float)v { return [[self alloc] initWithFloat:v]; }
+ (NSNumber *)numberWithDouble:(double)v { return [[self alloc] initWithDouble:v]; }
+ (NSNumber *)numberWithBool:(BOOL)v { return [[self alloc] initWithBool:v]; }
+ (NSNumber *)numberWithInteger:(NSInteger)v { return [[self alloc] initWithInteger:v]; }
+ (NSNumber *)numberWithUnsignedInteger:(NSUInteger)v { return [[self alloc] initWithUnsignedInteger:v]; }

- (const char *)objCType { static const char *names[] = { "c", "C", "s", "S", "i", "I", "q", "Q", "f", "d" }; const char *all = "cCsSiIqQfd"; return names[strchr(all, _type) - all]; }
- (void)getValue:(void *)p {
    switch (_type) {
    case 'c': *(char *)p = (char)_v.s; break; case 'C': *(unsigned char *)p = (unsigned char)_v.s; break;
    case 's': *(short *)p = (short)_v.s; break; case 'S': *(unsigned short *)p = (unsigned short)_v.s; break;
    case 'i': *(int *)p = (int)_v.s; break; case 'I': *(unsigned *)p = (unsigned)_v.s; break;
    case 'q': *(int64_t *)p = _v.s; break; case 'Q': *(uint64_t *)p = _v.u; break;
    case 'f': *(float *)p = _v.f; break; default: *(double *)p = _v.d; break; }
}
- (char)charValue { NSNumber *n = self; PF_CLAMP(char, CHAR_MIN, CHAR_MAX); }
- (unsigned char)unsignedCharValue { return (unsigned char)[self charValue]; }
- (short)shortValue { NSNumber *n = self; PF_CLAMP(short, SHRT_MIN, SHRT_MAX); }
- (unsigned short)unsignedShortValue { return (unsigned short)[self shortValue]; }
- (int)intValue { NSNumber *n = self; PF_CLAMP(int, INT_MIN, INT_MAX); }
- (unsigned int)unsignedIntValue { return (unsigned int)[self intValue]; }
- (long long)longLongValue { return pfI64(self); }
- (unsigned long long)unsignedLongLongValue { return (unsigned long long)pfI64(self); }
- (long)longValue { return (long)pfI64(self); }
- (unsigned long)unsignedLongValue { return (unsigned long)pfI64(self); }
- (NSInteger)integerValue { return (NSInteger)pfI64(self); }
- (NSUInteger)unsignedIntegerValue { return (NSUInteger)pfI64(self); }
- (float)floatValue { return _type == 'f' ? _v.f : (float)pfDouble(self); }
- (double)doubleValue { return pfDouble(self); }
- (BOOL)boolValue { return pfIsFloat(_type) ? pfDouble(self) != 0.0 : pfInt128(self) != 0; }

/* shortest text that reads back as the same value (15, 16 then 17 digits for a double; 6, 7 .. 9 for a float) */
- (NSString *)description {
    char b[64];
    if (_type == 'f' || _type == 'd') {
        double d = pfDouble(self);
        if (isnan(d)) return @"nan";
        if (isinf(d)) return d < 0 ? @"-inf" : @"inf";
        int from = _type == 'f' ? 6 : 15, to = _type == 'f' ? 9 : 17;
        for (int p = from; p <= to; p++) { snprintf(b, sizeof b, "%.*g", p, d); if (_type == 'f' ? strtof(b, NULL) == _v.f : strtod(b, NULL) == d) break; }
        return [NSString stringWithUTF8String:b];
    }
    if (_type == 'Q') snprintf(b, sizeof b, "%llu", (unsigned long long)_v.u); else snprintf(b, sizeof b, "%lld", (long long)_v.s);
    return [NSString stringWithUTF8String:b];
}
- (NSString *)stringValue { return [self description]; }
- (NSString *)descriptionWithLocale:(id)locale { return [self description]; }

static const double F127 = 170141183460469231731687303715884105728.0;
- (NSComparisonResult)compare:(NSNumber *)o {
    if (![o isKindOfClass:[NSNumber class]]) { [NSException raise:NSInvalidArgumentException format:@"nil argument"]; }
    BOOL f1 = pfIsFloat(_type), f2 = pfIsFloat(o->_type);
    if (!f1 && !f2) { pfI128 a = pfInt128(self), b = pfInt128(o); return a < b ? NSOrderedAscending : a > b ? NSOrderedDescending : NSOrderedSame; }
    if (f1 && f2) {
        double d1 = pfDouble(self), d2 = pfDouble(o), s1 = copysign(1.0, d1), s2 = copysign(1.0, d2);
        if (isnan(d1) && isnan(d2)) return NSOrderedSame;
        if (isnan(d1)) return s2 < 0 ? NSOrderedDescending : NSOrderedAscending;
        if (isnan(d2)) return s1 < 0 ? NSOrderedAscending : NSOrderedDescending;
        if (s1 < s2) return NSOrderedAscending; if (s2 < s1) return NSOrderedDescending;
        return d1 < d2 ? NSOrderedAscending : d2 < d1 ? NSOrderedDescending : NSOrderedSame;
    }
    const NSNumber *fl = f1 ? self : o, *in = f1 ? o : self; int sw = f1 ? 1 : -1;
    double d1 = pfDouble(fl);
    if (d1 < -F127) return sw > 0 ? NSOrderedAscending : NSOrderedDescending;
    if (F127 <= d1) return sw > 0 ? NSOrderedDescending : NSOrderedAscending;
    pfI128 i2 = pfInt128(in), i1 = isnan(d1) ? 0 : (pfI128)d1;
    if (i1 != i2) { int r = i1 < i2 ? -1 : 1; r *= sw; return r < 0 ? NSOrderedAscending : NSOrderedDescending; }
    if (isnan(d1)) return (i2 < 0 ? sw > 0 : sw < 0) ? NSOrderedDescending : NSOrderedAscending;
    double s1 = copysign(1.0, d1), s2 = i2 < 0 ? -1.0 : 1.0, d2 = pfDouble(in);
    int r = s1 < s2 ? -1 : s2 < s1 ? 1 : d1 < d2 ? -1 : d2 < d1 ? 1 : 0;
    r *= sw; return r < 0 ? NSOrderedAscending : r > 0 ? NSOrderedDescending : NSOrderedSame;
}
- (BOOL)isEqualToNumber:(NSNumber *)o { return [self compare:o] == NSOrderedSame; }
- (BOOL)isEqual:(id)o { if (o == self) return YES; if (![o isKindOfClass:[NSNumber class]]) return NO; return [self compare:o] == NSOrderedSame; }
- (NSUInteger)hash {
    if (!pfIsFloat(_type) && _type != 'Q' && _type != 'q' && _type != 'I') { int i = (int)_v.s; return (NSUInteger)(i > 0 ? i : -i); }
    return pfHashDouble(pfDouble(self));
}
- (id)copyWithZone:(NSZone *)z { return self; }
@end
