/* assert_diff.m -- Apple's NSAssertionHandler against ours (PFAssertionHandler).
 * Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include "NSAssertionHandler.h"
#undef NSAssertionHandler
static long g_cases, g_bad;
#define BAD(...) do { g_bad++; if (g_bad <= 12) { printf("  MISMATCH: "); printf(__VA_ARGS__); printf("\n"); } } while (0)
static NSString *describe(NSException *e) {
    if (!e) return @"no exception";
    NSMutableString *s = [NSMutableString stringWithFormat:@"%@ [%@] ui:", e.name, e.reason];
    for (NSString *k in [e.userInfo.allKeys sortedArrayUsingSelector:@selector(compare:)]) { id v = e.userInfo[k]; [s appendFormat:@" %@=(%@)%@", k, [v isKindOfClass:[NSString class]] ? @"string" : @"other", v]; }
    return s;
}
int main(void) {
    @autoreleasepool {
        setvbuf(stdout, NULL, _IOLBF, 0);
        printf("NSAssertionHandler differential test: Apple vs ours (PF prefix)\n");
        NSAssertionHandler *a = [NSAssertionHandler currentHandler]; PFAssertionHandler *b = [PFAssertionHandler currentHandler];
        g_cases++; if (a != [NSAssertionHandler currentHandler] || b != [PFAssertionHandler currentHandler]) BAD("currentHandler is not stable");
        { g_cases++; __block id oa = nil, ob = nil; NSThread *t = [[NSThread alloc] initWithBlock:^{ oa = [NSAssertionHandler currentHandler]; ob = [PFAssertionHandler currentHandler]; }]; [t start]; while (!oa || !ob) usleep(1000);
          if ((oa == a) || (ob == b)) BAD("handler is not per thread"); }
        { g_cases++; NSMutableDictionary *d = [[NSThread currentThread] threadDictionary]; if (!d[@"NSAssertionHandler"]) BAD("thread dictionary key missing"); }
        NSString *files[] = {@"f.c", nil, @"", @"/long/path/file.m", @"unicodé.m"};
        NSInteger lines[] = {0, 1, -5, 99999999999L, 7};
        NSString *fmts[] = {nil, @"", @"plain", @"d %d", @"%@ %%", @"%s", @"long %@"};
        for (int fi = 0; fi < 5; fi++) for (int li = 0; li < 5; li++) for (int mi = 0; mi < 7; mi++) {
            NSString *fmt = fmts[mi]; id arg = mi == 4 || mi == 6 ? (id)@"arg" : nil;
            NSException *ea = nil, *eb = nil; NSString *ra, *rb;
            #define CALLF(h) if (mi == 3) [h handleFailureInFunction:@"fn" file:files[fi] lineNumber:lines[li] description:fmt, 9]; else if (mi == 5) [h handleFailureInFunction:@"fn" file:files[fi] lineNumber:lines[li] description:fmt, "cstr"]; else if (arg) [h handleFailureInFunction:@"fn" file:files[fi] lineNumber:lines[li] description:fmt, arg]; else [h handleFailureInFunction:@"fn" file:files[fi] lineNumber:lines[li] description:fmt];
            @try { CALLF(a) } @catch (NSException *e) { ea = e; } @try { CALLF(b) } @catch (NSException *e) { eb = e; }
            ra = describe(ea); rb = describe(eb); g_cases++; if (![ra isEqualToString:rb]) BAD("InFunction file %@ line %ld fmt %@: apple %s ours %s", files[fi], (long)lines[li], fmts[mi], ra.UTF8String, rb.UTF8String);
            id objs[] = {@"str", [NSString class], nil, @[@1]};
            for (int oi = 0; oi < 4; oi++) { ea = eb = nil;
                #define CALLM(h) if (mi == 3) [h handleFailureInMethod:@selector(foo:) object:objs[oi] file:files[fi] lineNumber:lines[li] description:fmt, 9]; else if (mi == 5) [h handleFailureInMethod:@selector(foo:) object:objs[oi] file:files[fi] lineNumber:lines[li] description:fmt, "cstr"]; else if (arg) [h handleFailureInMethod:@selector(foo:) object:objs[oi] file:files[fi] lineNumber:lines[li] description:fmt, arg]; else [h handleFailureInMethod:@selector(foo:) object:objs[oi] file:files[fi] lineNumber:lines[li] description:fmt];
                @try { CALLM(a) } @catch (NSException *e) { ea = e; } @try { CALLM(b) } @catch (NSException *e) { eb = e; }
                ra = describe(ea); rb = describe(eb); g_cases++; if (![ra isEqualToString:rb]) BAD("InMethod file %@ line %ld fmt %@ obj %d: apple %s ours %s", files[fi], (long)lines[li], fmts[mi], oi, ra.UTF8String, rb.UTF8String); }
        }
        printf("TOTAL %ld cases, %ld mismatches\n", g_cases, g_bad);
    }
    return g_bad ? 1 : 0;
}
