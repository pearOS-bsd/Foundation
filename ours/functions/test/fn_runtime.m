/* fn_runtime.m -- differential tests of the non-geometry functions: runtime
 * string functions, paths, user names, string constants, NSLog.
 * Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <string.h>
#include <stdlib.h>
#include <unistd.h>
#include "pear_decl.h"
#ifdef __APPLE__
#include <sys/xattr.h>
#endif

static void (*T_begin)(const char *); static void (*T_end)(void); static void (*T_bad)(const char *); static void (*T_case)(void);
static void bad(NSString *fmt, ...) NS_FORMAT_FUNCTION(1, 2);
static void bad(NSString *fmt, ...) { va_list ap; va_start(ap, fmt); NSString *s = [[NSString alloc] initWithFormat:fmt arguments:ap]; va_end(ap); T_bad(s.UTF8String); }
static BOOL same(id a, id b) { return a == b || [a isEqual:b]; }

/* ---- child modes ---------------------------------------------------------- */
static const char *kMsgs[] = {"hello %d %@ %.2f", "no newline\n", "two\nlines", "%@", "", "percent %% done", "unicode \u00e9\u4e2d", "obj %@", "  leading", "trailing  ", "\n", "a\n\n"};
static void child_paths(int ours) {
    @autoreleasepool {
        NSString *(*home)(void) = ours ? pear_NSHomeDirectory : NSHomeDirectory;
        NSString *(*tmp)(void) = ours ? pear_NSTemporaryDirectory : NSTemporaryDirectory;
        NSString *(*user)(void) = ours ? pear_NSUserName : NSUserName;
        NSString *(*full)(void) = ours ? pear_NSFullUserName : NSFullUserName;
        NSString *(*root)(void) = ours ? pear_NSOpenStepRootDirectory : NSOpenStepRootDirectory;
        NSString *(*forUser)(NSString *) = ours ? pear_NSHomeDirectoryForUser : NSHomeDirectoryForUser;
        printf("home=%s\ntmp=%s\nuser=%s\nfull=%s\nroot=%s\n", home().UTF8String, tmp().UTF8String, user().UTF8String, full().UTF8String, root().UTF8String);
        NSString *us[] = {@"root", @"nobody", @"daemon", @"nosuchuser_x", @"", nil};
        for (int i = 0; i < 6; i++) printf("forUser(%s)=%s\n", us[i].UTF8String ?: "nil", forUser(us[i]).UTF8String ?: "(nil)");
    }
}
static void child_log(int ours, int idx) {
    @autoreleasepool {
        const char *m = kMsgs[idx];
        NSString *f = [NSString stringWithUTF8String:m];
        id arg = [f containsString:@"%@"] ? ([f hasPrefix:@"obj"] ? (id)@[@1, @2] : (id)@"") : nil;
        if (idx == 0) { if (ours) pear_NSLog(f, 42, @"str", 3.14159); else NSLog(f, 42, @"str", 3.14159); }
        else if (arg) { if (ours) pear_NSLog(f, arg); else NSLog(f, arg); }
        else { if (ours) pear_NSLog(@"%s", m); else NSLog(@"%s", m); }
        if (idx == 0) { if (ours) pear_NSLog(@"second"); else NSLog(@"second"); }
    }
}
int fn_child_main(int argc, char **argv) {
    if (argc >= 3 && !strcmp(argv[1], "--child-paths")) { child_paths(atoi(argv[2])); return 0; }
    if (argc >= 4 && !strcmp(argv[1], "--child-log")) { child_log(atoi(argv[2]), atoi(argv[3])); return 0; }
    return -1;
}

static NSString *run(NSString *envPrefix, NSString *args) {
    NSString *cmd = [NSString stringWithFormat:@"%@ %@ %@ 2>&1", envPrefix, [[NSProcessInfo processInfo] arguments][0], args];
    FILE *f = popen(cmd.UTF8String, "r"); NSMutableData *d = [NSMutableData data]; char buf[4096]; size_t n;
    while ((n = fread(buf, 1, sizeof buf, f)) > 0) [d appendBytes:buf length:n];
    pclose(f);
    return [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding] ?: @"(undecodable)";
}

/* "2026-12-14 22:07:29.325 name[3447:19833] msg": blank the parts that cannot be equal */
static NSString *normLog(NSString *s) {
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"^\\d{4}-\\d\\d-\\d\\d \\d\\d:\\d\\d:\\d\\d\\.\\d{3} (\\S+)\\[(\\d+):(\\d+)\\]" options:NSRegularExpressionAnchorsMatchLines error:nil];
    return [re stringByReplacingMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:@"TS $1[PID:TID]"];
}

void run_runtime_tests(void(*b)(const char*), void(*e)(void), void(*bd)(const char*), void(*cs)(void)) {
    T_begin = b; T_end = e; T_bad = bd; T_case = cs;

    T_begin("selector/class/protocol strings");
    NSString *sels[] = {@"init", @"initWithFormat:", @"a:b:c:", @"", @"has space", @"\u00e9", @"alloc", @"NSObject", nil};
    for (int i = 0; i < 9; i++) { T_case();
        SEL a = NSSelectorFromString(sels[i]), o = pear_NSSelectorFromString(sels[i]);
        if (a != o) bad(@"NSSelectorFromString(%@) apple %p ours %p", sels[i], a, o);
        T_case(); if (!same(NSStringFromSelector(a), pear_NSStringFromSelector(a))) bad(@"NSStringFromSelector %@", sels[i]); }
    T_case(); if (pear_NSStringFromSelector(NULL) != nil || NSStringFromSelector(NULL) != nil) bad(@"NSStringFromSelector(NULL)");
    NSString *cls[] = {@"NSObject", @"NSString", @"__NSCFConstantString", @"NSMutableArray", @"NoSuchClassXYZ", @"", @"Protocol", @"NSObject\u00e9", nil};
    for (int i = 0; i < 9; i++) { T_case();
        Class a = NSClassFromString(cls[i]), o = pear_NSClassFromString(cls[i]);
        if (a != o) bad(@"NSClassFromString(%@) apple %p ours %p", cls[i], (__bridge void *)a, (__bridge void *)o);
        T_case(); if (!same(NSStringFromClass(a), pear_NSStringFromClass(a))) bad(@"NSStringFromClass %@", cls[i]); }
    T_case(); if (pear_NSStringFromClass(Nil) != nil) bad(@"NSStringFromClass(Nil)");
    NSString *prs[] = {@"NSObject", @"NSCopying", @"NSCoding", @"NSSecureCoding", @"NoSuchProto", @"", nil};
    for (int i = 0; i < 7; i++) { T_case();
        Protocol *a = NSProtocolFromString(prs[i]), *o = pear_NSProtocolFromString(prs[i]);
        if (a != o) bad(@"NSProtocolFromString(%@) apple %p ours %p", prs[i], (__bridge void *)a, (__bridge void *)o);
        T_case(); if (!same(NSStringFromProtocol(a), pear_NSStringFromProtocol(a))) bad(@"NSStringFromProtocol %@", prs[i]); }
    T_end();

    T_begin("NSSearchPathForDirectoriesInDomains");
    NSUInteger masks[] = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 0xa, 0xb, 0xc, 0xd, 0xe, 0xf, 0x10, 0x11, 0x12, 0x14, 0x18, 0x1f, 0x20, 0x21, 0x3f, 0x7f, 0x100, 0x8000, 0xfffe, 0xffff, 0xfffff, 0xffffffffUL, (NSUInteger)-1};
    for (int d = -2; d <= 140; d++) for (unsigned m = 0; m < sizeof masks / sizeof *masks; m++) for (int ex = 0; ex < 2; ex++) { T_case();
        NSArray *a = NSSearchPathForDirectoriesInDomains(d, masks[m], ex), *o = pear_NSSearchPathForDirectoriesInDomains(d, masks[m], ex);
        /* dir 23 (NSApplicationScriptsDirectory) answers on some macOS versions (the CI runner's) and
         * not on 26.7.2, our reference: not compared where Apple answers */
        if (d == 23 && a.count) continue;
        if (!same(a, o)) bad(@"dir %d mask %lx expand %d: apple %@ ours %@", d, (unsigned long)masks[m], ex, a, o); }
    T_end();

    T_begin("paths and user names (in child processes, env varied)");
    NSString *envs[] = {@"", @"CFFIXED_USER_HOME=/tmp/cfhome", @"HOME=/tmp/h", @"TMPDIR=/tmp/t", @"TMPDIR=/tmp/t/", @"env -u HOME", @"USER=zzz LOGNAME=zzz", @"CFFIXED_USER_HOME= HOME=/x"};
    for (int i = 0; i < 8; i++) { T_case();
        NSString *a = run(envs[i], @"--child-paths 0"), *o = run(envs[i], @"--child-paths 1");
#ifndef __APPLE__
        NSString *tmpFix = nil; (void)tmpFix;
#endif
        if (![a isEqualToString:o]) bad(@"env [%@]:\n--- apple\n%@--- ours\n%@", envs[i], a, o); }
    T_end();

    T_begin("HFS type codes, NSHFSTypeOfFile, zones");
    for (unsigned long long i = 0; i < 70000; i++) { T_case();
        unsigned int code = i < 65536 ? (unsigned int)(i * 65537u) : arc4random();
        if (!same(NSFileTypeForHFSTypeCode(code), pear_NSFileTypeForHFSTypeCode(code))) bad(@"NSFileTypeForHFSTypeCode(%08x): apple [%@] ours [%@]", code, NSFileTypeForHFSTypeCode(code), pear_NSFileTypeForHFSTypeCode(code)); }
#ifdef __APPLE__
    {   NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:@"pear-hfs-diff"]; [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
        NSString *f = [dir stringByAppendingPathComponent:@"f"]; [@"x" writeToFile:f atomically:YES encoding:NSUTF8StringEncoding error:nil];
        unsigned char codes[][4] = {{'T','E','X','T'}, {0,0,0,0}, {0xff,0xfe,0x80,1}, {'A','P','P','L'}, {0x7f,0x20,0x9f,0xa0}};
        for (int i = 0; i < 6; i++) { T_case(); if (i < 5) { unsigned char fi[32] = {0}; memcpy(fi, codes[i], 4); setxattr(f.fileSystemRepresentation, "com.apple.FinderInfo", fi, 32, 0, 0); } else removexattr(f.fileSystemRepresentation, "com.apple.FinderInfo", 0);
            if (!same(NSHFSTypeOfFile(f), pear_NSHFSTypeOfFile(f))) bad(@"NSHFSTypeOfFile case %d: apple %@ ours %@", i, NSHFSTypeOfFile(f), pear_NSHFSTypeOfFile(f)); }
        NSArray *paths = @[dir, @"/nonexistent", @"", @"/etc/hosts", @"/bin/ls", @"/Applications", @"/"];
        for (NSString *p in paths) { T_case(); if (!same(NSHFSTypeOfFile(p), pear_NSHFSTypeOfFile(p))) bad(@"NSHFSTypeOfFile(%@)", p); }
        T_case(); if (!same(NSHFSTypeOfFile(nil), pear_NSHFSTypeOfFile(nil))) bad(@"NSHFSTypeOfFile(nil)");
        [[NSFileManager defaultManager] removeItemAtPath:dir error:nil]; }
#endif
    { T_case(); void *p = pear_NSZoneMalloc(NULL, 64); if (!p) bad(@"NSZoneMalloc"); else { memset(p, 1, 64); pear_NSZoneFree(NULL, p); }
      T_case(); extern const int64_t pear_NSURLSessionTransferSizeUnknown; if (pear_NSURLSessionTransferSizeUnknown != NSURLSessionTransferSizeUnknown) bad(@"NSURLSessionTransferSizeUnknown"); }
    T_end();

    T_begin("NSString constants (name and value)");
#define X(n) { T_case(); NSString * __unsafe_unretained *ap = (NSString * __unsafe_unretained *)dlsym(RTLD_DEFAULT, #n); extern NSString *const pear_##n; \
    if (!ap) bad(@"%s: missing in Apple's Foundation", #n); \
    else if (![*ap isEqualToString:pear_##n]) bad(@"%s apple [%@] ours [%@]", #n, *ap, pear_##n); }
#include "constants_list.inc"
#undef X
    T_end();

    T_begin("NSLog output (stderr text, time/pid/tid blanked)");
    for (unsigned i = 0; i < sizeof kMsgs / sizeof *kMsgs; i++) { T_case();
        NSString *a = normLog(run(@"", [NSString stringWithFormat:@"--child-log 0 %u", i])), *o = normLog(run(@"", [NSString stringWithFormat:@"--child-log 1 %u", i]));
        /* the program name is the same binary in both children */
        if (![a isEqualToString:o]) bad(@"msg %u [%s]:\n--- apple\n%@--- ours\n%@", i, kMsgs[i], a, o); }
    T_end();
}
