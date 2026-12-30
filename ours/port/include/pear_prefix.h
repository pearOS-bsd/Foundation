// SPDX-License-Identifier: BSD-2-Clause
// Force included in every source file of the port.
#include <AvailabilityMacros.h>
#include <mach/mach_error.h>
#ifdef __OBJC__
@class NSString;
extern id NSThreadSharedInstance(NSString *className);
extern id NSThreadSharedInstanceDoNotCreate(NSString *className);
#endif
// an availability macro of Apple's internal SDK that objc-internal.h uses
#ifndef __BRIDGEOS_UNAVAILABLE
#define __BRIDGEOS_UNAVAILABLE
#endif
// the variadic argument block of the old invocation interface (NSInvocationInternal.h)
typedef void *marg_list;
#ifdef __OBJC__
#include <CoreFoundation/CoreFoundation.h>
extern CFDataRef _CFPropertyListCreateXMLDataWithExtras(CFAllocatorRef allocator, CFPropertyListRef propertyList);
#endif
