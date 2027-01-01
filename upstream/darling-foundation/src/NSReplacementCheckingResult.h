#import <Foundation/NSTextCheckingResult.h>

@class NSString;

// pearOS: the parent of the results that put one string in place of another, as on macOS
@interface NSSubstitutionCheckingResult : NSTextCheckingResult {
    NSRange _range;
    NSString *_replacementString;
}

- (id)initWithRange:(NSRange)range replacementString:(NSString *)replacementString;
- (id)initWithCoder:(NSCoder *)coder;
- (void)encodeWithCoder:(NSCoder *)coder;
- (void)dealloc;
- (NSString *)replacementString;
- (BOOL)_adjustRangesWithOffset:(NSInteger)offset;
- (id)resultByAdjustingRangesWithOffset:(NSInteger)offset;
- (NSRange)range;
- (NSString *)description;

@end


@interface NSCompletionCheckingResult : NSSubstitutionCheckingResult
@end

@interface NSReplacementCheckingResult : NSSubstitutionCheckingResult
@end

@interface NSCorrectionCheckingResult : NSSubstitutionCheckingResult {
    NSArray *_alternativeStrings;
}

- (id)initWithRange:(NSRange)range replacementString:(NSString *)replacementString alternativeStrings:(NSArray *)strings;
- (NSTextCheckingType)resultType;

@end

@interface NSDashCheckingResult : NSSubstitutionCheckingResult

- (NSTextCheckingType)resultType;

@end

@interface NSQuoteCheckingResult : NSSubstitutionCheckingResult

- (NSTextCheckingType)resultType;

@end
