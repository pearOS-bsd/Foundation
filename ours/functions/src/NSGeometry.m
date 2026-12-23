/* NSGeometry.m -- Foundation geometry functions (NSRect, NSPoint, NSSize).
 *
 * Written from the observed behaviour of Apple's Foundation (macOS 26.7.2,
 * differential test in test/fn_diff.m), not from Apple's code.
 * Copyright (c) pearOS contributors. BSD-2-Clause.
 */
#import <Foundation/Foundation.h>
#include <math.h>
#include <string.h>
#include "pear_rename.h"

/* Apple's NSMinX etc. look at the sign of the size (a negative width counts
 * from the right); do not rely on the host header for it. */
static inline CGFloat PFMinX(NSRect r) { return r.size.width < 0 ? r.origin.x + r.size.width : r.origin.x; }
static inline CGFloat PFMaxX(NSRect r) { return r.size.width < 0 ? r.origin.x : r.origin.x + r.size.width; }
static inline CGFloat PFMinY(NSRect r) { return r.size.height < 0 ? r.origin.y + r.size.height : r.origin.y; }
static inline CGFloat PFMaxY(NSRect r) { return r.size.height < 0 ? r.origin.y : r.origin.y + r.size.height; }

const NSPoint NSZeroPoint = {0, 0};
const NSSize NSZeroSize = {0, 0};
const NSRect NSZeroRect = {{0, 0}, {0, 0}};
const NSEdgeInsets NSEdgeInsetsZero = {0, 0, 0, 0};

BOOL NSEqualPoints(NSPoint a, NSPoint b) { return a.x == b.x && a.y == b.y; }
BOOL NSEqualSizes(NSSize a, NSSize b) { return a.width == b.width && a.height == b.height; }
BOOL NSEqualRects(NSRect a, NSRect b) {
    return NSEqualPoints(a.origin, b.origin) && NSEqualSizes(a.size, b.size);
}

BOOL NSIsEmptyRect(NSRect r) { return r.size.width <= 0 || r.size.height <= 0; }

NSRect NSInsetRect(NSRect r, CGFloat dx, CGFloat dy) {
    r.origin.x += dx;
    r.origin.y += dy;
    r.size.width -= dx * 2;
    r.size.height -= dy * 2;
    return r;
}

NSRect NSOffsetRect(NSRect r, CGFloat dx, CGFloat dy) {
    r.origin.x += dx;
    r.origin.y += dy;
    return r;
}

/* min/max written as comparisons so that NaN propagates the way Apple's does */
static inline CGFloat pmax(CGFloat a, CGFloat b) { return a > b ? a : b; }
static inline CGFloat pmin(CGFloat a, CGFloat b) { return a < b ? a : b; }

NSRect NSIntegralRect(NSRect r) {
    if (NSIsEmptyRect(r)) return NSZeroRect;
    CGFloat x0 = floor(r.origin.x), y0 = floor(r.origin.y);
    CGFloat x1 = ceil(r.origin.x + r.size.width), y1 = ceil(r.origin.y + r.size.height);
    return NSMakeRect(x0, y0, x1 - x0, y1 - y0);
}

/* NSAlignmentOptions bits: per specifier (MinX, MinY, MaxX, MaxY, Width,
 * Height) one of Inward (bit n), Outward (bit n+8), Nearest (bit n+16). */
enum { kMinX, kMinY, kMaxX, kMaxY, kWidth, kHeight };
static int pfMode(unsigned long long o, int spec) {   /* 0 none, 1 in, 2 out, 3 near */
    if (o & (1ULL << spec)) return 1;
    if (o & (1ULL << (spec + 8))) return 2;
    if (o & (1ULL << (spec + 16))) return 3;
    return 0;
}
static CGFloat pfRound(CGFloat v, int mode, int role, int halfDown) {  /* role 0 min, 1 max, 2 size */
    switch (mode) {
    case 1: return role == 0 ? ceil(v) : floor(v);
    case 2: return role == 0 ? floor(v) : ceil(v);
    default: { CGFloat f = floor(v); return (halfDown && role != 2) ? ceil(v - 0.5) : ((v - f >= 0.5) ? f + 1 : f); }
    }
}
static void pfAxis(unsigned long long o, int sMin, int sMax, int sSize, int halfDown, CGFloat *origin, CGFloat *size) {
    int mn = pfMode(o, sMin), mx = pfMode(o, sMax), sz = pfMode(o, sSize);
    CGFloat lo = *origin, hi = *origin + *size, w = *size;
    if (mn && mx) { lo = pfRound(lo, mn, 0, halfDown); hi = pfRound(hi, mx, 1, halfDown); w = hi - lo; }
    else if (mn && sz) { lo = pfRound(lo, mn, 0, halfDown); w = pfRound(w, sz, 2, halfDown); }
    else if (mx && sz) { hi = pfRound(hi, mx, 1, halfDown); w = pfRound(w, sz, 2, halfDown); lo = hi - w; }
    *origin = lo; *size = w > 0 ? w : 0;
}

NSRect NSIntegralRectWithOptions(NSRect r, NSAlignmentOptions o) {
    unsigned long long u = (unsigned long long)o;
    int xs = !!pfMode(u, kMinX) + !!pfMode(u, kMaxX) + !!pfMode(u, kWidth);
    int ys = !!pfMode(u, kMinY) + !!pfMode(u, kMaxY) + !!pfMode(u, kHeight);
    if (xs != 2 || ys != 2) {
        [NSException raise:NSInvalidArgumentException format:@"The options parameter is invalid. There should be specifiers for exactly two out of {minX, maxX, width}."];
    }
    pfAxis(u, kMinX, kMaxX, kWidth, 0, &r.origin.x, &r.size.width);
    pfAxis(u, kMinY, kMaxY, kHeight, (u >> 63) & 1, &r.origin.y, &r.size.height);
    return r;
}

NSRect NSUnionRect(NSRect a, NSRect b) {
    if (NSIsEmptyRect(a)) return NSIsEmptyRect(b) ? NSZeroRect : b;
    if (NSIsEmptyRect(b)) return a;
    CGFloat x0 = pmin(a.origin.x, b.origin.x), y0 = pmin(a.origin.y, b.origin.y);
    CGFloat x1 = pmax(PFMaxX(a), PFMaxX(b)), y1 = pmax(PFMaxY(a), PFMaxY(b));
    return NSMakeRect(x0, y0, x1 - x0, y1 - y0);
}

NSRect NSIntersectionRect(NSRect a, NSRect b) {
    if (NSIsEmptyRect(a) || NSIsEmptyRect(b)) return NSZeroRect;
    if (PFMaxX(a) <= PFMinX(b) || PFMaxX(b) <= PFMinX(a) ||
        PFMaxY(a) <= PFMinY(b) || PFMaxY(b) <= PFMinY(a))
        return NSZeroRect;
    CGFloat x0 = pmax(PFMinX(a), PFMinX(b)), y0 = pmax(PFMinY(a), PFMinY(b));
    CGFloat x1 = pmin(PFMaxX(a), PFMaxX(b)), y1 = pmin(PFMaxY(a), PFMaxY(b));
    NSRect r = NSMakeRect(x0, y0, x1 - x0, y1 - y0);
    return NSIsEmptyRect(r) ? NSZeroRect : r;
}

void NSDivideRect(NSRect r, NSRect *slice, NSRect *rem, CGFloat amount, NSRectEdge edge) {
    NSRect s = r, o = r;
    switch (edge) {
    case NSMinXEdge: { CGFloat a = (amount > r.size.width ? r.size.width : amount); s.size.width = a; o.size.width -= a; o.origin.x += a; break; }
    case NSMinYEdge: { CGFloat a = (amount > r.size.height ? r.size.height : amount); s.size.height = a; o.size.height -= a; o.origin.y += a; break; }
    case NSMaxXEdge: { CGFloat a = (amount > r.size.width ? r.size.width : amount); s.size.width = a; s.origin.x += r.size.width - a; o.size.width -= a; break; }
    case NSMaxYEdge: { CGFloat a = (amount > r.size.height ? r.size.height : amount); s.size.height = a; s.origin.y += r.size.height - a; o.size.height -= a; break; }
    }
    *slice = s;
    *rem = o;
}

BOOL NSContainsRect(NSRect a, NSRect b) {
    if (NSIsEmptyRect(a) || NSIsEmptyRect(b)) return NO;
    return !(PFMinX(a) > PFMinX(b) || PFMinY(a) > PFMinY(b) ||
             PFMaxX(a) < PFMaxX(b) || PFMaxY(a) < PFMaxY(b));
}

/* Overlap on one axis.  With an infinite extent Apple compares distances (an
 * infinite rect meets everything that starts inside it); otherwise edges. */
static BOOL pfOverlap(CGFloat ao, CGFloat as, CGFloat amin, CGFloat amax, CGFloat bo, CGFloat bs, CGFloat bmin, CGFloat bmax) {
    if (isinf(as) || isinf(bs)) return (bo - ao < as) && (ao - bo < bs);
    return !(amax <= bmin || bmax <= amin);
}

BOOL NSIntersectsRect(NSRect a, NSRect b) {
    if (NSIsEmptyRect(a) || NSIsEmptyRect(b)) return NO;
    return pfOverlap(a.origin.x, a.size.width, PFMinX(a), PFMaxX(a), b.origin.x, b.size.width, PFMinX(b), PFMaxX(b)) &&
           pfOverlap(a.origin.y, a.size.height, PFMinY(a), PFMaxY(a), b.origin.y, b.size.height, PFMinY(b), PFMaxY(b));
}

BOOL NSPointInRect(NSPoint p, NSRect r) {
    if (NSIsEmptyRect(r)) return NO;
    return p.x >= PFMinX(r) && p.x < PFMaxX(r) && p.y >= PFMinY(r) && p.y < PFMaxY(r);
}

BOOL NSMouseInRect(NSPoint p, NSRect r, BOOL flipped) {
    if (NSIsEmptyRect(r)) return NO;
    if (flipped)
        return p.x >= PFMinX(r) && p.x < PFMaxX(r) && p.y >= PFMinY(r) && p.y < PFMaxY(r);
    return p.x >= PFMinX(r) && p.x < PFMaxX(r) && p.y > PFMinY(r) && p.y <= PFMaxY(r);
}

/* ---- string conversion ------------------------------------------------- */

static NSString *PFDouble(CGFloat v) {
    if (isnan(v)) return @"nan";
    char buf[40];
    snprintf(buf, sizeof buf, "%.17g", (double)v);
    return [NSString stringWithUTF8String:buf];
}

NSString *NSStringFromPoint(NSPoint p) {
    return [NSString stringWithFormat:@"{%@, %@}", PFDouble(p.x), PFDouble(p.y)];
}
NSString *NSStringFromSize(NSSize s) {
    return [NSString stringWithFormat:@"{%@, %@}", PFDouble(s.width), PFDouble(s.height)];
}
NSString *NSStringFromRect(NSRect r) {
    return [NSString stringWithFormat:@"{{%@, %@}, {%@, %@}}", PFDouble(r.origin.x),
            PFDouble(r.origin.y), PFDouble(r.size.width), PFDouble(r.size.height)];
}

/* Apple reads numbers out of the text: every character that cannot start a
 * number is a separator, so "{1, 2}", "1 2", "(1;2)" and "{{1,2},{3,4}}" all
 * work.  Up to `max` numbers are taken, the rest stay 0. */
static void PFScanDoubles(NSString *s, double *out, int max) {
    for (int i = 0; i < max; i++) out[i] = 0;
    if (s == nil) return;
    const char *p = [s UTF8String];
    if (p == NULL) return;
    int n = 0;
    while (*p && n < max) {
        if (!strchr("0123456789+-.", *p)) { p++; continue; }
        const char *q = p;
        if (*q == '+' || *q == '-') q++;
        BOOL ok = (*q >= '0' && *q <= '9') || (*q == '.' && q[1] >= '0' && q[1] <= '9');
        if (!ok) break;   /* a number start that is no number ends the scan */
        char *end = NULL;
        out[n++] = strtod(p, &end);
        p = (end && end > p) ? end : p + 1;
    }
}

NSPoint NSPointFromString(NSString *s) {
    double v[2];
    PFScanDoubles(s, v, 2);
    return NSMakePoint(v[0], v[1]);
}
NSSize NSSizeFromString(NSString *s) {
    double v[2];
    PFScanDoubles(s, v, 2);
    return NSMakeSize(v[0], v[1]);
}
NSRect NSRectFromString(NSString *s) {
    double v[4];
    PFScanDoubles(s, v, 4);
    return NSMakeRect(v[0], v[1], v[2], v[3]);
}
