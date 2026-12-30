// SPDX-License-Identifier: BSD-2-Clause
// classdump: every method of the running system whose implementation is in
// Foundation: "class<tab>image of class<tab>superclass<tab>+|-<tab>selector".
// Classes of the Foundation image without any method print with "." as kind.
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <objc/runtime.h>

static const char *base(const char *p) {
    if (!p) return "?";
    const char *s = strrchr(p, '/');
    return s ? s + 1 : p;
}

int main(void) {
    unsigned n = 0;
    Class *all = objc_copyClassList(&n);
    for (unsigned i = 0; i < n; i++) {
        Class c = all[i];
        const char *img = base(class_getImageName(c));
        Class sup = class_getSuperclass(c);
        const char *supn = sup ? class_getName(sup) : "-";
        int printed = 0;
        for (int meta = 0; meta < 2; meta++) {
            unsigned m = 0;
            Method *ms = class_copyMethodList(meta ? object_getClass(c) : c, &m);
            for (unsigned k = 0; k < m; k++) {
                Dl_info di;
                if (!dladdr((void *)method_getImplementation(ms[k]), &di)) continue;
                if (strcmp(base(di.dli_fname), "Foundation")) continue;
                printf("%s\t%s\t%s\t%c\t%s\n", class_getName(c), img, supn, meta ? '+' : '-',
                       sel_getName(method_getName(ms[k])));
                printed = 1;
            }
            free(ms);
        }
        if (!printed && !strcmp(img, "Foundation"))
            printf("%s\t%s\t%s\t.\t.\n", class_getName(c), img, supn);
    }
    return 0;
}
