/* NSPaths.m -- NSHomeDirectory, NSTemporaryDirectory,
 * NSUserName and friends (the search paths are in NSSearchPaths.m).  Behaviour measured on macOS 26.7.2 (see evidence/ and
 * test/fn_diff.m, test/fn_runtime.m).  Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <pwd.h>
#include <unistd.h>
#include <stdlib.h>
#include <string.h>
#include "pear_rename.h"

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
