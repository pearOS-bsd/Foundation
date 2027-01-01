//
//  NSGrammarCheckingResult.m
//  Foundation
//
//  Copyright (c) 2014 Apportable. All rights reserved.
//

#import "NSGrammarCheckingResult.h"
#import <Foundation/NSArray.h>
#import <Foundation/NSString.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSValue.h>
#import <Foundation/NSSet.h>
#import <Foundation/NSCoder.h>
#import "NSTextCheckingResultCoding.h"

// A detail's NSGrammarRange is archived as a location and a length, in NSModifiedGrammarDetails, as on macOS
@implementation NSGrammarCheckingResult

+ (BOOL)supportsSecureCoding
{
    return YES;
}

- (void)encodeWithCoder:(NSCoder *)coder
{
    NSTextCheckingResultEncodeRange(coder, _range);
    NSMutableArray *details = [NSMutableArray array];
    for (NSDictionary *detail in _details)
    {
        NSMutableDictionary *one = [NSMutableDictionary dictionaryWithDictionary:detail];
        NSValue *value = [one objectForKey:@"NSGrammarRange"];
        if (value)
        {
            NSRange range = [value rangeValue];
            [one removeObjectForKey:@"NSGrammarRange"];
            [one setObject:[NSNumber numberWithUnsignedInteger:range.location] forKey:@"NSGrammarRangeLocation"];
            [one setObject:[NSNumber numberWithUnsignedInteger:range.length] forKey:@"NSGrammarRangeLength"];
        }
        [details addObject:one];
    }
    [coder encodeObject:details forKey:@"NSModifiedGrammarDetails"];
}

- (id)initWithCoder:(NSCoder *)coder
{
    NSRange range;
    NSSet *classes = [NSSet setWithObjects:[NSArray class], [NSDictionary class], [NSString class], [NSNumber class], nil];
    NSArray *stored = [coder decodeObjectOfClasses:classes forKey:@"NSModifiedGrammarDetails"];
    if (!NSTextCheckingResultDecodeRange(coder, &range))
    {
        [self release];
        return nil;
    }
    NSMutableArray *details = [NSMutableArray array];
    for (NSDictionary *detail in stored)
    {
        NSMutableDictionary *one = [NSMutableDictionary dictionaryWithDictionary:detail];
        NSNumber *location = [one objectForKey:@"NSGrammarRangeLocation"], *length = [one objectForKey:@"NSGrammarRangeLength"];
        if (location && length)
        {
            [one setObject:[NSValue valueWithRange:NSMakeRange([location unsignedIntegerValue], [length unsignedIntegerValue])] forKey:@"NSGrammarRange"];
            [one removeObjectForKey:@"NSGrammarRangeLocation"];
            [one removeObjectForKey:@"NSGrammarRangeLength"];
        }
        [details addObject:one];
    }
    return [self initWithRange:range details:details];
}

- (id)initWithRange:(NSRange)range details:(NSArray *)details
{
    self = [super init];
    if (self)
    {
        _range = range;
        _details = [details copy];
    }
    return self;
}

- (void)dealloc
{
    [_details release];
    [super dealloc];
}

- (NSArray *)grammarDetails
{
    return _details;
}

- (NSRange)range
{
    return _range;
}

- (id)resultByAdjustingRangesWithOffset:(NSInteger)offset
{
    return [[[[self class] alloc] initWithRange:NSTextCheckingResultAdjustRange(self, _cmd, _range, offset) details:_details] autorelease];
}

- (NSTextCheckingType)resultType
{
    return NSTextCheckingTypeGrammar;
}


@end
