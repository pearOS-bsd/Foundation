// SPDX-License-Identifier: BSD-2-Clause
// The methods Foundation adds to classes of CoreFoundation and libobjc (report.py counts only Foundation's own classes).
//   categories dump               on Apple's frameworks: class, +/-, selector of every such method
//   categories check < list       with the frameworks under test: the lines of the list that are not answered
//
//   clang -framework Foundation categories.m -o categories
#import <Foundation/Foundation.h>
#include <objc/runtime.h>
#include <dlfcn.h>
#include <string.h>

int main(int argc, char **argv) {
    @autoreleasepool {
        const char *names[] = {"NSObject", "NSArray", "NSMutableArray", "NSDictionary", "NSMutableDictionary", "NSSet",
            "NSMutableSet", "NSOrderedSet", "NSMutableOrderedSet", "NSString", "NSMutableString", "NSData",
            "NSMutableData", "NSNumber", "NSValue", "NSDate", "NSError", "NSURL", "NSTimer", "NSTimeZone", "NSLocale",
            "NSCalendar", "NSCharacterSet", "NSMutableCharacterSet", "NSAttributedString", "NSMutableAttributedString",
            "NSEnumerator", "NSNull", "NSException", "NSStream", "NSInputStream", "NSOutputStream", "NSRunLoop",
            "NSMessagePort", "NSMachPort", "NSPort"};
        if (argc > 1 && !strcmp(argv[1], "dump")) {
            for (size_t i = 0; i < sizeof names / sizeof *names; i++) {
                Class c = objc_getClass(names[i]);
                if (!c) continue;
                for (int meta = 0; meta < 2; meta++) {
                    unsigned n = 0;
                    Method *m = class_copyMethodList(meta ? object_getClass(c) : c, &n);
                    for (unsigned k = 0; k < n; k++) {
                        Dl_info info;
                        const char *sel = sel_getName(method_getName(m[k]));
                        if (sel[0] == '_' || sel[0] == '.') continue;
                        if (!dladdr((void *)method_getImplementation(m[k]), &info) || !info.dli_fname ||
                            !strstr(info.dli_fname, "/Foundation.framework/")) continue;
                        printf("%s\t%c\t%s\n", names[i], meta ? '+' : '-', sel);
                    }
                    free(m);
                }
            }
        } else {
            char cls[200], kind[4], sel[400];
            while (scanf("%199s %3s %399s", cls, kind, sel) == 3) {
                Class c = objc_getClass(cls);
                SEL s = sel_registerName(sel);
                if (!c || !(kind[0] == '+' ? class_getClassMethod(c, s) : class_getInstanceMethod(c, s)))
                    printf("%s\t%s\t%s\n", cls, kind, sel);
            }
        }
    }
    return 0;
}
