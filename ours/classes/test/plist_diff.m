/* plist_diff.m -- Apple's NSPropertyListSerialization against ours (PFPropertyListSerialization):
 * random property lists written in every format and options, random damage to the bytes,
 * every error path and argument combination.  Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <stdlib.h>
#include "NSPropertyListSerialization.h"
#undef NSPropertyListSerialization
static long g_cases, g_bad; static int SHOW = 10;
#define BAD(...) do { g_bad++; if (g_bad <= SHOW) { printf("  MISMATCH: "); printf(__VA_ARGS__); printf("\n"); } } while (0)
typedef NSData *(*WriteFn)(id, SEL, id, NSPropertyListFormat, NSPropertyListWriteOptions, NSError **);
static NSString *errText(NSError *e) { return e ? [NSString stringWithFormat:@"%@ %ld %@", e.domain, (long)e.code, [e.userInfo description]] : @"nil"; }
static id randomPlist(int depth) {
    int k = rand() % (depth > 3 ? 6 : 9);
    switch (k) {
    case 0: return [NSString stringWithFormat:@"s%dé中", rand() % 1000];
    case 1: return @(rand() % 100000 - 50000);
    case 2: return @((double)(rand() % 100000) / 7.0);
    case 3: return rand() % 2 ? @YES : @NO;
    case 4: { unsigned char b[8]; for (int i = 0; i < 8; i++) b[i] = rand(); return [NSData dataWithBytes:b length:(NSUInteger)(rand() % 9)]; }
    case 5: return [NSDate dateWithTimeIntervalSinceReferenceDate:(double)(rand() % 1000000000)];
    case 6: case 7: { NSMutableArray *a = [NSMutableArray array]; int n = rand() % 5; while (n--) [a addObject:randomPlist(depth + 1)]; return a; }
    default: { NSMutableDictionary *d = [NSMutableDictionary dictionary]; int n = rand() % 5; while (n--) d[[NSString stringWithFormat:@"k%d", rand() % 20]] = randomPlist(depth + 1); return d; }
    }
}
static id badPlist(void) { int k = rand() % 5; return k == 0 ? (id)[NSNull null] : k == 1 ? (id)@{@1: @"numkey"} : k == 2 ? (id)@[@[[NSObject new]]] : k == 3 ? (id)@{@"a": [NSNull null]} : (id)[NSURL URLWithString:@"http://x"]; }

int main(int argc, char **argv) {
    @autoreleasepool {
        setvbuf(stdout, NULL, _IOLBF, 0);
        if (getenv("FN_DIFF_SHOW")) SHOW = atoi(getenv("FN_DIFF_SHOW"));
        int seeds = argc > 1 ? atoi(argv[1]) : 3000;
        printf("NSPropertyListSerialization differential test: Apple vs ours (PF prefix)\n");
        Class A = [NSPropertyListSerialization class], B = [PFPropertyListSerialization class];
        NSPropertyListFormat fmts[] = {NSPropertyListXMLFormat_v1_0, NSPropertyListBinaryFormat_v1_0, NSPropertyListOpenStepFormat, 99, 0};
        for (int seed = 1; seed <= seeds; seed++) { srand(seed);
            id pl = (rand() % 12 == 0) ? badPlist() : randomPlist(0); if (rand() % 40 == 0) pl = nil;
            NSPropertyListFormat f = fmts[rand() % 5]; NSPropertyListWriteOptions wo = rand() % 6 == 0 ? 7 : 0;
            NSError *ea = nil, *eb = nil; g_cases++;
            NSData *da = [A dataWithPropertyList:pl format:f options:wo error:&ea], *db = [B dataWithPropertyList:pl format:f options:wo error:&eb];
            if ((da == nil) != (db == nil) || (da && ![da isEqualToData:db]) || ![errText(ea) isEqualToString:errText(eb)]) BAD("write seed %d format %ld: apple %lu bytes err %s ours %lu bytes err %s", seed, (long)f, (unsigned long)da.length, errText(ea).UTF8String, (unsigned long)db.length, errText(eb).UTF8String);
            g_cases++; if ([A propertyList:pl isValidForFormat:f] != [B propertyList:pl isValidForFormat:f]) BAD("isValidForFormat seed %d", seed);
            NSError *e3 = nil; g_cases++; NSData *d3 = [B dataWithPropertyList:pl format:f options:wo error:NULL]; NSData *d4 = [A dataWithPropertyList:pl format:f options:wo error:NULL]; (void)e3; if ((d3 == nil) != (d4 == nil)) BAD("NULL error argument");
            /* read: valid data, damaged data, mutability options */
            NSData *src = [A dataWithPropertyList:randomPlist(0) format:(rand() % 2) ? NSPropertyListXMLFormat_v1_0 : NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];
            if (src && rand() % 2) { NSMutableData *m = [src mutableCopy]; int n = 1 + rand() % 3; while (n--) if (m.length) ((unsigned char *)m.mutableBytes)[rand() % m.length] = (unsigned char)rand(); if (rand() % 4 == 0 && m.length) m.length = (NSUInteger)rand() % m.length; src = m; }
            if (rand() % 15 == 0) src = [@"(1, \"two\", {a = b; c = (d, e);})" dataUsingEncoding:NSUTF8StringEncoding];
            if (rand() % 25 == 0) src = [NSData data];
            for (int mo = 0; mo < 4; mo++) { NSPropertyListFormat fa = 77, fb = 77; ea = eb = nil; g_cases++; id ra, rb; NSException *xa = nil, *xb = nil;
                @try { ra = [A propertyListWithData:src options:(NSPropertyListReadOptions)mo format:&fa error:&ea]; } @catch (NSException *x) { xa = x; }
                @try { rb = [B propertyListWithData:src options:(NSPropertyListReadOptions)mo format:&fb error:&eb]; } @catch (NSException *x) { xb = x; }
                NSString *ta = [NSString stringWithFormat:@"%@|%@|%ld|%@|%@|%@", [ra description], ra ? NSStringFromClass([ra class]) : @"-", (long)fa, errText(ea), xa.name, xa.reason], *tb = [NSString stringWithFormat:@"%@|%@|%ld|%@|%@|%@", [rb description], rb ? NSStringFromClass([rb class]) : @"-", (long)fb, errText(eb), xb.name, xb.reason];
                if (![ta isEqualToString:tb]) BAD("read seed %d options %d: apple [%s] ours [%s]", seed, mo, ta.UTF8String, tb.UTF8String);
                if ([ra isKindOfClass:[NSDictionary class]] || [ra isKindOfClass:[NSArray class]]) { g_cases++; if ([ra isKindOfClass:[NSMutableDictionary class]] != [rb isKindOfClass:[NSMutableDictionary class]] || [ra isKindOfClass:[NSMutableArray class]] != [rb isKindOfClass:[NSMutableArray class]]) BAD("mutability of container, options %d", mo); } }
            { NSPropertyListFormat fa, fb; g_cases++; NSError *x1 = nil, *x2 = nil; id ra = [A propertyListWithData:src ?: [NSData data] options:0 format:NULL error:NULL], rb = [B propertyListWithData:src ?: [NSData data] options:0 format:NULL error:NULL]; (void)fa; (void)fb; (void)x1; (void)x2; if (((ra == nil) != (rb == nil))) BAD("NULL format/error"); }
            /* deprecated entry points */
            { NSString *sa = @"unset", *sb = @"unset"; g_cases++; NSPropertyListFormat fa = 0, fb = 0;
              id ra = [A propertyListFromData:src ?: [NSData data] mutabilityOption:NSPropertyListMutableContainers format:&fa errorDescription:&sa], rb = [B propertyListFromData:src ?: [NSData data] mutabilityOption:NSPropertyListMutableContainers format:&fb errorDescription:&sb];
              if (![([ra description] ?: @"nil") isEqualToString:([rb description] ?: @"nil")] || fa != fb || ![(sa ?: @"nil") isEqualToString:(sb ?: @"nil")]) BAD("propertyListFromData seed %d: apple err [%s] fmt %ld result [%s] ours err [%s] fmt %ld result [%s]", seed, sa.UTF8String, (long)fa, [[ra description] UTF8String], sb.UTF8String, (long)fb, [[rb description] UTF8String]);
              sa = sb = @"unset"; NSData *wa = [A dataFromPropertyList:pl format:f errorDescription:&sa], *wb = [B dataFromPropertyList:pl format:f errorDescription:&sb];
              if ((wa == nil) != (wb == nil) || (wa && ![wa isEqualToData:wb]) || ![(sa ?: @"nil") isEqualToString:(sb ?: @"nil")]) BAD("dataFromPropertyList seed %d: apple err [%s] ours [%s]", seed, sa.UTF8String, sb.UTF8String); g_cases++; }
        }
        { g_cases++; NSException *xa = nil, *xb = nil; @try { [A propertyListWithData:(id)nil options:0 format:NULL error:NULL]; } @catch (NSException *x) { xa = x; } @try { [B propertyListWithData:(id)nil options:0 format:NULL error:NULL]; } @catch (NSException *x) { xb = x; }
          if (![xa.name isEqual:xb.name] || ![xa.reason isEqual:xb.reason]) BAD("nil data: apple [%s %s] ours [%s %s]", xa.name.UTF8String, xa.reason.UTF8String, xb.name.UTF8String, xb.reason.UTF8String); }
        /* streams */
        for (int i = 0; i < 200; i++) { srand(i); id pl = randomPlist(0); NSPropertyListFormat f = i % 2 ? NSPropertyListXMLFormat_v1_0 : NSPropertyListBinaryFormat_v1_0; g_cases++;
            NSOutputStream *oa = [NSOutputStream outputStreamToMemory], *ob = [NSOutputStream outputStreamToMemory]; [oa open]; [ob open]; NSError *ea = nil, *eb = nil;
            NSInteger na = [A writePropertyList:pl toStream:oa format:f options:0 error:&ea], nb = [B writePropertyList:pl toStream:ob format:f options:0 error:&eb];
            NSData *wa = [oa propertyForKey:NSStreamDataWrittenToMemoryStreamKey], *wb = [ob propertyForKey:NSStreamDataWrittenToMemoryStreamKey];
            if (na != nb || ![wa isEqualToData:wb] || ![errText(ea) isEqualToString:errText(eb)]) BAD("writePropertyList:toStream: %ld vs %ld", (long)na, (long)nb);
            g_cases++; NSInputStream *ia = [NSInputStream inputStreamWithData:wa], *ib = [NSInputStream inputStreamWithData:wb]; [ia open]; [ib open]; NSPropertyListFormat fa = 0, fb = 0;
            id ra = [A propertyListWithStream:ia options:0 format:&fa error:&ea], rb = [B propertyListWithStream:ib options:0 format:&fb error:&eb];
            if (![([ra description] ?: @"nil") isEqual:([rb description] ?: @"nil")] || fa != fb || ![errText(ea) isEqualToString:errText(eb)]) BAD("propertyListWithStream:"); }
        printf("TOTAL %ld cases, %ld mismatches\n", g_cases, g_bad);
    }
    return g_bad ? 1 : 0;
}
