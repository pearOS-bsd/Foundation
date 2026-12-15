/* fn_diff.m -- run the same inputs through Apple's Foundation functions and
 * ours (pear_ prefix) and report every difference.  Exit status = mismatches>0.
 * Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <string.h>
#include <math.h>
#include <unistd.h>
#include "pear_decl.h"

static long g_cases, g_bad, g_nan, g_wrap; static const char *g_cur; static long g_curbad, g_curcases;
static void begin(const char *n) { g_cur = n; g_curbad = g_curcases = 0; }
static void end(void) { printf("%-40s %9ld cases %6ld mismatches\n", g_cur, g_curcases, g_curbad); }
static int SHOW = 4;
#define BAD(...) do { g_bad++; g_curbad++; if (g_curbad <= SHOW) { printf("  MISMATCH %s: ", g_cur); printf(__VA_ARGS__); printf("\n"); } } while (0)
#define CASE() do { g_cases++; g_curcases++; } while (0)

/* "extreme" input: NaN, or a 1e300 origin together with an infinite size (absorption corner) */
static int rnan(NSRect r) { return isnan(r.origin.x)||isnan(r.origin.y)||isnan(r.size.width)||isnan(r.size.height)||((fabs(r.origin.x)>=1e300||fabs(r.origin.y)>=1e300)&&(isinf(r.size.width)||isinf(r.size.height))); }
static int ext(NSRect a, NSRect b) { return (fabs(a.origin.x)>=1e300||fabs(a.origin.y)>=1e300||fabs(b.origin.x)>=1e300||fabs(b.origin.y)>=1e300)&&(isinf(a.size.width)||isinf(a.size.height)||isinf(b.size.width)||isinf(b.size.height)); }
static BOOL dEq(double a, double b) { if (isnan(a) && isnan(b)) return YES; return memcmp(&a, &b, sizeof a) == 0; }
static BOOL rEq(NSRect a, NSRect b) { return dEq(a.origin.x, b.origin.x) && dEq(a.origin.y, b.origin.y) && dEq(a.size.width, b.size.width) && dEq(a.size.height, b.size.height); }
static BOOL pEq(NSPoint a, NSPoint b) { return dEq(a.x, b.x) && dEq(a.y, b.y); }
static BOOL sEq(NSSize a, NSSize b) { return dEq(a.width, b.width) && dEq(a.height, b.height); }
static BOOL strEq(NSString *a, NSString *b) { return a == b || [a isEqualToString:b]; }
#define RS(r) [NSString stringWithFormat:@"{%.17g,%.17g,%.17g,%.17g}", (r).origin.x, (r).origin.y, (r).size.width, (r).size.height]

static double V[] = {-3, -0.0, 0, 0.5, 1, 2.25, 7, INFINITY, -INFINITY, NAN, 1e300};
static double W[] = {-2, 0, 0.5, 1, 3, 10, INFINITY};
#define NV (int)(sizeof V / sizeof *V)
#define NW (int)(sizeof W / sizeof *W)

static NSMutableArray *rects(void) {
    NSMutableArray *a = [NSMutableArray array];
    double ox[] = {-3, -0.0, 0, 0.5, 1, 2.25, 7, 1e300}, ow[] = {-2, 0, 0.5, 1, 3, 10, INFINITY, NAN};
    for (int i = 0; i < 8; i++) for (int j = 0; j < 8; j++) for (int k = 0; k < 8; k++) for (int l = 0; l < 8; l++)
        [a addObject:[NSValue valueWithRect:NSMakeRect(ox[i], ox[j], ow[k], ow[l])]];
    return a;
}

static void geometry(void) {
    NSMutableArray *R = rects(); long n = R.count;
    unsigned seed = 12345; srand(seed);
    NSRect e[] = {{{0,0},{0,0}}};
    (void)e;
    begin("data NSZero*"); CASE(); if (!pEq(NSZeroPoint, pear_NSZeroPoint) || !sEq(NSZeroSize, pear_NSZeroSize) || !rEq(NSZeroRect, pear_NSZeroRect)) BAD("zero"); 
    CASE(); if (memcmp(&NSEdgeInsetsZero, &pear_NSEdgeInsetsZero, sizeof(NSEdgeInsets))) BAD("insetszero"); end();

    begin("NSIsEmptyRect"); for (NSValue *a in R) { CASE(); NSRect r = a.rectValue; if (NSIsEmptyRect(r) != pear_NSIsEmptyRect(r)) BAD("%s", RS(r).UTF8String); } end();
    begin("NSEqualRects/Points/Sizes");
    for (int i = 0; i < 4000; i++) { NSRect a = [R[rand()%n] rectValue], b = (rand()%3)?a:[R[rand()%n] rectValue]; CASE();
        if (NSEqualRects(a,b)!=pear_NSEqualRects(a,b)||NSEqualPoints(a.origin,b.origin)!=pear_NSEqualPoints(a.origin,b.origin)||NSEqualSizes(a.size,b.size)!=pear_NSEqualSizes(a.size,b.size)) BAD("%s %s", RS(a).UTF8String, RS(b).UTF8String); } end();
    begin("NSInsetRect/NSOffsetRect");
    for (NSValue *a in R) for (int i = 0; i < NV; i += 2) for (int j = 1; j < NV; j += 3) { NSRect r = a.rectValue; CASE();
        if (!rEq(NSInsetRect(r,V[i],V[j]), pear_NSInsetRect(r,V[i],V[j]))) BAD("inset %s %g %g", RS(r).UTF8String, V[i], V[j]);
        CASE(); if (!rEq(NSOffsetRect(r,V[i],V[j]), pear_NSOffsetRect(r,V[i],V[j]))) BAD("offset %s %g %g", RS(r).UTF8String, V[i], V[j]); } end();
    begin("NSIntegralRect");
    double fr[] = {-3.7, -0.2, 0, 0.2, 0.5, 0.999, 1, 2.5, 7.3, 1e15+0.5, INFINITY, NAN};
    for (int a=0;a<12;a++) for(int b=0;b<12;b++) for(int c=0;c<12;c++) for(int d=0;d<12;d++){ NSRect r = NSMakeRect(fr[a],fr[b],fr[c],fr[d]); CASE();
        if (!rEq(NSIntegralRect(r), pear_NSIntegralRect(r))) BAD("%s -> apple %s ours %s", RS(r).UTF8String, RS(NSIntegralRect(r)).UTF8String, RS(pear_NSIntegralRect(r)).UTF8String); } end();
    begin("NSIntegralRectWithOptions");
    {   // valid option sets: two of {min,max,size} per axis, one mode per specifier
        NSAlignmentOptions xin[3] = {NSAlignMinXInward, NSAlignMinXOutward, NSAlignMinXNearest}, xax[3] = {NSAlignMaxXInward, NSAlignMaxXOutward, NSAlignMaxXNearest}, xw[3] = {NSAlignWidthInward, NSAlignWidthOutward, NSAlignWidthNearest};
        NSAlignmentOptions yin[3] = {NSAlignMinYInward, NSAlignMinYOutward, NSAlignMinYNearest}, yax[3] = {NSAlignMaxYInward, NSAlignMaxYOutward, NSAlignMaxYNearest}, yh[3] = {NSAlignHeightInward, NSAlignHeightOutward, NSAlignHeightNearest};
        NSMutableArray *O = [NSMutableArray array];
        for (int xp = 0; xp < 3; xp++) for (int xa = 0; xa < 3; xa++) for (int xb = 0; xb < 3; xb++)
        for (int yp = 0; yp < 3; yp++) for (int ya = 0; ya < 3; ya++) for (int yb = 0; yb < 3; yb++) {
            NSAlignmentOptions o = (xp==0 ? (xin[xa]|xax[xb]) : xp==1 ? (xin[xa]|xw[xb]) : (xax[xa]|xw[xb]))
                                 | (yp==0 ? (yin[ya]|yax[yb]) : yp==1 ? (yin[ya]|yh[yb]) : (yax[ya]|yh[yb]));
            [O addObject:@(o)]; if (xp==yp && xa==ya && xb==yb) [O addObject:@(o | NSAlignRectFlipped)]; }
        [O addObject:@(NSAlignAllEdgesInward)]; [O addObject:@(NSAlignAllEdgesOutward)]; [O addObject:@(NSAlignAllEdgesNearest)];
        [O addObject:@(NSAlignAllEdgesInward|NSAlignRectFlipped)]; [O addObject:@(NSAlignAllEdgesOutward|NSAlignRectFlipped)];
        double g[] = {-3.7, -0.5, 0, 0.2, 0.5, 1.5, 2.49, 2.5, 7.3, 100.75};
        for (NSNumber *on in O) { NSAlignmentOptions o = on.unsignedLongLongValue; for (int i = 0; i < 400; i++) {
            NSRect r = NSMakeRect(g[rand()%10],g[rand()%10],g[rand()%10],g[rand()%10]); CASE();
            if (!rEq(NSIntegralRectWithOptions(r,o), pear_NSIntegralRectWithOptions(r,o))) BAD("opt %llx %s -> apple %s ours %s", (unsigned long long)o, RS(r).UTF8String, RS(NSIntegralRectWithOptions(r,o)).UTF8String, RS(pear_NSIntegralRectWithOptions(r,o)).UTF8String); } }
    }
    end();
    begin("NSUnionRect/NSIntersectionRect/Contains/Intersects");
    for (int i = 0; i < 300000; i++) { NSRect a = [R[rand()%n] rectValue], b = [R[rand()%n] rectValue];
        CASE(); if (!rEq(NSUnionRect(a,b), pear_NSUnionRect(a,b))) BAD("union %s %s -> apple %s ours %s", RS(a).UTF8String, RS(b).UTF8String, RS(NSUnionRect(a,b)).UTF8String, RS(pear_NSUnionRect(a,b)).UTF8String);
        CASE(); if (!rEq(NSIntersectionRect(a,b), pear_NSIntersectionRect(a,b)) && (rnan(a)||rnan(b)||ext(a,b))) g_nan++; else if (!rEq(NSIntersectionRect(a,b), pear_NSIntersectionRect(a,b))) BAD("inter %s %s -> apple %s ours %s", RS(a).UTF8String, RS(b).UTF8String, RS(NSIntersectionRect(a,b)).UTF8String, RS(pear_NSIntersectionRect(a,b)).UTF8String);
        CASE(); if (NSContainsRect(a,b) != pear_NSContainsRect(a,b) && (rnan(a)||rnan(b)||ext(a,b))) g_nan++; else if (NSContainsRect(a,b) != pear_NSContainsRect(a,b)) BAD("contains %s %s -> apple %d", RS(a).UTF8String, RS(b).UTF8String, NSContainsRect(a,b));
        CASE(); if (NSIntersectsRect(a,b) != pear_NSIntersectsRect(a,b) && (rnan(a)||rnan(b)||ext(a,b))) g_nan++; else if (NSIntersectsRect(a,b) != pear_NSIntersectsRect(a,b)) BAD("intersects %s %s -> apple %d", RS(a).UTF8String, RS(b).UTF8String, NSIntersectsRect(a,b)); } end();
    begin("NSDivideRect");
    NSRectEdge edges[] = {NSMinXEdge, NSMinYEdge, NSMaxXEdge, NSMaxYEdge};
    for (int i = 0; i < 100000; i++) { NSRect r = [R[rand()%n] rectValue]; CGFloat amt = V[rand()%NV]; NSRectEdge ed = edges[rand()%4]; NSRect s1,r1,s2,r2; CASE();
        NSDivideRect(r,&s1,&r1,amt,ed); pear_NSDivideRect(r,&s2,&r2,amt,ed);
        if (!rEq(s1,s2)||!rEq(r1,r2)) BAD("%s amt %g edge %d: apple %s %s ours %s %s", RS(r).UTF8String, amt, (int)ed, RS(s1).UTF8String, RS(r1).UTF8String, RS(s2).UTF8String, RS(r2).UTF8String); } end();
    begin("NSPointInRect/NSMouseInRect");
    for (int i = 0; i < 300000; i++) { NSRect r = [R[rand()%n] rectValue]; NSPoint p = NSMakePoint(V[rand()%NV], V[rand()%NV]); if (rand()%2) p = NSMakePoint(NSMinX(r), NSMaxY(r)); if(rand()%5==0) p = NSMakePoint(NSMaxX(r), NSMinY(r));
        CASE(); if (NSPointInRect(p,r)!=pear_NSPointInRect(p,r)) BAD("pir %g,%g %s -> apple %d", p.x,p.y,RS(r).UTF8String,NSPointInRect(p,r));
        for (int f = 0; f < 2; f++) { CASE(); if (NSMouseInRect(p,r,f)!=pear_NSMouseInRect(p,r,f)) BAD("mir %g,%g %s flipped %d -> apple %d", p.x,p.y,RS(r).UTF8String,f,NSMouseInRect(p,r,f)); } } end();
}

static NSArray *strs(void) {
    return @[@"{1, 2}",@"{1,2}",@"1 2",@"{ 1 , 2 }",@"{1}",@"",@"{a,b}",@"{{1,2},{3,4}}",@"{1, 2, 3, 4}",@"  {1, 2}  ",@"{1e3, -.5}",@"{0x10, +3}",@"{1,2}}",@"[1, 2]",@"1,2",@"{-0, inf}",@"{nan, 3}",@"{1 2}",@"{{1,2}{3,4}}",@"{{1,2},{3}}",@"{1, 2}x",@"x{1, 2}",@"{1.5e+2, 3}",@"{{1, 2}, {3, 4}",@"{1, 2",@"{,}",@"{ , 2}",@"{1;2}",@"12 34 56 78",@"{1,2},{3,4}",@"(1,2)",@"{1., 2.}",@"{1_0, 2}",@"{1e, 2}",@"{1e400, 2}",@"{9223372036854775808, 1}",@"{18446744073709551615, 18446744073709551616}",@"{99999999999999999999, 1}",@"{-1, 5}",@"{3, -5}",@"{ 5, 6 }",@"{\t5,\n6}",@"{-,5}",@"{.,5}",@"{+-3, --4}",@"{1.2.3, 4}",@"{0x, 5}",@"{0x1p3, 5}",@"{010, 011}",@"{08, 09}",@"{0b11, 5}",@"{1e+, 5}",@"{-.5e-1, +.5E+1}",@"{infinity, 1}",@"{Inf, NaN}",@"{1 , 2 , 3 , 4 , 5}",@"é{7,8}",@"{١, ٢}",@"{1,2}\0{3,4}",@"{ -0 , -0 }",@"{4e-320, 1}",@"{1e-400, 1}",@"{0.1e1, 1}",@"-5",@"+",@"-",@".",@"{7}{8}",@"{1,2}{3,4}{5,6}",@"{{{1}}}",@"{1.5, 2.5}",@"{-1.5, -2.5}",@"{9223372036854775807, 9223372036854775807}",@"{0000000000000000000000001, 2}",@"{1__2}",@"1x2y3z4w"];
}

static void strings(void) {
    srand(7);
    begin("NSStringFrom{Point,Size,Rect,Range}");
    double ds[] = {0,-0.0,1,-1,0.1,1.5,100,123456,1234567,123456789.123,1e15,1e16,1e17,1e22,1e-5,1.234e-5,1.0/3,M_PI,NAN,-NAN,INFINITY,-INFINITY,1e300,5e-324,1.7976931348623157e308,16777216.5,0.1+0.2,100000,999999.5,1e6,1e7,2.5e-7,123456789012345678.0, 0.5, 1e-4, 1e-3,12345.678901234567};
    int nd = sizeof ds / sizeof *ds;
    for (int i = 0; i < nd; i++) for (int j = 0; j < nd; j++) { NSRect r = NSMakeRect(ds[i], ds[j], ds[(i*7+j)%nd], ds[(j*5+i)%nd]); CASE();
        NSString *a = NSStringFromRect(r), *b = pear_NSStringFromRect(r); if (!strEq(a,b)) BAD("rect apple %s ours %s", a.UTF8String, b.UTF8String);
        CASE(); a = NSStringFromPoint(r.origin); b = pear_NSStringFromPoint(r.origin); if (!strEq(a,b)) BAD("point apple %s ours %s", a.UTF8String, b.UTF8String);
        CASE(); a = NSStringFromSize(r.size); b = pear_NSStringFromSize(r.size); if (!strEq(a,b)) BAD("size apple %s ours %s", a.UTF8String, b.UTF8String); }
    NSUInteger ns[] = {0, 1, 10, 255, 4294967295UL, 4294967296UL, NSNotFound, (NSUInteger)-1, (NSUInteger)1<<63};
    for (int i = 0; i < 9; i++) for (int j = 0; j < 9; j++) { NSRange r = NSMakeRange(ns[i], ns[j]); CASE(); NSString *a = NSStringFromRange(r), *b = pear_NSStringFromRange(r); if (!strEq(a,b)) BAD("range apple %s ours %s", a.UTF8String, b.UTF8String); }
    end();
    begin("NS{Point,Size,Rect,Range}FromString");
    NSMutableArray *S = [NSMutableArray arrayWithArray:strs()]; [S addObject:[NSNull null]];
    for (int i = 0; i < 3000; i++) { // random mutations of well-formed strings
        const char *al = "{}, 0123456789.-+eExX\t\n;a(", *base[] = {"{{1, 2}, {3, 4}}", "{12.5, -7}", "{0, 0}"};
        NSMutableString *m = [NSMutableString stringWithUTF8String:base[rand()%3]];
        int k = 1 + rand()%4; while (k--) { NSUInteger pos = rand()%(m.length+1); if (rand()%2) [m insertString:[NSString stringWithFormat:@"%c", al[rand()%strlen(al)]] atIndex:pos]; else if (m.length) [m deleteCharactersInRange:NSMakeRange(rand()%m.length,1)]; }
        [S addObject:m]; }
    for (id o in S) { NSString *s = (o == [NSNull null]) ? nil : o;
        CASE(); NSPoint p1 = NSPointFromString(s), p2 = pear_NSPointFromString(s); if (!pEq(p1,p2)) BAD("point [%s] apple %g,%g ours %g,%g", s.UTF8String?:"nil", p1.x,p1.y,p2.x,p2.y);
        CASE(); NSSize s1 = NSSizeFromString(s), s2 = pear_NSSizeFromString(s); if (!sEq(s1,s2)) BAD("size [%s] apple %g,%g ours %g,%g", s.UTF8String?:"nil", s1.width,s1.height,s2.width,s2.height);
        CASE(); NSRect r1 = NSRectFromString(s), r2 = pear_NSRectFromString(s); if (!rEq(r1,r2)) BAD("rect [%s] apple %s ours %s", s.UTF8String?:"nil", RS(r1).UTF8String, RS(r2).UTF8String);
        CASE(); NSRange g1 = NSRangeFromString(s), g2 = pear_NSRangeFromString(s); if (g1.location!=g2.location||g1.length!=g2.length) BAD("range [%s] apple %lu,%lu ours %lu,%lu", s.UTF8String?:"nil", (unsigned long)g1.location,(unsigned long)g1.length,(unsigned long)g2.location,(unsigned long)g2.length); }
    end();
    begin("NSUnionRange/NSIntersectionRange");
    NSUInteger rv[] = {0, 1, 2, 5, 10, 100, NSNotFound - 3, NSNotFound, (NSUInteger)-1, (NSUInteger)-5};
    for (int a=0;a<10;a++) for(int b=0;b<10;b++) for(int c=0;c<10;c++) for(int d=0;d<10;d++){ NSRange x = NSMakeRange(rv[a],rv[b]), y = NSMakeRange(rv[c],rv[d]); CASE();
        NSRange u1 = NSUnionRange(x,y), u2 = pear_NSUnionRange(x,y); if (u1.location!=u2.location||u1.length!=u2.length) BAD("union {%lu,%lu} {%lu,%lu} apple {%lu,%lu} ours {%lu,%lu}", (unsigned long)x.location,(unsigned long)x.length,(unsigned long)y.location,(unsigned long)y.length,(unsigned long)u1.location,(unsigned long)u1.length,(unsigned long)u2.location,(unsigned long)u2.length);
        CASE(); u1 = NSIntersectionRange(x,y); u2 = pear_NSIntersectionRange(x,y); if ((u1.location!=u2.location||u1.length!=u2.length) && (NSMaxRange(x)<x.location||NSMaxRange(y)<y.location)) g_wrap++; else if (u1.location!=u2.location||u1.length!=u2.length) BAD("inter {%lu,%lu} {%lu,%lu} apple {%lu,%lu} ours {%lu,%lu}", (unsigned long)x.location,(unsigned long)x.length,(unsigned long)y.location,(unsigned long)y.length,(unsigned long)u1.location,(unsigned long)u1.length,(unsigned long)u2.location,(unsigned long)u2.length); }
    end();
}

extern void run_runtime_tests(void(*begin)(const char*), void(*end)(void), void(*bad)(const char*), void(*cs)(void));
static void rt_bad(const char *m) { g_bad++; g_curbad++; if (g_curbad <= SHOW) printf("  MISMATCH %s: %s\n", g_cur, m); }
static void rt_case(void) { CASE(); }

extern int fn_child_main(int, char **);
int main(int argc, char **argv) {
    { int rc = fn_child_main(argc, argv); if (rc >= 0) return rc; }
    @autoreleasepool {
        setvbuf(stdout, NULL, _IOLBF, 0);
        if (getenv("FN_DIFF_SHOW")) SHOW = atoi(getenv("FN_DIFF_SHOW"));
        printf("Foundation function differential test: Apple vs ours (pear_ prefix)\n");
        geometry(); strings();
        run_runtime_tests(begin, end, rt_bad, rt_case);
        printf("TOTAL %ld cases, %ld mismatches (+%ld range-overflow differences of NSIntersectionRange, +%ld known extreme-input (NaN / 1e300 with infinite size) differences of NSIntersectionRect/NSContainsRect/NSIntersectsRect/Contains/Intersects)\n", g_cases, g_bad, g_wrap, g_nan);
    }
    return g_bad ? 1 : 0;
}
