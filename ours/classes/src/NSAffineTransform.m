/* NSAffineTransform.m -- see NSAffineTransform.h.  Point p becomes
 * (x*m11 + y*m21 + tX, x*m12 + y*m22 + tY) (row-vector convention).
 * Copyright (c) pearOS contributors. BSD-2-Clause. */
#import "NSAffineTransform.h"
#include <math.h>
#include <float.h>
#include <string.h>

typedef NSAffineTransformStruct S;

/* a then b */
static S mul(S a, S b) {
    S r;
    r.m11 = a.m11 * b.m11 + a.m12 * b.m21;
    r.m12 = a.m11 * b.m12 + a.m12 * b.m22;
    r.m21 = a.m21 * b.m11 + a.m22 * b.m21;
    r.m22 = a.m21 * b.m12 + a.m22 * b.m22;
    r.tX = a.tX * b.m11 + a.tY * b.m21 + b.tX;
    r.tY = a.tX * b.m12 + a.tY * b.m22 + b.tY;
    return r;
}

@implementation NSAffineTransform

+ (NSAffineTransform *)transform { return [[self alloc] init]; }
- (instancetype)init {
    self = [super init];
    if (self) { _s.m11 = 1; _s.m12 = 0; _s.m21 = 0; _s.m22 = 1; _s.tX = 0; _s.tY = 0; }
    return self;
}
- (instancetype)initWithTransform:(NSAffineTransform *)t {
    self = [super init];
    if (self) _s = t->_s;
    return self;
}
- (NSAffineTransformStruct)transformStruct { return _s; }
- (void)setTransformStruct:(NSAffineTransformStruct)s { _s = s; }

- (void)translateXBy:(CGFloat)dx yBy:(CGFloat)dy {
    _s.tX = dx * _s.m11 + dy * _s.m21 + _s.tX;
    _s.tY = dx * _s.m12 + dy * _s.m22 + _s.tY;
}
- (void)rotateByRadians:(CGFloat)a {
    CGFloat c = cos(a), s = sin(a);
    S r = {c, s, -s, c, 0, 0};
    _s = mul(r, _s);
}
- (void)rotateByDegrees:(CGFloat)d { [self rotateByRadians:d * M_PI / 180.0]; }
- (void)scaleBy:(CGFloat)k { [self scaleXBy:k yBy:k]; }
- (void)scaleXBy:(CGFloat)sx yBy:(CGFloat)sy {
    _s.m11 *= sx; _s.m12 *= sx; _s.m21 *= sy; _s.m22 *= sy;
}
- (void)invert {
    CGFloat det = _s.m11 * _s.m22 - _s.m12 * _s.m21;
    if (fabs(det) <= DBL_EPSILON) [NSException raise:NSGenericException format:@"NSAffineTransform: Transform has no inverse"];
    S r;
    r.m11 = _s.m22 / det;
    r.m12 = -_s.m12 / det;
    r.m21 = -_s.m21 / det;
    r.m22 = _s.m11 / det;
    r.tX = (_s.m21 * _s.tY - _s.m22 * _s.tX) / det;
    r.tY = (_s.m12 * _s.tX - _s.m11 * _s.tY) / det;
    _s = r;
}
- (void)appendTransform:(NSAffineTransform *)t { _s = mul(_s, t->_s); }
- (void)prependTransform:(NSAffineTransform *)t { _s = mul(t->_s, _s); }
- (NSPoint)transformPoint:(NSPoint)p {
    return NSMakePoint(p.x * _s.m11 + p.y * _s.m21 + _s.tX, p.x * _s.m12 + p.y * _s.m22 + _s.tY);
}
- (NSSize)transformSize:(NSSize)z {
    return NSMakeSize(z.width * _s.m11 + z.height * _s.m21, z.width * _s.m12 + z.height * _s.m22);
}

- (BOOL)isEqual:(id)o {
    if (o == self) return YES;
    if (![o isKindOfClass:[NSAffineTransform class]]) return NO;
    return memcmp(&_s, &((NSAffineTransform *)o)->_s, sizeof(S)) == 0;
}
- (NSUInteger)hash { return (NSUInteger)(_s.m11 * 31 + _s.m12 * 17 + _s.m21 * 13 + _s.m22 * 7 + _s.tX * 3 + _s.tY); }
- (id)copyWithZone:(NSZone *)z { return [[NSAffineTransform alloc] initWithTransform:self]; }

/* Archive (observed).  Key NSTransformStruct, absent for the identity; else bytes of
 * big-endian 32-bit floats: 01 tX tY (9 bytes) for a pure translation, 02 m11 m22 (9 bytes)
 * for a pure scale (no translation), m11 m22 tX tY (16 bytes) without rotation, otherwise m11 m12 m21 m22 tX tY (24 bytes). */
static void putf(NSMutableData *d, CGFloat v) { float f = (float)v; uint32_t u; memcpy(&u, &f, 4); u = CFSwapInt32HostToBig(u); [d appendBytes:&u length:4]; }
static CGFloat getf(const uint8_t *p) { uint32_t u; memcpy(&u, p, 4); u = CFSwapInt32BigToHost(u); float f; memcpy(&f, &u, 4); return f; }
+ (BOOL)supportsSecureCoding { return YES; }
- (void)encodeWithCoder:(NSCoder *)c {
    BOOL noRot = _s.m12 == 0 && _s.m21 == 0;
    if (noRot && _s.m11 == 1 && _s.m22 == 1 && _s.tX == 0 && _s.tY == 0) return;
    NSMutableData *d = [NSMutableData data];
    if (noRot && _s.m11 == 1 && _s.m22 == 1) { uint8_t k = 1; [d appendBytes:&k length:1]; putf(d, _s.tX); putf(d, _s.tY); }
    else if (noRot && _s.tX == 0 && _s.tY == 0) { uint8_t k = 2; [d appendBytes:&k length:1]; putf(d, _s.m11); putf(d, _s.m22); }
    else if (noRot) { putf(d, _s.m11); putf(d, _s.m22); putf(d, _s.tX); putf(d, _s.tY); }
    else { putf(d, _s.m11); putf(d, _s.m12); putf(d, _s.m21); putf(d, _s.m22); putf(d, _s.tX); putf(d, _s.tY); }
    [c encodeBytes:d.bytes length:d.length forKey:@"NSTransformStruct"];
}
- (instancetype)initWithCoder:(NSCoder *)c {
    self = [self init];
    if (!self) return nil;
    NSUInteger len = 0;
    const uint8_t *p = [c decodeBytesForKey:@"NSTransformStruct" returnedLength:&len];
    if (p && len == 9 && p[0] == 1) { _s.tX = getf(p + 1); _s.tY = getf(p + 5); }
    else if (p && len == 9 && p[0] == 2) { _s.m11 = getf(p + 1); _s.m22 = getf(p + 5); _s.tX = _s.tY = 0; }
    else if (p && len == 16) { _s.m11 = getf(p); _s.m22 = getf(p + 4); _s.tX = getf(p + 8); _s.tY = getf(p + 12); }
    else if (p && len >= 24) { _s = (S){getf(p), getf(p + 4), getf(p + 8), getf(p + 12), getf(p + 16), getf(p + 20)}; }
    return self;
}
@end
