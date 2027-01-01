// SPDX-License-Identifier: BSD-2-Clause
// Private methods of attributed strings that AppKit and UIFoundation call, answering as on macOS 26.7.2
// (tests/parity, "attributedPrivate").
#import <Foundation/Foundation.h>

@implementation NSAttributedString (PearPrivate)

// only the presentation intents need a pass over the string before it is shown
- (BOOL)_willRequireIntentResolutionWhenContainingAttribute:(NSString *)key value:(id)value {
    return [key isEqualToString:@"NSInlinePresentationIntent"] || [key isEqualToString:@"NSPresentationIntent"];
}

- (BOOL)_willRequireIntentResolutionWhenContainingAttributes:(NSDictionary *)attributes {
    for (NSString *key in attributes)
        if ([self _willRequireIntentResolutionWhenContainingAttribute:key value:[attributes objectForKey:key]])
            return YES;
    return NO;
}

// the attributes that the whole range has
- (NSDictionary *)_identicalAttributesInRange:(NSRange)range {
    NSMutableDictionary *same = nil;
    for (NSUInteger at = range.location; at < NSMaxRange(range);) {
        NSRange run;
        NSDictionary *attributes = [self attributesAtIndex:at effectiveRange:&run];
        if (!same)
            same = [NSMutableDictionary dictionaryWithDictionary:attributes];
        else
            for (NSString *key in [same allKeys])
                if (![[same objectForKey:key] isEqual:[attributes objectForKey:key]])
                    [same removeObjectForKey:key];
        at = NSMaxRange(run);
    }
    return same ?: [NSDictionary dictionary];
}

- (NSAttributedString *)_createAttributedSubstringWithRange:(NSRange)range {
    return [[self attributedSubstringFromRange:range] retain];
}

- (id)_firstValueOfAttributeWithKey:(NSString *)key inRange:(NSRange)range {
    for (NSUInteger at = range.location; at < NSMaxRange(range);) {
        NSRange run;
        id value = [self attribute:key atIndex:at effectiveRange:&run];
        if (value)
            return value;
        at = NSMaxRange(run);
    }
    return nil;
}

// the same attributes on the same characters, whatever the characters are
- (BOOL)_attributesAreEqualToAttributesInAttributedString:(NSAttributedString *)other {
    NSUInteger length = self.length;
    if (other.length != length)
        return NO;
    for (NSUInteger at = 0; at < length;) {
        NSRange mine, theirs;
        NSDictionary *a = [self attributesAtIndex:at effectiveRange:&mine];
        NSDictionary *b = [other attributesAtIndex:at effectiveRange:&theirs];
        if (![a isEqual:b])
            return NO;
        at = MIN(NSMaxRange(mine), NSMaxRange(theirs));
    }
    return YES;
}

- (NSAttributedString *)attributedStringByWeaklyAddingAttributes:(NSDictionary *)attributes {
    NSMutableAttributedString *copy = [[self mutableCopy] autorelease];
    [copy addAttributesWeakly:attributes range:NSMakeRange(0, copy.length)];
    return copy;
}

@end

@implementation NSMutableAttributedString (PearPrivate)

// nil for a string with nothing to resolve; intents are not resolved here
- (id)_intentResolver { return nil; }

// adds only the attributes that a character does not have yet
- (void)addAttributesWeakly:(NSDictionary *)attributes range:(NSRange)range {
    for (NSUInteger at = range.location; at < NSMaxRange(range);) {
        NSRange run;
        NSDictionary *present = [self attributesAtIndex:at effectiveRange:&run];
        NSUInteger end = MIN(NSMaxRange(run), NSMaxRange(range));
        NSMutableDictionary *missing = [NSMutableDictionary dictionaryWithDictionary:attributes];
        [missing removeObjectsForKeys:[present allKeys]];
        if (missing.count)
            [self addAttributes:missing range:NSMakeRange(at, end - at)];
        at = end;
    }
}

@end
