// SPDX-License-Identifier: BSD-2-Clause
// NSAttributedString.m makes a mutable string with darling-corefoundation's private flag setter.  With public
// calls: replace the new immutable string by a mutable copy.
#import <Foundation/Foundation.h>
#import "NSAttributedStringInternal.h"
#define _CFAttributedStringSetMutable(string, mutable)                                                     \
    do {                                                                                                   \
        if (mutable) {                                                                                     \
            CFAttributedStringRef pear_copy = CFAttributedStringCreateMutableCopy(NULL, 0, string);        \
            CFRelease(string);                                                                             \
            string = pear_copy;                                                                            \
        }                                                                                                  \
    } while (0)
