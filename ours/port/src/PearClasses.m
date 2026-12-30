// SPDX-License-Identifier: BSD-2-Clause
// Classes of Apple's Foundation that frameworks of the system subclass: an image with such a subclass does not load
// without its superclass (tests/programs found them).  The classes are there with their place in the hierarchy; what
// is particular to them on macOS is not done.
#import <Foundation/Foundation.h>
#include <objc/runtime.h>

@interface NSObservationSource : NSObject {
    void *_pearReserved[4];
}
@end
@implementation NSObservationSource
@end

@interface NSCompletionCheckingResult : NSTextCheckingResult
@end
@implementation NSCompletionCheckingResult
@end

@interface NSConcreteMutableAttributedString : NSMutableAttributedString
@end
@implementation NSConcreteMutableAttributedString
@end

@interface NSPinyinString : NSString {
    NSString *_string;
}
@end
@implementation NSPinyinString
- (instancetype)initWithCharacters:(const unichar *)characters length:(NSUInteger)length {
    _string = [[NSString alloc] initWithCharacters:characters length:length];
    return self;
}
- (NSUInteger)length { return _string.length; }
- (unichar)characterAtIndex:(NSUInteger)index { return [_string characterAtIndex:index]; }
- (void)dealloc {
    [_string release];
    [super dealloc];
}
@end

@interface _NSDispatchData : NSData
@end
@implementation _NSDispatchData
@end

// LaunchServices sets a delegate on its connections (a private property of macOS); it is kept, nothing calls it
@interface NSXPCConnection (PearDelegate)
@end
@implementation NSXPCConnection (PearDelegate)
- (id)delegate { return objc_getAssociatedObject(self, @selector(delegate)); }
- (void)setDelegate:(id)delegate {
    objc_setAssociatedObject(self, @selector(delegate), delegate, OBJC_ASSOCIATION_ASSIGN);
}
@end
