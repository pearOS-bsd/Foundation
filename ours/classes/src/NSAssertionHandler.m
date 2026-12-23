/* NSAssertionHandler.m -- see NSAssertionHandler.h.  Observed on macOS 26.7.2: one handler per
 * thread (kept in the thread dictionary under "NSAssertionHandler"); the exception is
 * NSInternalInconsistencyException whose reason is the formatted description (a single space
 * when there is none) and whose userInfo has NSAssertFile (the file name, when given) and
 * NSAssertLine (the line as a string, when not 0), or no userInfo at all.
 * Copyright (c) pearOS contributors. BSD-2-Clause. */
#import "NSAssertionHandler.h"
#include <stdarg.h>

static NSString *const kKey = @"NSAssertionHandler";

static void pfRaise(NSString *file, NSInteger line, NSString *format, va_list ap) {
    NSString *reason = format ? [[NSString alloc] initWithFormat:format arguments:ap] : @" ";
    NSMutableDictionary *ui = [NSMutableDictionary dictionary];
    if (file) ui[@"NSAssertFile"] = file;
    if (line != 0) ui[@"NSAssertLine"] = [NSString stringWithFormat:@"%ld", (long)line];
    @throw [NSException exceptionWithName:NSInternalInconsistencyException reason:reason userInfo:ui.count ? ui : nil];
}

@implementation NSAssertionHandler
+ (NSAssertionHandler *)currentHandler {
    NSMutableDictionary *d = [[NSThread currentThread] threadDictionary];
    NSAssertionHandler *h = d[kKey];
    if (!h) { h = [[self alloc] init]; d[kKey] = h; }   /* self: also right when these methods are installed on Apple's class */
    return h;
}
- (void)handleFailureInMethod:(SEL)selector object:(id)object file:(NSString *)fileName lineNumber:(NSInteger)line description:(NSString *)format, ... {
    va_list ap; va_start(ap, format);
    pfRaise(fileName, line, format, ap);
    va_end(ap);
}
- (void)handleFailureInFunction:(NSString *)functionName file:(NSString *)fileName lineNumber:(NSInteger)line description:(NSString *)format, ... {
    va_list ap; va_start(ap, format);
    pfRaise(fileName, line, format, ap);
    va_end(ap);
}
@end
