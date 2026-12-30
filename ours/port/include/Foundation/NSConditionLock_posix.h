// SPDX-License-Identifier: BSD-2-Clause
// NSPlatform_posix.m asks for a subclass that upstream does not ship: the plain class does.
#import <Foundation/NSLock.h>
#define NSConditionLock_posix NSConditionLock
