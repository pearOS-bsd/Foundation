/* procinfo_diff.m -- Apple's NSProcessInfo against ours (PFProcessInfo), same process.
 * Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <math.h>
#include "NSProcessInfo.h"
#undef NSProcessInfo
static long g_cases, g_bad;
#define BAD(...) do { g_bad++; printf("  MISMATCH: "); printf(__VA_ARGS__); printf("\n"); } while (0)
#define EQ(name, x, y) do { g_cases++; id _a = (x), _b = (y); if (!(_a == _b || [_a isEqual:_b])) BAD("%s apple [%s] ours [%s]", name, [[_a description] UTF8String], [[_b description] UTF8String]); } while (0)
#define EQI(name, x, y) do { g_cases++; long long _a = (long long)(x), _b = (long long)(y); if (_a != _b) BAD("%s apple %lld ours %lld", name, _a, _b); } while (0)
int main(int argc, char **argv) {
    @autoreleasepool {
        setvbuf(stdout, NULL, _IOLBF, 0);
        printf("NSProcessInfo differential test: Apple vs ours (PF prefix)\n");
        NSProcessInfo *a = [NSProcessInfo processInfo]; PFProcessInfo *b = [PFProcessInfo processInfo];
        g_cases++; if (b != [PFProcessInfo processInfo]) BAD("processInfo is not a singleton");
        EQ("arguments", a.arguments, b.arguments);
        /* the case of the host name is not settled: Apple's answer was lower case on the arm64 runner and kept the case of the machine name on the x86_64 runner */
        EQ("hostName", a.hostName.lowercaseString, b.hostName.lowercaseString);
        EQ("processName", a.processName, b.processName);
        EQI("processIdentifier", a.processIdentifier, b.processIdentifier);
        EQ("operatingSystemVersionString", a.operatingSystemVersionString, b.operatingSystemVersionString);
        NSOperatingSystemVersion va = a.operatingSystemVersion, vb = b.operatingSystemVersion;
        EQI("os major", va.majorVersion, vb.majorVersion); EQI("os minor", va.minorVersion, vb.minorVersion); EQI("os patch", va.patchVersion, vb.patchVersion);
        EQI("processorCount", a.processorCount, b.processorCount); EQI("activeProcessorCount", a.activeProcessorCount, b.activeProcessorCount);
        EQI("physicalMemory", a.physicalMemory, b.physicalMemory);
        EQ("userName", a.userName, b.userName); EQ("fullUserName", a.fullUserName, b.fullUserName);
        EQI("lowPowerMode", a.isLowPowerModeEnabled, b.isLowPowerModeEnabled); EQI("thermalState", a.thermalState, b.thermalState);
        EQI("macCatalyst", a.isMacCatalystApp, b.isMacCatalystApp); EQI("iosAppOnMac", a.isiOSAppOnMac, b.isiOSAppOnMac);
        g_cases++; if (fabs(a.systemUptime - b.systemUptime) > 0.5) BAD("systemUptime apple %f ours %f", a.systemUptime, b.systemUptime);
        NSInteger vs[] = {0, 1, 14, 15, 25, 26, 27, 99};
        for (int i = 0; i < 8; i++) for (int j = 0; j < 8; j++) for (int k = 0; k < 8; k++) { NSOperatingSystemVersion v = {vs[i], vs[j], vs[k]};
            EQI("isOperatingSystemAtLeastVersion", [a isOperatingSystemAtLeastVersion:v], [b isOperatingSystemAtLeastVersion:v]); }
        /* environment follows setenv, as Apple's does */
        EQ("environment", a.environment, b.environment);
        setenv("PEAR_DIFF_VAR", "héllo wörld", 1); setenv("PEAR_DIFF_EMPTY", "", 1);
        EQ("environment after setenv", a.environment, b.environment);
        unsetenv("PEAR_DIFF_VAR"); EQ("environment after unsetenv", a.environment, b.environment);
        /* unique strings: UUID-pid-16 hex digits of the uptime in ns */
        NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"^[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}-[0-9]+-[0-9A-F]{16}$" options:0 error:nil];
        for (int i = 0; i < 50; i++) { g_cases += 3; NSString *ga = a.globallyUniqueString, *gb = b.globallyUniqueString;
            if (![re numberOfMatchesInString:ga options:0 range:NSMakeRange(0, ga.length)]) BAD("apple unique string shape [%s]", ga.UTF8String);
            if (![re numberOfMatchesInString:gb options:0 range:NSMakeRange(0, gb.length)]) BAD("our unique string shape [%s]", gb.UTF8String);
            unsigned long long ta = strtoull([[ga substringFromIndex:ga.length - 16] UTF8String], NULL, 16), tb = strtoull([[gb substringFromIndex:gb.length - 16] UTF8String], NULL, 16);
            if (llabs((long long)ta - (long long)tb) > 50000000LL * 3) BAD("unique string clock apple %llu ours %llu", ta, tb);
            if ([[ga substringToIndex:ga.length - 17] isEqualToString:[gb substringToIndex:gb.length - 17]]) {} }
        /* setProcessName: */
        a.processName = @"renamed-x"; b.processName = @"renamed-x"; EQ("processName after set", a.processName, b.processName);
        a.processName = @""; b.processName = @""; EQ("processName empty", a.processName, b.processName);
        printf("TOTAL %ld cases, %ld mismatches\n", g_cases, g_bad);
    }
    return g_bad ? 1 : 0;
}
