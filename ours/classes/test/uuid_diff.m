/* uuid_diff.m -- Apple's NSUUID against ours (PFUUID).  Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <stdlib.h>
#include "NSUUID.h"
#undef NSUUID
static long g_cases, g_bad; static int SHOW = 12;
#define BAD(...) do { g_bad++; if (g_bad <= SHOW) { printf("  MISMATCH: "); printf(__VA_ARGS__); printf("\n"); } } while (0)
static NSString *arch(id o) {
    NSKeyedArchiver *a = [[NSKeyedArchiver alloc] initRequiringSecureCoding:YES]; a.outputFormat = NSPropertyListXMLFormat_v1_0;
    [a setClassName:@"NSUUID" forClass:[PFUUID class]]; [a encodeObject:o forKey:@"root"]; [a finishEncoding];
    return [[NSString alloc] initWithData:a.encodedData encoding:NSUTF8StringEncoding];
}
int main(int argc, char **argv) {
    @autoreleasepool {
        setvbuf(stdout, NULL, _IOLBF, 0); srand(99);
        printf("NSUUID differential test: Apple vs ours (PF prefix)\n");
        NSMutableArray *S = [NSMutableArray arrayWithObjects:@"e621e1f8-c36c-495a-93fc-0c247a3e6e5f", @"E621E1F8-C36C-495A-93FC-0C247A3E6E5F", @"e621e1f8c36c495a93fc0c247a3e6e5f", @"{e621e1f8-c36c-495a-93fc-0c247a3e6e5f}", @"", @" e621e1f8-c36c-495a-93fc-0c247a3e6e5f", @"e621e1f8-c36c-495a-93fc-0c247a3e6e5f\n", @"00000000-0000-0000-0000-000000000000", @"ffffffff-ffff-ffff-ffff-ffffffffffff", @"e621e1f8-c36c-495a-93fc-0c247a3e6e5é", @"e621e1f8_c36c_495a_93fc_0c247a3e6e5f", @"0xe621e1f-c36c-495a-93fc-0c247a3e6e5f", nil];
        const char *hex = "0123456789abcdefABCDEF"; const char *junk = "-gG{} _x\t";
        for (int i = 0; i < 20000; i++) {
            char b[40]; const char *t = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"; int n = (int)strlen(t); strcpy(b, t);
            for (int k = 0; k < n; k++) if (b[k] == 'x') b[k] = hex[rand() % 22];
            int mut = rand() % 4; while (mut--) { int pos = rand() % n; b[pos] = (rand() % 3) ? junk[rand() % 9] : hex[rand() % 22]; }
            if (rand() % 30 == 0) b[rand() % 36] = 0;
            [S addObject:[NSString stringWithUTF8String:b] ?: @""]; }
        for (NSString *s in S) { g_cases++;
            NSUUID *a = [[NSUUID alloc] initWithUUIDString:s]; PFUUID *b = [[PFUUID alloc] initWithUUIDString:s];
            if ((a == nil) != (b == nil) || (a && ![[a UUIDString] isEqualToString:[b UUIDString]])) BAD("initWithUUIDString:[%s] apple %s ours %s", s.UTF8String, [[a UUIDString] UTF8String] ?: "nil", [[b UUIDString] UTF8String] ?: "nil");
            if (a) { g_cases += 4;
                if (![[a description] isEqualToString:[b description]]) BAD("description");
                if (![arch(a) isEqualToString:arch(b)]) BAD("archive of %s", s.UTF8String);
                NSKeyedUnarchiver *u = [[NSKeyedUnarchiver alloc] initForReadingFromData:[arch(a) dataUsingEncoding:NSUTF8StringEncoding] error:nil]; u.requiresSecureCoding = NO; [u setClass:[PFUUID class] forClassName:@"NSUUID"];
                PFUUID *d1 = [u decodeObjectForKey:@"root"]; if (![[d1 UUIDString] isEqualToString:[a UUIDString]]) BAD("ours decoding Apple's archive");
                NSKeyedUnarchiver *u2 = [[NSKeyedUnarchiver alloc] initForReadingFromData:[arch(b) dataUsingEncoding:NSUTF8StringEncoding] error:nil]; u2.requiresSecureCoding = NO;
                NSUUID *d2 = [u2 decodeObjectForKey:@"root"]; if (![[d2 UUIDString] isEqualToString:[b UUIDString]]) BAD("Apple decoding our archive");
                if ([a copy] != a || [b copy] != b) BAD("copy returns self");
            }
        }
        for (int i = 0; i < 5000; i++) { unsigned char x[16], y[16]; for (int k = 0; k < 16; k++) { x[k] = rand(); y[k] = (rand() % 3) ? x[k] : rand(); }
            if (rand() % 5 == 0) memcpy(y, x, 16);
            NSUUID *a1 = [[NSUUID alloc] initWithUUIDBytes:x], *a2 = [[NSUUID alloc] initWithUUIDBytes:y]; PFUUID *b1 = [[PFUUID alloc] initWithUUIDBytes:x], *b2 = [[PFUUID alloc] initWithUUIDBytes:y];
            g_cases += 4;
            if (![[a1 UUIDString] isEqualToString:[b1 UUIDString]]) BAD("UUIDString from bytes");
            if ([a1 compare:a2] != [b1 compare:b2]) BAD("compare: apple %ld ours %ld", (long)[a1 compare:a2], (long)[b1 compare:b2]);
            if ([a1 isEqual:a2] != [b1 isEqual:b2]) BAD("isEqual");
            unsigned char o1[16], o2[16]; [a1 getUUIDBytes:o1]; [b1 getUUIDBytes:o2]; if (memcmp(o1, o2, 16)) BAD("getUUIDBytes"); }
        { g_cases += 2; NSUUID *a = [[NSUUID alloc] initWithUUIDString:(id)nil]; PFUUID *b = [[PFUUID alloc] initWithUUIDString:(id)nil]; if ((a == nil) != (b == nil)) BAD("initWithUUIDString:nil");
          NSUUID *an = [[NSUUID alloc] initWithUUIDBytes:NULL]; PFUUID *bn = [[PFUUID alloc] initWithUUIDBytes:NULL]; if (![[an UUIDString] isEqualToString:[bn UUIDString]]) BAD("initWithUUIDBytes:NULL apple %s ours %s", [[an UUIDString] UTF8String], [[bn UUIDString] UTF8String]); }
        for (int i = 0; i < 2000; i++) { g_cases++; PFUUID *r = [PFUUID UUID]; unsigned char x[16]; [r getUUIDBytes:x]; if ((x[6] >> 4) != 4 || (x[8] >> 6) != 2) BAD("random UUID version/variant"); NSUUID *s = [[NSUUID alloc] initWithUUIDString:[r UUIDString]]; if (!s) BAD("random UUID string does not parse"); }
        printf("TOTAL %ld cases, %ld mismatches\n", g_cases, g_bad);
    }
    return g_bad ? 1 : 0;
}
