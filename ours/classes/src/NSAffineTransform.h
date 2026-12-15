/* NSAffineTransform.h -- Foundation's NSAffineTransform.  Behaviour measured against
 * Apple's Foundation (macOS 26.7.2) by test/affine_diff.m.
 * Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include "pear_class_rename.h"

NS_ASSUME_NONNULL_BEGIN

@interface NSAffineTransform : NSObject <NSCopying, NSSecureCoding> {
@package
    NSAffineTransformStruct _s;
}
+ (NSAffineTransform *)transform;
- (instancetype)initWithTransform:(NSAffineTransform *)transform;
- (instancetype)init;
- (void)translateXBy:(CGFloat)deltaX yBy:(CGFloat)deltaY;
- (void)rotateByDegrees:(CGFloat)angle;
- (void)rotateByRadians:(CGFloat)angle;
- (void)scaleBy:(CGFloat)scale;
- (void)scaleXBy:(CGFloat)scaleX yBy:(CGFloat)scaleY;
- (void)invert;
- (void)appendTransform:(NSAffineTransform *)transform;
- (void)prependTransform:(NSAffineTransform *)transform;
- (NSPoint)transformPoint:(NSPoint)aPoint;
- (NSSize)transformSize:(NSSize)aSize;
@property NSAffineTransformStruct transformStruct;
@end

NS_ASSUME_NONNULL_END
