// SPDX-License-Identifier: BSD-2-Clause
// responds methods.tsv: which of the used methods (report.py) does this process's Foundation have?  Prints the
// missing ones, "programs<TAB>frameworks<TAB>class<TAB>kind<TAB>selector", and the totals on stderr.  Run it with
// DYLD_FRAMEWORK_PATH to measure ours; run with Apple's it shows which methods only exist at run time.
#import <Foundation/Foundation.h>
#include <objc/runtime.h>

int main(int argc, char **argv) {
    FILE *f = fopen(argv[1], "r");
    char line[2048];
    int total = 0, have = 0, noclass = 0;
    double weight = 0, haveWeight = 0;
    fgets(line, sizeof line, f);  // header
    while (fgets(line, sizeof line, f)) {
        char cls[256], kind[4], sel[512];
        int programs, frameworks;
        if (sscanf(line, "%d\t%d\t%255s\t%3s\t%511s", &programs, &frameworks, cls, kind, sel) != 5) continue;
        total++;
        weight += programs;
        Class c = objc_lookUpClass(cls);
        SEL s = sel_registerName(sel);
        Method m = c ? (kind[0] == '+' ? class_getClassMethod(c, s) : class_getInstanceMethod(c, s)) : NULL;
        if (m) {
            have++;
            haveWeight += programs;
        } else {
            if (!c) noclass++;
            printf("%d\t%d\t%s\t%s\t%s\n", programs, frameworks, cls, kind, sel);
        }
    }
    fprintf(stderr, "methods %d of %d (%.1f%% weighted by programs); %d of the missing are of absent classes\n",
            have, total, 100 * haveWeight / weight, noclass);
    return 0;
}
