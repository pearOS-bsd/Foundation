/* NSProcessInfo.m -- see NSProcessInfo.h.  State is in statics, not instance variables, so the
 * methods can also be installed on Apple's class (see functions/interpose).
 * Copyright (c) pearOS contributors. BSD-2-Clause. */
#import "NSProcessInfo.h"
#import "NSUUID.h"   /* the unique string uses our NSUUID */
#include <unistd.h>
#include <stdlib.h>
#include <string.h>
#include <pwd.h>
#include <time.h>
#include <sys/types.h>
#include <sys/sysctl.h>
#ifdef __APPLE__
#include <crt_externs.h>
#include <mach/mach_time.h>
#else
extern char **environ;
#endif

static NSString *gName;            /* setProcessName: */
static NSOperatingSystemVersion gVer; static NSString *gVerString;

static NSString *sysctlString(const char *name) {
    size_t n = 0;
    if (sysctlbyname(name, NULL, &n, NULL, 0) != 0 || n == 0) return nil;
    char *b = malloc(n + 1);
    if (sysctlbyname(name, b, &n, NULL, 0) != 0) { free(b); return nil; }
    b[n] = 0;
    NSString *s = [NSString stringWithUTF8String:b]; free(b); return s;
}
static long long sysctlInt(const char *name) {
    long long v = 0; size_t n = sizeof v; int i32 = 0; size_t n32 = sizeof i32;
    if (sysctlbyname(name, &v, &n, NULL, 0) == 0 && n == sizeof v) return v;
    if (sysctlbyname(name, &i32, &n32, NULL, 0) == 0) return i32;
    return -1;
}
static void loadVersion(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *ver = sysctlString("kern.osproductversion"), *build = sysctlString("kern.osversion");
        if (!ver) {   /* not a Mac kernel: the files of the system, as the Mac programs read them */
            NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:@"/System/Library/CoreServices/SystemVersion.plist"];
            ver = d[@"ProductVersion"]; build = d[@"ProductBuildVersion"];
        }
        NSArray *parts = [ver componentsSeparatedByString:@"."];
        gVer.majorVersion = parts.count > 0 ? [parts[0] integerValue] : 0;
        gVer.minorVersion = parts.count > 1 ? [parts[1] integerValue] : 0;
        gVer.patchVersion = parts.count > 2 ? [parts[2] integerValue] : 0;
        gVerString = [NSString stringWithFormat:@"Version %@ (Build %@)", ver ?: @"0", build ?: @"0"];
    });
}
/* the clock behind globallyUniqueString: raw mach_absolute_time ticks (not nanoseconds: on Apple
 * silicon the tick is 125/3 ns, seen on the CI runner) */
static unsigned long long rawTicks(void) {
#ifdef __APPLE__
    return mach_absolute_time();
#else
    struct timespec ts; clock_gettime(CLOCK_UPTIME, &ts); return (unsigned long long)ts.tv_sec * 1000000000ull + (unsigned long long)ts.tv_nsec;
#endif
}
static unsigned long long nowNs(void) {
#ifdef __APPLE__
    static mach_timebase_info_data_t tb; if (!tb.denom) mach_timebase_info(&tb);
    return mach_absolute_time() * tb.numer / tb.denom;
#else
    struct timespec ts; clock_gettime(CLOCK_UPTIME, &ts); return (unsigned long long)ts.tv_sec * 1000000000ull + (unsigned long long)ts.tv_nsec;
#endif
}

@implementation NSProcessInfo
+ (NSProcessInfo *)processInfo { static NSProcessInfo *p; static dispatch_once_t o; dispatch_once(&o, ^{ p = [[self alloc] init]; }); return p; }

- (NSArray *)arguments {
    NSMutableArray *a = [NSMutableArray array];
#ifdef __APPLE__
    int argc = *_NSGetArgc(); char **argv = *_NSGetArgv();
    for (int i = 0; i < argc; i++) [a addObject:[NSString stringWithUTF8String:argv[i]] ?: @""];
    if (a.count && ![a[0] hasPrefix:@"/"]) {   /* Apple reports the executable by its absolute path */
        char path[4096]; uint32_t n = sizeof path;
        if (_NSGetExecutablePath(path, &n) == 0) a[0] = [[NSString stringWithUTF8String:path] stringByStandardizingPath];
    }
#else
    int mib[4] = {CTL_KERN, KERN_PROC, KERN_PROC_ARGS, getpid()}; size_t n = 0;
    if (sysctl(mib, 4, NULL, &n, NULL, 0) == 0 && n) { char *b = malloc(n); if (sysctl(mib, 4, b, &n, NULL, 0) == 0) for (size_t i = 0; i < n; i += strlen(b + i) + 1) [a addObject:[NSString stringWithUTF8String:b + i] ?: @""]; free(b); }
#endif
    return a;
}
- (NSDictionary *)environment {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
#ifdef __APPLE__
    char **env = *_NSGetEnviron();
#else
    char **env = environ;
#endif
    for (; env && *env; env++) {
        const char *eq = strchr(*env, '=');
        if (!eq) continue;
        NSString *k = [[NSString alloc] initWithBytes:*env length:(NSUInteger)(eq - *env) encoding:NSUTF8StringEncoding];
        NSString *v = [NSString stringWithUTF8String:eq + 1];
        if (k && v) d[k] = v;
    }
    return d;
}
- (NSString *)hostName { char b[256]; if (gethostname(b, sizeof b) != 0) return @"localhost"; b[255] = 0; return [[NSString stringWithUTF8String:b] lowercaseString]; }   /* Apple lower-cases it (seen on the CI runner) */
- (NSString *)processName {
    if (gName) return gName;
    NSArray *a = [self arguments];
    return a.count ? [a[0] lastPathComponent] : [NSString stringWithUTF8String:getprogname()];
}
- (void)setProcessName:(NSString *)n { gName = [n copy]; }
- (int)processIdentifier { return (int)getpid(); }
- (NSString *)globallyUniqueString {
    return [NSString stringWithFormat:@"%@-%d-%016llX", [[NSUUID UUID] UUIDString], (int)getpid(), rawTicks()];
}
- (NSOperatingSystemVersion)operatingSystemVersion { loadVersion(); return gVer; }
- (NSString *)operatingSystemVersionString { loadVersion(); return gVerString; }
- (BOOL)isOperatingSystemAtLeastVersion:(NSOperatingSystemVersion)v {
    NSOperatingSystemVersion c = [self operatingSystemVersion];
    if (c.majorVersion != v.majorVersion) return c.majorVersion > v.majorVersion;
    if (c.minorVersion != v.minorVersion) return c.minorVersion > v.minorVersion;
    return c.patchVersion >= v.patchVersion;
}
- (NSUInteger)processorCount { long long n = sysctlInt("hw.ncpu"); return n > 0 ? (NSUInteger)n : 1; }
- (NSUInteger)activeProcessorCount { long long n = sysctlInt("hw.activecpu"); return n > 0 ? (NSUInteger)n : [self processorCount]; }
- (unsigned long long)physicalMemory { long long n = sysctlInt("hw.memsize"); if (n <= 0) n = sysctlInt("hw.physmem"); return n > 0 ? (unsigned long long)n : 0; }
- (NSTimeInterval)systemUptime { return (NSTimeInterval)nowNs() / 1e9; }
- (NSString *)userName { struct passwd *pw = getpwuid(getuid()); return pw && pw->pw_name ? [NSString stringWithUTF8String:pw->pw_name] : @""; }
- (NSString *)fullUserName {
    struct passwd *pw = getpwuid(getuid());
    if (pw && pw->pw_gecos && *pw->pw_gecos) { NSString *g = [NSString stringWithUTF8String:pw->pw_gecos]; NSRange c = [g rangeOfString:@","]; return c.location == NSNotFound ? g : [g substringToIndex:c.location]; }
    return [self userName];
}
- (BOOL)isLowPowerModeEnabled { return NO; }
- (NSProcessInfoThermalState)thermalState { return NSProcessInfoThermalStateNominal; }
- (BOOL)isMacCatalystApp { return NO; }
- (BOOL)isiOSAppOnMac { return NO; }
@end
