/* NSSearchPaths.m -- NSSearchPathForDirectoriesInDomains over the table measured on
 * macOS 26.7.2 (tools/gen-searchpaths.py).  Also built into Foundation.framework
 * (tools/build.py).  Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <pwd.h>
#include <unistd.h>
#include <string.h>
#include "pear_rename.h"
#include "NSSearchPathTable.inc"

NSString *NSHomeDirectory(void); /* in NSPaths.m; the prefixed name in the differential build */

static NSString *pfStr(const char *s) { return s ? [NSString stringWithUTF8String:s] : nil; }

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
    const PFSearchRow *row = NULL;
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
        row = r;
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
    /* bit 16: the user's paths under the account's home, whatever home is in use; compared after "~" is expanded */
    if (row && (mask & 0x10000)) {
        struct passwd *pw = getpwuid(getuid());
        NSString *home = pw ? pfStr(pw->pw_dir) : nil;
        NSUInteger at = (mask & 1) && out.count ? 1 : 0;
        for (size_t k = 0; row->user[k]; k++) {
            NSString *p = pfStr(row->user[k]);
            if (expandTilde && home && [p hasPrefix:@"~"]) p = [home stringByAppendingString:[p substringFromIndex:1]];
            if (![out containsObject:p]) [out insertObject:p atIndex:at];
        }
    }
    return out;
}
