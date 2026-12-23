/* NSPaths.m -- NSHomeDirectory, NSTemporaryDirectory, NSSearchPathForDirectoriesInDomains,
 * NSUserName and friends.  Behaviour measured on macOS 26.7.2 (see evidence/ and
 * test/fn_diff.m, test/fn_runtime.m).  Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <pwd.h>
#include <unistd.h>
#include <stdlib.h>
#include <string.h>
#include "pear_rename.h"
#include "NSSearchPathTable.inc"

static NSString *pfStr(const char *s) { return s ? [NSString stringWithUTF8String:s] : nil; }

/* Apple: the home of the current user comes from CFFIXED_USER_HOME when set
 * (not for setuid programs), else from the password database.  HOME is ignored. */
NSString *NSHomeDirectory(void) {
    const char *fixed = getenv("CFFIXED_USER_HOME");
    if (fixed && *fixed && !issetugid()) return pfStr(fixed);
    struct passwd *pw = getpwuid(getuid());
    if (pw && pw->pw_dir) return pfStr(pw->pw_dir);
    return @"/";
}

/* CFFIXED_USER_HOME set and not empty: it is the answer for every name.  Set but
 * empty: known users as usual, unknown ones and "" give /var/empty.  Not set: unknown
 * names and "" give nil, nil means the current user. */
NSString *NSHomeDirectoryForUser(NSString *user) {
    const char *fixed = getenv("CFFIXED_USER_HOME");
    BOOL fixedSet = fixed != NULL && !issetugid();
    if (fixedSet && *fixed) return pfStr(fixed);
    if (user == nil) return NSHomeDirectory();
    struct passwd *pw = [user length] ? getpwnam([user UTF8String]) : NULL;
    if (pw && pw->pw_dir) return pfStr(pw->pw_dir);
    return fixedSet ? @"/var/empty" : nil;
}

NSString *NSTemporaryDirectory(void) {
#ifdef __APPLE__
    char buf[1024];
    size_t n = confstr(_CS_DARWIN_USER_TEMP_DIR, buf, sizeof buf);   /* TMPDIR is ignored */
    if (n > 0 && n <= sizeof buf) return pfStr(buf);
    return @"/tmp/";
#else
    const char *t = getenv("TMPDIR");
    if (t && *t) {
        NSString *s = pfStr(t);
        return [s hasSuffix:@"/"] ? s : [s stringByAppendingString:@"/"];
    }
    return @"/tmp/";
#endif
}

NSString *NSOpenStepRootDirectory(void) { return @"/"; }

NSString *NSUserName(void) {
    struct passwd *pw = getpwuid(getuid());
    if (pw && pw->pw_name) return pfStr(pw->pw_name);
    const char *u = getenv("USER");
    return pfStr(u ? u : "");
}

NSString *NSFullUserName(void) {
    struct passwd *pw = getpwuid(getuid());
    if (pw && pw->pw_gecos && *pw->pw_gecos) {
        NSString *g = pfStr(pw->pw_gecos);
        NSRange c = [g rangeOfString:@","];
        return c.location == NSNotFound ? g : [g substringToIndex:c.location];
    }
    return NSUserName();
}

static void pfAdd(NSMutableArray *out, const char *const *list, const char *filter, BOOL expand, BOOL reversed, BOOL dedupe) {  /* reversed == the 0x10 user bit: also expanded early */
    NSString *home = nil;
    size_t cnt = 0; while (list && list[cnt]) cnt++;
    for (size_t k = 0; k < cnt; k++) {
        const char *item = list[reversed ? cnt - 1 - k : k];
        if (filter) {
            BOOL neg = filter[0] == '!';
            BOOL has = strstr(item, filter + neg) != NULL;
            if (has == neg) continue;
        }
        NSString *p = pfStr(item);
        if ([p containsString:@"%HOME%"]) {
            if (!home) home = NSHomeDirectory();
            p = [p stringByReplacingOccurrencesOfString:@"%HOME%" withString:home];
        }
        if (reversed && expand && [p hasPrefix:@"~"]) {
            if (!home) home = NSHomeDirectory();
            p = [home stringByAppendingString:[p substringFromIndex:1]];
        }
        /* duplicates are judged before "~" is expanded; the composite directories 100 and 101 keep them */
        if (dedupe && [out containsObject:p]) continue;
        [out addObject:p];
    }
}

/* Domain mask bits (observed): user 0x1 (also 0x10), local 0x2, network 0x4, system 0x8,
 * and two hidden ones: 0x400 = the app cryptex (/System/Cryptexes/App/System/...),
 * 0x800 = the OS cryptex.  Output order: user, local, network, [app cryptex if 0x400],
 * [OS cryptex if 0x800], then for 0x8 the system path followed by the app cryptex
 * unless 0x400 already put it first.  NSAllDomainsMask (0xffff) has all of them. */
NSArray<NSString *> *NSSearchPathForDirectoriesInDomains(NSSearchPathDirectory dir, NSSearchPathDomainMask mask, BOOL expandTilde) {
    NSMutableArray *out = [NSMutableArray array];
    BOOL expand = expandTilde; (void)expand;
    for (size_t i = 0; i < sizeof kSearchRows / sizeof *kSearchRows; i++) {
        const PFSearchRow *r = &kSearchRows[i];
        if (r->dir != (int)dir) continue;
        BOOL dd = !(dir == 100 || dir == 101);
        if (mask & 1) pfAdd(out, r->user, NULL, expandTilde, NO, dd);
        else if (mask & 0x10) pfAdd(out, r->user, NULL, expandTilde, YES, dd);   /* 0x10: the user list, reversed */
        if (mask & 2) pfAdd(out, r->local, NULL, expandTilde, NO, dd);
        if (mask & 4) pfAdd(out, r->network, NULL, expandTilde, NO, dd);
        if (mask & 0x400) pfAdd(out, r->system, "/System/Cryptexes/App/", expandTilde, NO, dd);
        if (mask & 0x800) pfAdd(out, r->all, "/System/Cryptexes/OS/", expandTilde, NO, dd);
        if (mask & 8) {
            pfAdd(out, r->system, "!/Cryptexes/", expandTilde, NO, dd);
            if (!(mask & 0x400)) pfAdd(out, r->system, "/System/Cryptexes/App/", expandTilde, NO, dd);
        }
        break;
    }
    if (expandTilde) {
        NSString *home = nil;
        for (NSUInteger i = 0; i < out.count; i++) {
            NSString *p = out[i];
            if ([p hasPrefix:@"~"]) {
                if (!home) home = NSHomeDirectory();
                out[i] = [home stringByAppendingString:[p substringFromIndex:1]];
            }
        }
    }
    return out;
}
