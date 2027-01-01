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

#include <dlfcn.h>
#include <sys/mount.h>

// the BSD name of the whole disk at the root of the IOKit chain below a disk: the physical disk under an APFS volume
static NSString *PearPhysicalDisk(const char *device) {
    static void *iokit;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ iokit = dlopen("/System/Library/Frameworks/IOKit.framework/Versions/A/IOKit", RTLD_LAZY); });
    if (strncmp(device, "/dev/disk", 9) || !iokit) return nil;
    CFMutableDictionaryRef (*matching)(mach_port_t, uint32_t, const char *) = dlsym(iokit, "IOBSDNameMatching");
    unsigned (*service)(mach_port_t, CFDictionaryRef) = dlsym(iokit, "IOServiceGetMatchingService");
    int (*parent)(unsigned, const char *, unsigned *) = dlsym(iokit, "IORegistryEntryGetParentEntry");
    CFTypeRef (*property)(unsigned, CFStringRef, CFAllocatorRef, uint32_t) = dlsym(iokit, "IORegistryEntryCreateCFProperty");
    int (*done)(unsigned) = dlsym(iokit, "IOObjectRelease");
    if (!matching || !service || !parent || !property || !done) return nil;
    NSString *disk = nil;
    for (unsigned entry = service(0, matching(0, 0, device + 5)); entry; ) {
        NSNumber *whole = CFBridgingRelease(property(entry, CFSTR("Whole"), NULL, 0));
        NSString *name = CFBridgingRelease(property(entry, CFSTR("BSD Name"), NULL, 0));
        if (whole.boolValue && name) disk = name;
        unsigned above = 0;
        if (parent(entry, "IOService", &above)) above = 0;
        done(entry);
        entry = above;
    }
    return disk;
}

@implementation NSFileManager (PearPhysicalDisks)
// every mounted volume on the same physical disk as the volume of url (Finder asks for it)
- (NSArray *)_mountedVolumeURLsWithPhysicalDisksMatchingVolumeAtURL:(NSURL *)url error:(NSError **)error {
    NSURL *volume = nil;
    if (![url getResourceValue:&volume forKey:NSURLVolumeURLKey error:error] || !volume) return nil;
    struct statfs here, *mounts;
    NSString *disk = statfs(volume.fileSystemRepresentation, &here) ? nil : PearPhysicalDisk(here.f_mntfromname);
    NSMutableArray *found = [NSMutableArray array];
    for (int i = 0, n = disk ? getmntinfo(&mounts, MNT_NOWAIT) : 0; i < n; i++)
        if ([disk isEqualToString:PearPhysicalDisk(mounts[i].f_mntfromname)])
            [found addObject:[NSURL fileURLWithFileSystemRepresentation:mounts[i].f_mntonname isDirectory:YES relativeToURL:nil]];
    if (found.count) return found;
    if (error) *error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileReadUnknownError userInfo:nil];
    return nil;
}
@end
