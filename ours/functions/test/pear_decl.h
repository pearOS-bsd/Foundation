/* pear_decl.h -- prototypes of our prefixed functions for the differential test. */
#import <Foundation/Foundation.h>
#define PF(name) pear_##name
extern const NSPoint pear_NSZeroPoint; extern const NSSize pear_NSZeroSize;
extern const NSRect pear_NSZeroRect; extern const NSEdgeInsets pear_NSEdgeInsetsZero;
BOOL pear_NSEqualPoints(NSPoint, NSPoint); BOOL pear_NSEqualSizes(NSSize, NSSize); BOOL pear_NSEqualRects(NSRect, NSRect);
BOOL pear_NSIsEmptyRect(NSRect);
NSRect pear_NSInsetRect(NSRect, CGFloat, CGFloat); NSRect pear_NSOffsetRect(NSRect, CGFloat, CGFloat);
NSRect pear_NSIntegralRect(NSRect); NSRect pear_NSIntegralRectWithOptions(NSRect, NSAlignmentOptions);
NSRect pear_NSUnionRect(NSRect, NSRect); NSRect pear_NSIntersectionRect(NSRect, NSRect);
void pear_NSDivideRect(NSRect, NSRect *, NSRect *, CGFloat, NSRectEdge);
BOOL pear_NSContainsRect(NSRect, NSRect); BOOL pear_NSIntersectsRect(NSRect, NSRect);
BOOL pear_NSPointInRect(NSPoint, NSRect); BOOL pear_NSMouseInRect(NSPoint, NSRect, BOOL);
NSString *pear_NSStringFromPoint(NSPoint); NSString *pear_NSStringFromSize(NSSize); NSString *pear_NSStringFromRect(NSRect);
NSPoint pear_NSPointFromString(NSString *); NSSize pear_NSSizeFromString(NSString *); NSRect pear_NSRectFromString(NSString *);
NSString *pear_NSStringFromRange(NSRange); NSRange pear_NSRangeFromString(NSString *);
NSRange pear_NSUnionRange(NSRange, NSRange); NSRange pear_NSIntersectionRange(NSRange, NSRange);
NSString *pear_NSStringFromSelector(SEL); SEL pear_NSSelectorFromString(NSString *);
NSString *pear_NSStringFromClass(Class); Class pear_NSClassFromString(NSString *);
NSString *pear_NSStringFromProtocol(Protocol *); Protocol *pear_NSProtocolFromString(NSString *);
NSString *pear_NSHomeDirectory(void); NSString *pear_NSHomeDirectoryForUser(NSString *);
NSString *pear_NSTemporaryDirectory(void); NSString *pear_NSOpenStepRootDirectory(void);
NSArray<NSString *> *pear_NSSearchPathForDirectoriesInDomains(NSSearchPathDirectory, NSSearchPathDomainMask, BOOL);
NSString *pear_NSUserName(void); NSString *pear_NSFullUserName(void);
void pear_NSLog(NSString *, ...); void pear_NSLogv(NSString *, va_list);
NSString *pear_NSFileTypeForHFSTypeCode(unsigned int); NSString *pear_NSHFSTypeOfFile(NSString *);
void *pear_NSZoneMalloc(NSZone *, NSUInteger); void pear_NSZoneFree(NSZone *, void *); extern const int64_t pear_NSURLSessionTransferSizeUnknown;
