/* class_diff.m -- apply the same random operations to Apple's NSMutableIndexSet and to ours
 * (PFMutableIndexSet, built with -DPEAR_CLASS_PREFIX=PF) and compare everything observable
 * after every step: contents, queries, enumeration, exceptions, description.
 * Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <stdlib.h>
#include "NSIndexSet.h"   /* declares PFIndexSet / PFMutableIndexSet under the prefix */
#undef NSIndexSet               /* from here NS* is Apple's class, PF* is ours */
#undef NSMutableIndexSet

static long g_cases, g_bad; static int SHOW = 12;
#define BAD(...) do { g_bad++; if (g_bad <= SHOW) { printf("  MISMATCH: "); printf(__VA_ARGS__); printf("\n"); } } while (0)

static NSString *ranges(id set) {
    NSMutableString *s = [NSMutableString string];
    [set enumerateRangesUsingBlock:^(NSRange r, BOOL *stop) { [s appendFormat:@"%lu+%lu,", (unsigned long)r.location, (unsigned long)r.length]; }];
    return s;
}
static NSString *norm(NSString *d) {   /* class name and address out of descriptions / reasons */
    d = [d stringByReplacingOccurrencesOfString:@"PFMutableIndexSet" withString:@"NSMutableIndexSet"];
    d = [d stringByReplacingOccurrencesOfString:@"PFIndexSet" withString:@"NSIndexSet"];
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"0x[0-9a-f]+" options:0 error:nil];
    return [re stringByReplacingMatchesInString:d options:0 range:NSMakeRange(0, d.length) withTemplate:@"0xADDR"];
}
static NSString *exc(NSException *e) { return e ? [NSString stringWithFormat:@"%@: %@", e.name, norm(e.reason ?: @"")] : @"-"; }

static NSData *archive(id o, BOOL secure) {
    NSKeyedArchiver *a = [[NSKeyedArchiver alloc] initRequiringSecureCoding:secure];
    a.outputFormat = NSPropertyListXMLFormat_v1_0;
    [a setClassName:@"NSIndexSet" forClass:[PFIndexSet class]];
    [a setClassName:@"NSMutableIndexSet" forClass:[PFMutableIndexSet class]];
    [a encodeObject:o forKey:@"root"]; [a finishEncoding];
    return a.encodedData;
}
static id unarchiveAs(NSData *d, Class setCls, Class mutCls) {
    NSKeyedUnarchiver *u = [[NSKeyedUnarchiver alloc] initForReadingFromData:d error:nil];
    u.requiresSecureCoding = NO;
    [u setClass:setCls forClassName:@"NSIndexSet"]; [u setClass:mutCls forClassName:@"NSMutableIndexSet"];
    id r = [u decodeObjectForKey:@"root"]; [u finishDecoding]; return r;
}
static NSUInteger pickIndex(void) {   /* queries: indexes at or above NSNotFound behave oddly in Apple (wrap-around); not compared */
    int k = rand() % 20;
    if (k == 0) return NSNotFound - 1; if (k == 1) return NSNotFound - 2; if (k == 2) return 0;
    return rand() % 48;
}
static NSRange pickRange(void) {
    int k = rand() % 12;
    if (k == 0) return NSMakeRange(NSNotFound, 1); if (k == 1) return NSMakeRange(NSNotFound - 2, 5); if (k == 2) return NSMakeRange(0, NSUIntegerMax);
    if (k == 3) return NSMakeRange(NSUIntegerMax, 1); if (k == 4) return NSMakeRange(NSUIntegerMax - 3, 10); if (k == 5) return NSMakeRange(rand() % 48, 0);
    if (k == 6) return NSMakeRange(NSNotFound - 1, 1);
    return NSMakeRange(rand() % 48, rand() % 12);
}
static NSUInteger pickIndexM(void) { int k = rand() % 20; if (k == 0) return NSNotFound; if (k == 1) return NSNotFound - 1; if (k == 2) return NSNotFound + 1; if (k == 3) return NSNotFound - 2; return rand() % 48; }
static NSRange pickRangeM(void) {
    int k = rand() % 12;
    if (k == 0) return NSMakeRange(NSNotFound, 1); if (k == 1) return NSMakeRange(NSNotFound - 2, 2); if (k == 2) return NSMakeRange(NSNotFound - 3, 5);
    if (k == 3) return NSMakeRange(NSNotFound, 0); if (k == 4) return NSMakeRange(rand() % 48, 0); if (k == 5) return NSMakeRange(NSNotFound - 1, 1);
    return NSMakeRange(rand() % 48, rand() % 12);
}
static NSEnumerationOptions pickOpts(void) { return (rand() % 2) ? NSEnumerationReverse : 0; }   /* concurrent order is not deterministic */

/* run block on both, compare results (as strings) and exceptions */
#define BOTH(label, expr_a, expr_b) do { g_cases++; NSString *ra = nil, *rb = nil; NSException *ea = nil, *eb = nil; \
    @try { ra = (expr_a); } @catch (NSException *e) { ea = e; } @try { rb = (expr_b); } @catch (NSException *e) { eb = e; } \
    if (![exc(ea) isEqualToString:exc(eb)] || (!ea && ![ra isEqualToString:rb])) BAD("%s apple [%s | %s] ours [%s | %s]", label, ra.UTF8String ?: "nil", exc(ea).UTF8String, rb.UTF8String ?: "nil", exc(eb).UTF8String); } while (0)
#define U(x) [NSString stringWithFormat:@"%lu", (unsigned long)(x)]
#define B(x) ((x) ? @"Y" : @"N")
#define RG(r) [NSString stringWithFormat:@"{%lu,%lu}", (unsigned long)(r).location, (unsigned long)(r).length]

static NSString *enumDump(id s, NSRange r, NSEnumerationOptions o, int stopAfter, BOOL ranges_) {
    NSMutableString *out = [NSMutableString string]; __block int n = 0;
    if (ranges_) [s enumerateRangesInRange:r options:o usingBlock:^(NSRange x, BOOL *st) { [out appendFormat:@"%lu+%lu,", (unsigned long)x.location, (unsigned long)x.length]; if (++n >= stopAfter) *st = YES; }];
    else [s enumerateIndexesInRange:r options:o usingBlock:^(NSUInteger i, BOOL *st) { [out appendFormat:@"%lu,", (unsigned long)i]; if (++n >= stopAfter) *st = YES; }];
    return out;
}
static NSString *getDump(id s, NSUInteger max, NSRange *rp) {
    NSUInteger buf[64]; NSRange rr = rp ? *rp : NSMakeRange(0, 0);
    NSUInteger got = [s getIndexes:buf maxCount:max inIndexRange:rp ? &rr : NULL];
    NSMutableString *o = [NSMutableString stringWithFormat:@"%lu:", (unsigned long)got];
    for (NSUInteger i = 0; i < got; i++) [o appendFormat:@"%lu,", (unsigned long)buf[i]];
    if (rp) [o appendFormat:@"->{%lu,%lu}", (unsigned long)rr.location, (unsigned long)rr.length];
    return o;
}

static void queries(NSIndexSet *a, PFIndexSet *b, int step) {
    BOTH("ranges", ranges(a), ranges(b));
    BOTH("description", norm([a description]), norm([b description]));
    BOTH("count", U(a.count), U(b.count));
    BOTH("firstIndex", U(a.firstIndex), U(b.firstIndex));
    BOTH("lastIndex", U(a.lastIndex), U(b.lastIndex));
    for (int k = 0; k < 6; k++) {
        NSUInteger v = pickIndex(); char l[256];
        sprintf(l, "indexGreaterThanIndex:%lu", (unsigned long)v); BOTH(l, U([a indexGreaterThanIndex:v]), U([b indexGreaterThanIndex:v]));
        sprintf(l, "indexLessThanIndex:%lu", (unsigned long)v); BOTH(l, U([a indexLessThanIndex:v]), U([b indexLessThanIndex:v]));
        sprintf(l, "indexGreaterThanOrEqualToIndex:%lu", (unsigned long)v); BOTH(l, U([a indexGreaterThanOrEqualToIndex:v]), U([b indexGreaterThanOrEqualToIndex:v]));
        sprintf(l, "indexLessThanOrEqualToIndex:%lu", (unsigned long)v); BOTH(l, U([a indexLessThanOrEqualToIndex:v]), U([b indexLessThanOrEqualToIndex:v]));
        sprintf(l, "containsIndex:%lu", (unsigned long)v); BOTH(l, B([a containsIndex:v]), B([b containsIndex:v]));
        NSRange r = pickRange(); NSEnumerationOptions o = pickOpts(); int stop = 1 + rand() % 6;
        sprintf(l, "countOfIndexesInRange:{%lu,%lu}", (unsigned long)r.location, (unsigned long)r.length); BOTH(l, U([a countOfIndexesInRange:r]), U([b countOfIndexesInRange:r]));
        sprintf(l, "containsIndexesInRange:{%lu,%lu}", (unsigned long)r.location, (unsigned long)r.length); BOTH(l, B([a containsIndexesInRange:r]), B([b containsIndexesInRange:r]));
        sprintf(l, "intersectsIndexesInRange:{%lu,%lu}", (unsigned long)r.location, (unsigned long)r.length); BOTH(l, B([a intersectsIndexesInRange:r]), B([b intersectsIndexesInRange:r]));
        sprintf(l, "enumerateIndexesInRange:{%lu,%lu} opts %lu stop %d", (unsigned long)r.location, (unsigned long)r.length, (unsigned long)o, stop); BOTH(l, enumDump(a, r, o, stop, NO), enumDump(b, r, o, stop, NO));
        sprintf(l, "enumerateRangesInRange:{%lu,%lu} opts %lu stop %d", (unsigned long)r.location, (unsigned long)r.length, (unsigned long)o, stop); BOTH(l, enumDump(a, r, o, stop, YES), enumDump(b, r, o, stop, YES));
        NSUInteger max = rand() % 9; NSRange gr = pickRange();
        sprintf(l, "getIndexes max %lu range {%lu,%lu}", (unsigned long)max, (unsigned long)gr.location, (unsigned long)gr.length); BOTH(l, getDump(a, max, &gr), getDump(b, max, &gr));
        sprintf(l, "getIndexes max %lu nil range", (unsigned long)max); BOTH(l, getDump(a, max, NULL), getDump(b, max, NULL));
        NSUInteger mod = 2 + rand() % 4;
        BOOL (^pred)(NSUInteger, BOOL *) = ^BOOL(NSUInteger i, BOOL *st) { return i % mod == 0; };
        if ([a countOfIndexesInRange:r] > 2000) continue;
        sprintf(l, "indexInRange:{%lu,%lu} opts %lu mod %lu", (unsigned long)r.location, (unsigned long)r.length, (unsigned long)o, (unsigned long)mod);
        BOTH(l, U([a indexInRange:r options:o passingTest:pred]), U([b indexInRange:r options:o passingTest:pred]));
        if ([a countOfIndexesInRange:r] > 2000) continue;   /* a full enumeration of a huge set would not end */
        sprintf(l, "indexesInRange:{%lu,%lu} opts %lu mod %lu", (unsigned long)r.location, (unsigned long)r.length, (unsigned long)o, (unsigned long)mod);
        BOTH(l, ranges([a indexesInRange:r options:o passingTest:pred]), ranges([b indexesInRange:r options:o passingTest:pred]));
    }
}

typedef struct { int op; NSRange r; NSUInteger v; NSInteger d; NSUInteger v2; NSRange r2; } Op;
static void applyOp(id s, id s2, Op o) {
    switch (o.op) {
    case 0: case 1: [s addIndexesInRange:o.r]; break;
    case 2: [s addIndex:o.v]; break;
    case 3: [s removeIndex:o.v]; break;
    case 4: [s removeIndexesInRange:o.r]; break;
    case 5: [s shiftIndexesStartingAtIndex:o.v by:o.d]; break;
    case 6: [s2 addIndexesInRange:o.r]; break;
    case 7: [s addIndexes:s2]; break;
    case 8: [s removeIndexes:s2]; break;
    case 9: [(o.v2 % 8 == 0 ? s : s2) removeAllIndexes]; break;
    case 10: [s2 addIndexes:s]; break;
    case 11: [s shiftIndexesStartingAtIndex:o.v2 % 48 by:o.d]; break;
    default: [s addIndexesInRange:NSMakeRange(o.v2 % 48, 1 + o.r2.length % 5)]; break;
    }
}

int main(int argc, char **argv) {
    @autoreleasepool {
        setvbuf(stdout, NULL, _IOLBF, 0);
        if (getenv("FN_DIFF_SHOW")) SHOW = atoi(getenv("FN_DIFF_SHOW"));
        int seeds = argc > 1 ? atoi(argv[1]) : 300, steps = argc > 2 ? atoi(argv[2]) : 40;
        printf("NSIndexSet / NSMutableIndexSet differential test: Apple vs ours (PF prefix)\n");
        for (int i = 0; i < 400; i++) {
            NSRange r = pickRangeM(); NSUInteger v = pickIndexM();
            BOTH("indexSetWithIndexesInRange", ranges([NSIndexSet indexSetWithIndexesInRange:r]), ranges([PFIndexSet indexSetWithIndexesInRange:r]));
            BOTH("indexSetWithIndex", ranges([NSIndexSet indexSetWithIndex:v]), ranges([PFIndexSet indexSetWithIndex:v]));
            BOTH("initWithIndexSet:nil", ranges([[NSIndexSet alloc] initWithIndexSet:(id)nil]), ranges([[PFIndexSet alloc] initWithIndexSet:(id)nil]));
        }
        BOTH("indexSet", ranges([NSIndexSet indexSet]), ranges([PFIndexSet indexSet]));
        for (int seed = 1; seed <= seeds; seed++) {
            srand(seed);
            NSMutableIndexSet *a = [NSMutableIndexSet indexSet], *a2 = [NSMutableIndexSet indexSet];
            PFMutableIndexSet *b = [PFMutableIndexSet indexSet], *b2 = [PFMutableIndexSet indexSet];
            for (int step = 0; step < steps; step++) {
                Op o; o.op = rand() % 14; o.r = pickRangeM(); o.v = pickIndexM(); o.d = (rand() % 21) - 10;
                if (rand() % 25 == 0) o.d = NSIntegerMin;
                if (rand() % 40 == 0) o.d = NSIntegerMax;
                o.v2 = (NSUInteger)rand(); o.r2 = NSMakeRange(0, (NSUInteger)rand());
                NSException *ea = nil, *eb = nil; g_cases++;
                @try { applyOp(a, a2, o); } @catch (NSException *e) { ea = e; }
                @try { applyOp(b, b2, o); } @catch (NSException *e) { eb = e; }
                if (![exc(ea) isEqualToString:exc(eb)]) BAD("op %d seed %d step %d r{%lu,%lu} v %lu d %ld: apple [%s] ours [%s]", o.op, seed, step, (unsigned long)o.r.location, (unsigned long)o.r.length, (unsigned long)o.v, (long)o.d, exc(ea).UTF8String, exc(eb).UTF8String);
                /* after an exception the two may have diverged: resynchronise from Apple's state */
                if ((ea || eb) && (o.op == 5 || o.op == 11)) { [a removeAllIndexes]; [b removeAllIndexes]; }
                else if (ea || eb) { [b removeAllIndexes]; [a enumerateRangesUsingBlock:^(NSRange r, BOOL *st) { [b addIndexesInRange:r]; }]; }
                if ([ranges(a) length] > 0 || step % 5 == 0) queries(a, b, step);
                BOTH("a2 ranges", ranges(a2), ranges(b2));
                if (![ranges(a2) isEqualToString:ranges(b2)]) { [b2 removeAllIndexes]; [a2 enumerateRangesUsingBlock:^(NSRange r, BOOL *st) { [b2 addIndexesInRange:r]; }]; }
                BOTH("isEqualToIndexSet", B([a isEqualToIndexSet:a2]), B([b isEqualToIndexSet:b2]));
                BOTH("containsIndexes", B([a containsIndexes:a2]), B([b containsIndexes:b2]));
                BOTH("isEqual", B([a isEqual:a2]), B([b isEqual:b2]));
                BOTH("archive bytes (plist)", [[NSString alloc] initWithData:archive(a, YES) encoding:NSUTF8StringEncoding], [[NSString alloc] initWithData:archive(b, YES) encoding:NSUTF8StringEncoding]);
                BOTH("ours decodes Apple's archive", ranges(unarchiveAs(archive(a, YES), [PFIndexSet class], [PFMutableIndexSet class])), ranges(a));
                BOTH("Apple decodes our archive", ranges(unarchiveAs(archive(b, YES), [NSIndexSet class], [NSMutableIndexSet class])), ranges(b));
                BOTH("decoded class", NSStringFromClass([unarchiveAs(archive(a, YES), [PFIndexSet class], [PFMutableIndexSet class]) class]), @"PFMutableIndexSet");
                BOTH("copy ranges", ranges([a copy]), ranges([b copy]));
                BOTH("mutableCopy ranges", ranges([a mutableCopy]), ranges([b mutableCopy]));
                BOTH("class of copy", [norm(NSStringFromClass([[a copy] class]))  stringByReplacingOccurrencesOfString:@"__" withString:@""], [norm(NSStringFromClass([[b copy] class]))  stringByReplacingOccurrencesOfString:@"__" withString:@""]);
            }
        }
        printf("TOTAL %ld cases, %ld mismatches\n", g_cases, g_bad);
    }
    return g_bad ? 1 : 0;
}
