// SPDX-License-Identifier: BSD-2-Clause
// UTI-EQUALS (1100) and UTI-CONFORMS-TO (1101) of NSPredicate, as macOS 26.7.2 names and prints them.
#import <Foundation/Foundation.h>
#import "NSPredicateOperator.h"
#include <dlfcn.h>

@interface NSUTIPredicateOperator : NSPredicateOperator
@end

@implementation NSUTIPredicateOperator

- (NSString *)symbol
{
    return (NSUInteger)[self operatorType] == 1100 ? @"UTI-EQUALS" : @"UTI-CONFORMS-TO";
}

- (NSString *)predicateFormat
{
    return [self symbol];
}

- (SEL)selector
{
    return @selector(isEqual:);
}

- (BOOL)performPrimitiveOperationUsingObject:(id)lhs andObject:(id)rhs
{
    if (![lhs isKindOfClass:[NSString class]] || ![rhs isKindOfClass:[NSString class]])
        return NO;
    // LaunchServices is above Foundation: looked up when a predicate is evaluated
    Boolean (*test)(CFStringRef, CFStringRef) =
        dlsym(RTLD_DEFAULT, (NSUInteger)[self operatorType] == 1100 ? "UTTypeEqual" : "UTTypeConformsTo");
    return test ? test((CFStringRef)lhs, (CFStringRef)rhs) : [lhs isEqual:rhs];
}

- (id)copyWithZone:(NSZone *)zone
{
    return [[[self class] alloc] initWithOperatorType:[self operatorType] modifier:[self modifier]];
}

@end
