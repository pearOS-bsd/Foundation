/* NSRange.m -- Foundation range functions.  Behaviour measured against Apple's
 * Foundation (test/fn_diff.m).  Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <stdlib.h>
#include <limits.h>
#include "pear_rename.h"

NSString *NSStringFromRange(NSRange r) {
    return [NSString stringWithFormat:@"{%lu, %lu}", (unsigned long)r.location, (unsigned long)r.length];
}

NSRange NSRangeFromString(NSString *s) {
    NSRange r = {0, 0};
    if (s == nil) return r;
    const char *p = [s UTF8String];
    if (p == NULL) return r;
    unsigned long long v[2] = {0, 0};
    int n = 0;
    while (*p && n < 2) {
        const char *q = p;
        if (*q == '+' || *q == '-') q++;
        if (*q < '0' || *q > '9') {
            /* a lone '+' counts as a zero, a lone '-' is skipped (measured) */
            if (*p == '+') { v[n++] = 0; p = q; } else p++;
            continue;
        }
        char *end = NULL;
        v[n++] = strtoull(q, &end, 0);
        p = (end && end > q) ? end : q + 1;
    }
    r.location = (NSUInteger)v[0];
    r.length = (NSUInteger)v[1];
    return r;
}

NSRange NSUnionRange(NSRange a, NSRange b) {
    NSUInteger max1 = NSMaxRange(a), max2 = NSMaxRange(b);
    NSUInteger max = max1 > max2 ? max1 : max2;
    NSUInteger loc = a.location < b.location ? a.location : b.location;
    return NSMakeRange(loc, max - loc);
}

NSRange NSIntersectionRange(NSRange a, NSRange b) {
    NSUInteger max1 = NSMaxRange(a), max2 = NSMaxRange(b);
    /* Apple's order of tests; the comparison with the wrapped-around end
     * (max2 < max1 after overflow) is what its results show. */
    if (a.location == b.location) {
        if (a.length == 0 && b.length == 0) return NSMakeRange(0, 0);
        return NSMakeRange(a.location, a.length < b.length ? a.length : b.length);
    }
    if (a.location < b.location) {
        if (b.location >= max1) return NSMakeRange(0, 0);
        return NSMakeRange(b.location, max2 > max1 ? max1 - b.location : b.length);
    }
    if (a.location >= max2) return NSMakeRange(0, 0);
    return NSMakeRange(a.location, max1 > max2 ? max2 - a.location : a.length);
}
