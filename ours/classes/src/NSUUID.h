/* NSUUID.h -- Foundation's NSUUID.  Behaviour measured against Apple's Foundation
 * (macOS 26.7.2) by test/uuid_diff.m.  Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include "pear_class_rename.h"

NS_ASSUME_NONNULL_BEGIN

@interface NSUUID : NSObject <NSCopying, NSSecureCoding> {
@package
    uuid_t _b;
}
+ (instancetype)UUID;
- (instancetype)init;
- (nullable instancetype)initWithUUIDString:(NSString *)string;
- (instancetype)initWithUUIDBytes:(const uuid_t _Nullable)bytes;
- (void)getUUIDBytes:(uuid_t _Nonnull)uuid;
- (NSComparisonResult)compare:(NSUUID *)otherUUID;
@property (readonly, copy) NSString *UUIDString;
@end

NS_ASSUME_NONNULL_END
