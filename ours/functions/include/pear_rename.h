/* pear_rename.h -- build-mode switch for the Foundation function layer.
 *
 * Normal build (PEAR_FN_PREFIX undefined): the functions and constants carry
 * Apple's real exported names (NSUnionRect, NSFileType, ...), because ours must
 * be able to take the place of Apple's Foundation.
 *
 * Differential-test build (-DPEAR_FN_PREFIX=pear_): every exported name gets
 * the prefix, so one process can hold Apple's Foundation and ours side by side
 * and call both with the same input.  Include this header AFTER the system
 * headers and BEFORE the definitions.
 *
 * Copyright (c) pearOS contributors. BSD-2-Clause.
 */
#ifndef PEAR_RENAME_H
#define PEAR_RENAME_H
#ifdef PEAR_FN_PREFIX
#define PEAR_CAT2(a, b) a##b
#define PEAR_CAT(a, b) PEAR_CAT2(a, b)
#define PEAR_NAME(n) PEAR_CAT(PEAR_FN_PREFIX, n)
#else
#define PEAR_NAME(n) n
#endif

#define NSZeroPoint PEAR_NAME(NSZeroPoint)
#define NSZeroSize PEAR_NAME(NSZeroSize)
#define NSZeroRect PEAR_NAME(NSZeroRect)
#define NSEdgeInsetsZero PEAR_NAME(NSEdgeInsetsZero)
#define NSEqualPoints PEAR_NAME(NSEqualPoints)
#define NSEqualSizes PEAR_NAME(NSEqualSizes)
#define NSEqualRects PEAR_NAME(NSEqualRects)
#define NSIsEmptyRect PEAR_NAME(NSIsEmptyRect)
#define NSInsetRect PEAR_NAME(NSInsetRect)
#define NSOffsetRect PEAR_NAME(NSOffsetRect)
#define NSIntegralRect PEAR_NAME(NSIntegralRect)
#define NSIntegralRectWithOptions PEAR_NAME(NSIntegralRectWithOptions)
#define NSUnionRect PEAR_NAME(NSUnionRect)
#define NSIntersectionRect PEAR_NAME(NSIntersectionRect)
#define NSDivideRect PEAR_NAME(NSDivideRect)
#define NSContainsRect PEAR_NAME(NSContainsRect)
#define NSIntersectsRect PEAR_NAME(NSIntersectsRect)
#define NSPointInRect PEAR_NAME(NSPointInRect)
#define NSMouseInRect PEAR_NAME(NSMouseInRect)
#define NSStringFromPoint PEAR_NAME(NSStringFromPoint)
#define NSStringFromSize PEAR_NAME(NSStringFromSize)
#define NSStringFromRect PEAR_NAME(NSStringFromRect)
#define NSPointFromString PEAR_NAME(NSPointFromString)
#define NSSizeFromString PEAR_NAME(NSSizeFromString)
#define NSRectFromString PEAR_NAME(NSRectFromString)
#define NSStringFromRange PEAR_NAME(NSStringFromRange)
#define NSRangeFromString PEAR_NAME(NSRangeFromString)
#define NSUnionRange PEAR_NAME(NSUnionRange)
#define NSIntersectionRange PEAR_NAME(NSIntersectionRange)
#define NSStringFromSelector PEAR_NAME(NSStringFromSelector)
#define NSSelectorFromString PEAR_NAME(NSSelectorFromString)
#define NSStringFromClass PEAR_NAME(NSStringFromClass)
#define NSClassFromString PEAR_NAME(NSClassFromString)
#define NSStringFromProtocol PEAR_NAME(NSStringFromProtocol)
#define NSProtocolFromString PEAR_NAME(NSProtocolFromString)
#define NSHomeDirectory PEAR_NAME(NSHomeDirectory)
#define NSHomeDirectoryForUser PEAR_NAME(NSHomeDirectoryForUser)
#define NSTemporaryDirectory PEAR_NAME(NSTemporaryDirectory)
#define NSOpenStepRootDirectory PEAR_NAME(NSOpenStepRootDirectory)
#define NSSearchPathForDirectoriesInDomains PEAR_NAME(NSSearchPathForDirectoriesInDomains)
#define NSUserName PEAR_NAME(NSUserName)
#define NSFullUserName PEAR_NAME(NSFullUserName)
#define NSFileTypeForHFSTypeCode PEAR_NAME(NSFileTypeForHFSTypeCode)
#define NSHFSTypeOfFile PEAR_NAME(NSHFSTypeOfFile)
#define NSZoneMalloc PEAR_NAME(NSZoneMalloc)
#define NSZoneFree PEAR_NAME(NSZoneFree)
#define NSURLSessionTransferSizeUnknown PEAR_NAME(NSURLSessionTransferSizeUnknown)
#define NSLog PEAR_NAME(NSLog)
#define NSLogv PEAR_NAME(NSLogv)
#endif
