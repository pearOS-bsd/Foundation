/* NSRuntimeStrings.m -- NSStringFromSelector / NSSelectorFromString / NSStringFromClass /
 * NSClassFromString / NSStringFromProtocol / NSProtocolFromString.
 * Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <objc/runtime.h>
#include "pear_rename.h"

NSString *NSStringFromSelector(SEL sel) {
    if (sel == NULL) return nil;
    return [NSString stringWithUTF8String:sel_getName(sel)];
}

SEL NSSelectorFromString(NSString *name) {
    if (name == nil) return NULL;
    const char *c = [name UTF8String];
    return c ? sel_registerName(c) : NULL;
}

NSString *NSStringFromClass(Class cls) {
    if (cls == Nil) return nil;
    return [NSString stringWithUTF8String:class_getName(cls)];
}

Class NSClassFromString(NSString *name) {
    if (name == nil) return Nil;
    const char *c = [name UTF8String];
    return c ? objc_lookUpClass(c) : Nil;
}

NSString *NSStringFromProtocol(Protocol *proto) {
    if (proto == nil) return @"nil";   /* Apple returns the text "nil", not nil */
    return [NSString stringWithUTF8String:protocol_getName(proto)];
}

Protocol *NSProtocolFromString(NSString *name) {
    if (name == nil) return nil;
    const char *c = [name UTF8String];
    return c ? objc_getProtocol(c) : nil;
}
