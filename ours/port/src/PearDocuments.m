// SPDX-License-Identifier: BSD-2-Clause
// Private methods AppKit sends while a document is edited, saved and opened (seen with TextEdit; behaviour from the
// decompiled Foundation of macOS 26.7.2).
#import <Foundation/Foundation.h>

@implementation NSUndoManager (PearEndOfEvent)
// AppKit calls this at the end of an event: the group opened by the event itself is closed
- (void)_processEndOfEventNotification:(NSNotification *)notification {
    if (self.groupsByEvent && self.groupingLevel == 1)
        [self endUndoGrouping];
}
@end

@implementation NSNotificationCenter (PearRemoveObserver)
- (void)_removeObserver:(id)observer { [self removeObserver:observer]; }
@end

@implementation NSProcessInfo (PearSuddenTermination)
// macOS exits here only while sudden termination is enabled; it is not enabled by us, so the program quits as usual
- (void)_exitIfSuddenTerminationEnabledWithStatus:(int)status {}

// the same while sudden termination is disabled, which is how a process starts: AppKit goes on to exit itself
- (void)_exitWhenSuddenTerminationEnabledWithStatus:(int)status {}
@end

@implementation NSBundle (PearLibraryName)
// the main bundle when it has the identifier, else the bundle with it; libraryName names the image that makes one
+ (NSBundle *)_bundleWithIdentifier:(NSString *)identifier andLibraryName:(NSString *)libraryName {
    if (!identifier) return nil;
    if ([NSBundle.mainBundle.bundleIdentifier isEqualToString:identifier]) return NSBundle.mainBundle;
    return [NSBundle bundleWithIdentifier:identifier];
}
@end
