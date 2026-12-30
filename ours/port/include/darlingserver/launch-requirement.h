// SPDX-License-Identifier: BSD-2-Clause
// NSTask.m of darling-foundation includes this darlingserver header for launch requirements, which pearOS
// does not have: the data is always nil and no policy is set on the spawn attributes.
#pragma once
#define DSERVER_LAUNCH_REQUIREMENT_POLICY "AMFI"
#ifdef __OBJC__
@class NSData;
@interface NSObject (PearLaunchRequirement)
@property (readonly) NSData *darlingLaunchRequirementData;
@end
#endif
