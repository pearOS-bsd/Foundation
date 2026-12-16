/* pear_class_rename.h -- build-mode switch for our Foundation classes.
 *
 * Normal build: classes carry Apple's names (NSIndexSet ...), so ours can take
 * the place of Apple's Foundation.  Differential-test build (-DPEAR_CLASS_PREFIX=PF):
 * the Objective-C class names get the prefix so Apple's class and ours live in one
 * process and the same operations can be applied to both.  Include AFTER the system
 * headers and BEFORE the @interface.
 * Copyright (c) pearOS contributors. BSD-2-Clause. */
#ifndef PEAR_CLASS_RENAME_H
#define PEAR_CLASS_RENAME_H
#ifdef PEAR_CLASS_PREFIX
#define PEAR_CCAT2(a, b) a##b
#define PEAR_CCAT(a, b) PEAR_CCAT2(a, b)
#define NSIndexSet PEAR_CCAT(PEAR_CLASS_PREFIX, IndexSet)
#define NSMutableIndexSet PEAR_CCAT(PEAR_CLASS_PREFIX, MutableIndexSet)
#define NSAffineTransform PEAR_CCAT(PEAR_CLASS_PREFIX, AffineTransform)
#define NSUUID PEAR_CCAT(PEAR_CLASS_PREFIX, UUID)
#ifdef PEAR_RENAME_DATE
#define NSDate PEAR_CCAT(PEAR_CLASS_PREFIX, Date)
#endif
#ifdef PEAR_RENAME_DATA   /* only code that includes NSData.h; others keep Apple's NSData */
#define NSData PEAR_CCAT(PEAR_CLASS_PREFIX, Data)
#define NSMutableData PEAR_CCAT(PEAR_CLASS_PREFIX, MutableData)
#endif
#ifdef PEAR_RENAME_NUMBER
#define NSNumber PEAR_CCAT(PEAR_CLASS_PREFIX, Number)
#endif
#define NSAssertionHandler PEAR_CCAT(PEAR_CLASS_PREFIX, AssertionHandler)
#define NSProcessInfo PEAR_CCAT(PEAR_CLASS_PREFIX, ProcessInfo)
#define NSPropertyListSerialization PEAR_CCAT(PEAR_CLASS_PREFIX, PropertyListSerialization)
#define NSNotification PEAR_CCAT(PEAR_CLASS_PREFIX, Notification)
#define NSNotificationCenter PEAR_CCAT(PEAR_CLASS_PREFIX, NotificationCenter)
#endif
#endif
