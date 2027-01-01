// SPDX-License-Identifier: BSD-2-Clause
// runs on the Mac: which slots of the shared cache that Swift metadata points at hold dyld's 0xbad4007 marker
// (a symbol the replaced Foundation/CoreFoundation does not export), and what Apple binds there.
//   DYLD_FRAMEWORK_PATH=ours slots find IMAGE... > slots    (slot address, image, section)
//   slots name < slots                                      (run without DYLD_FRAMEWORK_PATH)
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <mach-o/getsect.h>
#include <mach-o/loader.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern const void *_dyld_get_shared_cache_range(size_t *length);

int main(int argc, char **argv) {
    size_t len = 0;
    uintptr_t base = (uintptr_t)_dyld_get_shared_cache_range(&len);
    if (argc > 1 && !strcmp(argv[1], "name")) {
        for (int i = 2; i < argc; i++) dlopen(argv[i], RTLD_NOW);
        char line[1024];
        while (fgets(line, sizeof line, stdin)) {
            uintptr_t slot = strtoull(line, NULL, 16);
            Dl_info d = {0};
            void *v = *(void **)slot;
            if (dladdr(v, &d) && d.dli_sname && d.dli_saddr == v)
                printf("%s\t%s", d.dli_sname, strchr(line, ' ') + 1);
            else
                printf("?%p %s\t%s", v, d.dli_sname ? d.dli_sname : "", strchr(line, ' ') + 1);
        }
        return 0;
    }
    for (int i = 2; i < argc; i++)
        if (!dlopen(argv[i], RTLD_NOW)) fprintf(stderr, "%s\n", dlerror());
    const char *sections[] = {"__swift5_typeref", "__swift5_proto", "__swift5_types", "__swift5_fieldmd",
                              "__swift5_assocty", "__const", "__constg_swiftt"};
    for (uint32_t n = 0; n < _dyld_image_count(); n++) {
        const struct mach_header_64 *h = (const void *)_dyld_get_image_header(n);
        if ((uintptr_t)h < base || (uintptr_t)h >= base + len) continue;
        const char *name = _dyld_get_image_name(n);
        for (int s = 0; s < 7; s++) {
            unsigned long size = 0;
            uint8_t *p = getsectiondata(h, "__TEXT", sections[s], &size);
            for (unsigned long o = 0; p && o + 4 <= size; o++) {
                int32_t off;
                memcpy(&off, p + o, 4);
                uintptr_t t = (uintptr_t)(p + o) + off;
                t &= ~(uintptr_t)1;
                if (t & 7 || t < base || t + 8 > base + len) continue;
                // only addresses on mapped, writable-data pages hold the marker; vm_read avoids faults in the gaps
                uint64_t v = 0;
                extern int vm_read_overwrite(unsigned, uintptr_t, uintptr_t, uintptr_t, uintptr_t *);
                extern unsigned mach_task_self_;
                uintptr_t got = 0;
                if (vm_read_overwrite(mach_task_self_, t, 8, (uintptr_t)&v, &got) || v != 0xbad4007) continue;
                printf("%#lx %s %s\n", t, strrchr(name, '/') + 1, sections[s]);
            }
        }
    }
    return 0;
}
