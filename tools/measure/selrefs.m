// SPDX-License-Identifier: BSD-2-Clause
// selrefs PATH...: load each image (shared cache dylibs included) and print
// "PATH<tab>selector" for every entry of its __objc_selrefs.
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <mach-o/getsect.h>
#include <objc/runtime.h>

int main(int argc, char **argv) {
    for (int i = 1; i < argc; i++) {
        void *h = dlopen(argv[i], RTLD_LAZY | RTLD_LOCAL | RTLD_FIRST);
        if (!h) { fprintf(stderr, "skip %s\n", argv[i]); continue; }
        const struct mach_header_64 *mh = NULL;
        for (uint32_t n = 0; n < _dyld_image_count(); n++) {
            void *o = dlopen(_dyld_get_image_name(n), RTLD_NOLOAD | RTLD_LAZY | RTLD_FIRST);
            if (o) dlclose(o);
            if (o == h) { mh = (const void *)_dyld_get_image_header(n); break; }
        }
        if (!mh) { fprintf(stderr, "noimage %s\n", argv[i]); continue; }
        const char *segs[] = {"__DATA", "__DATA_CONST", "__AUTH_CONST", "__DATA_DIRTY"};
        for (int s = 0; s < 4; s++) {
            unsigned long size = 0;
            SEL *refs = (SEL *)getsectiondata(mh, segs[s], "__objc_selrefs", &size);
            for (unsigned long k = 0; refs && k < size / sizeof(SEL); k++)
                printf("%s\t%s\n", argv[i], sel_getName(refs[k]));
        }
    }
    return 0;
}
