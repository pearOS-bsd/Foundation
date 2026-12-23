/* date_diff.m -- Apple's NSDate against ours (PFDate).  Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <stdlib.h>
#include <execinfo.h>
#include <signal.h>
#include <math.h>
#include "NSDate.h"
#undef NSDate

static long g_cases, g_bad; static int SHOW = 3000;
#define BAD(...) do { g_bad++; if (g_bad <= SHOW) { printf("  MISMATCH: "); printf(__VA_ARGS__); printf("\n"); } } while (0)
#define TRY(var, expr) NSString *var = nil; @try { (void)(expr); var = @"-"; } @catch (NSException *e) { var = [NSString stringWithFormat:@"%@: %@", e.name, [[e.reason stringByReplacingOccurrencesOfString:@"PFDate" withString:@"X"] stringByReplacingOccurrencesOfString:@"__NSTaggedDate" withString:@"X"]]; }
static BOOL same(double a, double b) { return (isnan(a) && isnan(b)) || a == b; }
/* -0.0 is left out: Apple's tagged NSDate stores it as -1.5e-5 */
static double pick(void) {
    static const double sp[] = { 0, 1, -1, 0.5, 0.999999, 86399.999, 86400, -86400, 63113904000.0, -63114076800.0, 1e15, -1e15, 1e300, -1e300, INFINITY, -INFINITY, NAN, 4e10, -4e10, 3e12, 1e18, 1.5e-9, 0.1 };
    int k = rand() % 6;
    if (k == 0) return sp[rand() % (sizeof sp / sizeof *sp)];
    if (k == 1) return (rand() / (double)RAND_MAX - 0.5) * 2e10 + 0.0;
    if (k == 2) return (double)(rand() % 100000) * 86.4 * 7;
    if (k == 3) return (rand() / (double)RAND_MAX - 0.5) * 1e13;
    if (k == 4) return floor((rand() / (double)RAND_MAX - 0.5) * 4e9);
    return (rand() / (double)RAND_MAX - 0.5) * 3e8;
}
static NSString *arch(id o, Class mine) {
    NSKeyedArchiver *a = [[NSKeyedArchiver alloc] initRequiringSecureCoding:YES]; a.outputFormat = NSPropertyListXMLFormat_v1_0;
    if (mine) [a setClassName:@"NSDate" forClass:mine];
    [a encodeObject:o forKey:@"root"]; [a finishEncoding];
    return [[NSString alloc] initWithData:a.encodedData encoding:NSUTF8StringEncoding];
}
static void onsegv(int sig) { void *bt[40]; int n = backtrace(bt, 40); fprintf(stderr, "CRASH signal %d\n", sig); backtrace_symbols_fd(bt, n, 2); _exit(1); }
int main(int argc, char **argv) {
    signal(SIGSEGV, onsegv); signal(SIGBUS, onsegv); signal(SIGABRT, onsegv);
    @autoreleasepool {
        setvbuf(stdout, NULL, _IOLBF, 0); srand(11);
        printf("NSDate differential test: Apple vs ours (PF prefix)\n");
        for (int i = 0; i < 30000; i++) {
            double t = pick(), u = pick(); g_cases += 14;
            NSDate *a = [NSDate dateWithTimeIntervalSinceReferenceDate:t], *a2 = [NSDate dateWithTimeIntervalSinceReferenceDate:u]; PFDate *b = [PFDate dateWithTimeIntervalSinceReferenceDate:t], *b2 = [PFDate dateWithTimeIntervalSinceReferenceDate:u];
            if (!same(a.timeIntervalSinceReferenceDate, b.timeIntervalSinceReferenceDate)) BAD("reference %g apple %.17g ours %.17g", t, a.timeIntervalSinceReferenceDate, b.timeIntervalSinceReferenceDate);
            if (!same(a.timeIntervalSince1970, b.timeIntervalSince1970)) BAD("since1970 %g", t);
            if (!same([a timeIntervalSinceDate:a2], [b timeIntervalSinceDate:b2])) BAD("sinceDate %.17g %.17g apple %.17g ours %.17g", t, u, [a timeIntervalSinceDate:a2], [b timeIntervalSinceDate:b2]);
            if ([a compare:a2] != [b compare:b2]) BAD("compare %g %g apple %ld ours %ld", t, u, (long)[a compare:a2], (long)[b compare:b2]);
            if ([a isEqualToDate:a2] != [b isEqualToDate:b2] || [a isEqual:a2] != [b isEqual:b2]) BAD("isEqual %g %g", t, u);
            if (([a earlierDate:a2] == a) != ([b earlierDate:b2] == b)) BAD("earlierDate %g %g", t, u);
            if (([a laterDate:a2] == a) != ([b laterDate:b2] == b)) BAD("laterDate %g %g", t, u);
            if (isfinite(t) && a.hash != b.hash) BAD("hash %g apple %lu ours %lu", t, (unsigned long)a.hash, (unsigned long)b.hash);
            if (![a.description isEqualToString:b.description]) BAD("description %.17g apple [%s] ours [%s]", t, a.description.UTF8String, b.description.UTF8String);
            if (!same([[a dateByAddingTimeInterval:u] timeIntervalSinceReferenceDate], [[b dateByAddingTimeInterval:u] timeIntervalSinceReferenceDate])) BAD("dateByAdding %g %g", t, u);
            if (!same([[NSDate dateWithTimeIntervalSince1970:t] timeIntervalSinceReferenceDate], [[PFDate dateWithTimeIntervalSince1970:t] timeIntervalSinceReferenceDate])) BAD("dateWithTimeIntervalSince1970 %g", t);
            if (!same([[NSDate dateWithTimeInterval:u sinceDate:a] timeIntervalSinceReferenceDate], [[PFDate dateWithTimeInterval:u sinceDate:b] timeIntervalSinceReferenceDate])) BAD("dateWithTimeInterval %g %g", t, u);
            if ([a copy] != a || [b copy] != b) { }
            if (i % 10 == 0 && !isnan(t)) { g_cases += 3;
                NSString *xa = arch(a, nil), *xb = arch(b, [PFDate class]); if (![xa isEqualToString:xb]) BAD("archive %g\n apple: %s\n ours: %s", t, xa.UTF8String, xb.UTF8String);
                NSKeyedUnarchiver *k = [[NSKeyedUnarchiver alloc] initForReadingFromData:[xa dataUsingEncoding:NSUTF8StringEncoding] error:nil]; k.requiresSecureCoding = NO; [k setClass:[PFDate class] forClassName:@"NSDate"];
                PFDate *d1 = [k decodeObjectForKey:@"root"]; if (!d1 || !same(d1.timeIntervalSinceReferenceDate, t)) BAD("ours decoding Apple's archive %g", t);
                NSKeyedUnarchiver *k2 = [[NSKeyedUnarchiver alloc] initForReadingFromData:[xb dataUsingEncoding:NSUTF8StringEncoding] error:nil]; k2.requiresSecureCoding = NO;
                NSDate *d2 = [k2 decodeObjectForKey:@"root"]; if (!d2 || !same(d2.timeIntervalSinceReferenceDate, t)) BAD("Apple decoding our archive %g", t); }
        }
        { g_cases += 8;
          if (![[NSDate distantPast].description isEqualToString:[PFDate distantPast].description]) BAD("distantPast description apple [%s] ours [%s]", [NSDate distantPast].description.UTF8String, [PFDate distantPast].description.UTF8String);
          if (![[NSDate distantFuture].description isEqualToString:[PFDate distantFuture].description]) BAD("distantFuture description apple [%s] ours [%s]", [NSDate distantFuture].description.UTF8String, [PFDate distantFuture].description.UTF8String);
          if (!same([NSDate distantPast].timeIntervalSinceReferenceDate, [PFDate distantPast].timeIntervalSinceReferenceDate)) BAD("distantPast value apple %.17g ours %.17g", [NSDate distantPast].timeIntervalSinceReferenceDate, [PFDate distantPast].timeIntervalSinceReferenceDate);
          if (!same([NSDate distantFuture].timeIntervalSinceReferenceDate, [PFDate distantFuture].timeIntervalSinceReferenceDate)) BAD("distantFuture value apple %.17g ours %.17g", [NSDate distantFuture].timeIntervalSinceReferenceDate, [PFDate distantFuture].timeIntervalSinceReferenceDate);
          if ([NSDate distantPast] != [NSDate distantPast] || [PFDate distantFuture] != [PFDate distantFuture]) BAD("distant dates are shared objects");
          double n1 = [NSDate date].timeIntervalSinceReferenceDate, n2 = [PFDate date].timeIntervalSinceReferenceDate; if (fabs(n1 - n2) > 5) BAD("now %.3f vs %.3f", n1, n2);
          double s1 = [[NSDate dateWithTimeIntervalSinceNow:100] timeIntervalSinceNow], s2 = [[PFDate dateWithTimeIntervalSinceNow:100] timeIntervalSinceNow]; if (fabs(s1 - s2) > 1 || fabs(s1 - 100) > 1) BAD("sinceNow %.3f %.3f", s1, s2);
          NSDate *a = [NSDate dateWithTimeIntervalSinceReferenceDate:5]; PFDate *b = [PFDate dateWithTimeIntervalSinceReferenceDate:5]; if ([a copy] != a || [b copy] != b) BAD("copy returns self");
          /* nil arguments and non-dates */
          for (int k = 0; k < 4; k++) { double tv[] = { 5, -5, 0, 4e9 }; NSDate *aa = [NSDate dateWithTimeIntervalSinceReferenceDate:tv[k]]; PFDate *bb = [PFDate dateWithTimeIntervalSinceReferenceDate:tv[k]]; g_cases += 3;
              long ra = 0, rb = 0; double da = 0, db = 0; int ea = 0, eb = 0; id xa = nil, xb = nil;
              @try { ra = (long)[aa compare:(id)nil]; } @catch (NSException *e) { ea = 1; } @try { rb = (long)[bb compare:(id)nil]; } @catch (NSException *e) { eb = 1; }
              if (ea != eb || ra != rb) BAD("compare:nil on %g: apple exc %d %ld ours exc %d %ld", tv[k], ea, ra, eb, rb);
              ea = eb = 0; @try { da = [aa timeIntervalSinceDate:(id)nil]; } @catch (NSException *e) { ea = 1; } @try { db = [bb timeIntervalSinceDate:(id)nil]; } @catch (NSException *e) { eb = 1; }
              if (ea != eb || !same(da, db)) BAD("timeIntervalSinceDate:nil on %g: apple exc %d %.17g ours exc %d %.17g", tv[k], ea, da, eb, db);
              ea = eb = 0; @try { xa = [aa earlierDate:(id)nil]; } @catch (NSException *e) { ea = 1; } @try { xb = [bb earlierDate:(id)nil]; } @catch (NSException *e) { eb = 1; }
              if (ea != eb || (xa == aa) != (xb == bb) || (xa == nil) != (xb == nil)) BAD("earlierDate:nil on %g: apple exc %d self %d nil %d ours exc %d self %d nil %d", tv[k], ea, xa == aa, xa == nil, eb, xb == bb, xb == nil);
              ea = eb = 0; @try { xa = [aa laterDate:(id)nil]; } @catch (NSException *e) { ea = 1; } @try { xb = [bb laterDate:(id)nil]; } @catch (NSException *e) { eb = 1; }
              if (ea != eb || (xa == aa) != (xb == bb) || (xa == nil) != (xb == nil)) BAD("laterDate:nil on %g: apple exc %d self %d nil %d ours exc %d self %d nil %d", tv[k], ea, xa == aa, xa == nil, eb, xb == bb, xb == nil); }
          if ([a isEqualToDate:(id)nil] != [b isEqualToDate:(id)nil] || [a isEqual:@"x"] || [b isEqual:@"x"] || [a isEqual:nil] || [b isEqual:nil]) BAD("isEqual nil / non-date");
        }
        printf("TOTAL %ld cases, %ld mismatches\n", g_cases, g_bad);
    }
    return g_bad ? 1 : 0;
}
