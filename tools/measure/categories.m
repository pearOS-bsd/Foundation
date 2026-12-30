// SPDX-License-Identifier: BSD-2-Clause
// The methods Foundation adds to classes of CoreFoundation and libobjc (report.py counts only Foundation's own classes).
//   categories dump all           every class, private selectors too (what the system's frameworks send)
//   categories dump               on Apple's frameworks: class, +/-, selector of every such method
//   categories check < list       with the frameworks under test: the lines of the list that are not answered
//
//   clang -framework Foundation categories.m -o categories
#import <Foundation/Foundation.h>
#include <objc/runtime.h>
#include <dlfcn.h>
#include <string.h>

// the method lists only: no +initialize, no +resolveInstanceMethod:
static BOOL hasMethod(Class c, SEL s) {
    for (; c; c = class_getSuperclass(c)) {
        unsigned n = 0;
        Method *m = class_copyMethodList(c, &n);
        BOOL found = NO;
        for (unsigned k = 0; k < n && !found; k++) found = method_getName(m[k]) == s;
        free(m);
        if (found) return YES;
    }
    return NO;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        const char *names[] = {"NSObject", "NSArray", "NSMutableArray", "NSDictionary", "NSMutableDictionary", "NSSet",
            "NSMutableSet", "NSOrderedSet", "NSMutableOrderedSet", "NSString", "NSMutableString", "NSData",
            "NSMutableData", "NSNumber", "NSValue", "NSDate", "NSError", "NSURL", "NSTimer", "NSTimeZone", "NSLocale",
            "NSCalendar", "NSCharacterSet", "NSMutableCharacterSet", "NSAttributedString", "NSMutableAttributedString",
            "NSEnumerator", "NSNull", "NSException", "NSStream", "NSInputStream", "NSOutputStream", "NSRunLoop",
            "NSMessagePort", "NSMachPort", "NSPort"};
        if (argc > 1 && !strcmp(argv[1], "dump")) {
            BOOL all = argc > 2 && !strcmp(argv[2], "all");
            unsigned classCount = 0;
            Class *classes = objc_copyClassList(&classCount);
            size_t count = all ? classCount : sizeof names / sizeof *names;
            for (size_t i = 0; i < count; i++) {
                Class c = all ? classes[i] : objc_getClass(names[i]);
                if (!c) continue;
                for (int meta = 0; meta < 2; meta++) {
                    unsigned n = 0;
                    Method *m = class_copyMethodList(meta ? object_getClass(c) : c, &n);
                    for (unsigned k = 0; k < n; k++) {
                        Dl_info info;
                        const char *sel = sel_getName(method_getName(m[k]));
                        if (sel[0] == '.' || (!all && sel[0] == '_')) continue;
                        if (!dladdr((void *)method_getImplementation(m[k]), &info) || !info.dli_fname ||
                            !strstr(info.dli_fname, "/Foundation.framework/")) continue;
                        printf("%s\t%c\t%s\n", class_getName(c), meta ? '+' : '-', sel);
                    }
                    free(m);
                }
            }
        } else {
            setvbuf(stdout, NULL, _IOLBF, 0);
            char cls[200], kind[4], sel[400];
            while (scanf("%199s %3s %399s", cls, kind, sel) == 3) {
                Class c = objc_getClass(cls);
                SEL s = sel_registerName(sel);
                if (!c || !hasMethod(kind[0] == '+' ? object_getClass(c) : c, s))
                    printf("%s\t%s\t%s\n", cls, kind, sel);
            }
        }
    }
    return 0;
}
