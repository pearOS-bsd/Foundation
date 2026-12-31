// pearOS: the file system resource values of NSURL (CoreFoundation's CFURL resource calls ask these methods)
#import <Foundation/Foundation.h>
#include <sys/stat.h>
#include <sys/mount.h>
#include <sys/attr.h>
#include <unistd.h>
#include <dlfcn.h>

static NSError *missing(NSURL *url, NSInteger code) {
    NSMutableDictionary *info = [NSMutableDictionary dictionaryWithObject:url forKey:NSURLErrorKey];
    if (url.path) info[NSFilePathErrorKey] = url.path;
    return [NSError errorWithDomain:NSCocoaErrorDomain code:code userInfo:info];
}

static BOOL isPackage(NSString *path, BOOL directory) {
    static NSSet *extensions;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        extensions = [[NSSet alloc] initWithObjects:@"app", @"bundle", @"framework", @"plugin", @"kext", @"rtfd", @"appex", @"xpc", @"prefPane", nil];
    });
    return directory && [extensions containsObject:path.pathExtension];
}

// the mount point of the volume a path is on; macOS shows the data volume, which it joins to the system one, as "/"
static NSString *volumePath(NSString *path) {
    struct statfs fs;
    if (statfs(path.fileSystemRepresentation, &fs) != 0) return nil;
    if (!strcmp(fs.f_mntonname, "/System/Volumes/Data")) return @"/";
    return [[NSFileManager defaultManager] stringWithFileSystemRepresentation:fs.f_mntonname length:strlen(fs.f_mntonname)];
}

static NSString *volumeName(NSString *mount) {
    struct attrlist wanted = {.bitmapcount = ATTR_BIT_MAP_COUNT, .volattr = ATTR_VOL_INFO | ATTR_VOL_NAME};
    struct { uint32_t length; attrreference_t name; char text[1024]; } __attribute__((packed)) answer;
    if (getattrlist(mount.fileSystemRepresentation, &wanted, &answer, sizeof answer, 0) != 0) return nil;
    return [NSString stringWithUTF8String:(char *)&answer.name + answer.name.attr_dataoffset];
}

// the value of one key, or nil when the file has none
static id value(NSURL *url, NSString *key, const struct stat *s) {
    NSString *path = url.path;
    BOOL directory = S_ISDIR(s->st_mode), link = S_ISLNK(s->st_mode), package = isPackage(path, directory);
    if ([key isEqualToString:NSURLNameKey]) return path.lastPathComponent;
    if ([key isEqualToString:NSURLVolumeURLKey] || [key isEqualToString:NSURLVolumeNameKey]) {
        NSString *mount = volumePath(path);
        if (!mount) return nil;
        if ([key isEqualToString:NSURLVolumeNameKey]) return volumeName(mount);
        return [NSURL fileURLWithPath:mount isDirectory:YES];
    }
    if ([key isEqualToString:NSURLLocalizedNameKey]) return [[NSFileManager defaultManager] displayNameAtPath:path];
    if ([key isEqualToString:NSURLPathKey]) return path;
    if ([key isEqualToString:NSURLIsDirectoryKey]) return @(directory);
    if ([key isEqualToString:NSURLIsRegularFileKey]) return @((BOOL)S_ISREG(s->st_mode));
    if ([key isEqualToString:NSURLIsSymbolicLinkKey]) return @(link);
    if ([key isEqualToString:NSURLIsPackageKey]) return @(package);
    if ([key isEqualToString:NSURLIsHiddenKey]) return @((BOOL)([path.lastPathComponent hasPrefix:@"."] || (s->st_flags & UF_HIDDEN)));
    if ([key isEqualToString:NSURLIsReadableKey]) return @((BOOL)(access(path.fileSystemRepresentation, R_OK) == 0));
    if ([key isEqualToString:NSURLIsWritableKey]) return @((BOOL)(access(path.fileSystemRepresentation, W_OK) == 0));
    if ([key isEqualToString:NSURLIsExecutableKey]) return @((BOOL)(access(path.fileSystemRepresentation, X_OK) == 0));
    if ([key isEqualToString:NSURLIsUserImmutableKey]) return @((BOOL)((s->st_flags & UF_IMMUTABLE) != 0));
    if ([key isEqualToString:NSURLFileSizeKey]) return directory ? nil : @(s->st_size);
    if ([key isEqualToString:NSURLFileAllocatedSizeKey]) return directory ? nil : @(s->st_blocks * 512);
    if ([key isEqualToString:NSURLLinkCountKey]) return @(s->st_nlink);
    if ([key isEqualToString:NSURLCreationDateKey]) {
        return [NSDate dateWithTimeIntervalSince1970:s->st_birthtimespec.tv_sec + s->st_birthtimespec.tv_nsec * 1e-9];
    }
    if ([key isEqualToString:NSURLContentModificationDateKey]) {
        return [NSDate dateWithTimeIntervalSince1970:s->st_mtimespec.tv_sec + s->st_mtimespec.tv_nsec * 1e-9];
    }
    if ([key isEqualToString:NSURLContentAccessDateKey]) {
        return [NSDate dateWithTimeIntervalSince1970:s->st_atimespec.tv_sec + s->st_atimespec.tv_nsec * 1e-9];
    }
    if ([key isEqualToString:NSURLParentDirectoryURLKey]) return url.URLByDeletingLastPathComponent;
    if ([key isEqualToString:NSURLFileResourceTypeKey]) {
        if (directory) return NSURLFileResourceTypeDirectory;
        if (link) return NSURLFileResourceTypeSymbolicLink;
        return S_ISREG(s->st_mode) ? NSURLFileResourceTypeRegular : NSURLFileResourceTypeUnknown;
    }
    if ([key isEqualToString:NSURLTypeIdentifierKey]) {
        if (link) return @"public.symlink";
        if (directory && !package) return @"public.folder";
        // CoreServices is not linked here: ask it when the program has it
        CFStringRef (*preferred)(CFStringRef, CFStringRef, CFStringRef) = dlsym(RTLD_DEFAULT, "UTTypeCreatePreferredIdentifierForTag");
        if (!preferred) return nil;
        return [(NSString *)preferred(CFSTR("public.filename-extension"), (CFStringRef)path.pathExtension,
                                      directory ? CFSTR("public.directory") : CFSTR("public.data")) autorelease];
    }
    return nil;
}

@implementation NSURL (PearResourceValues)

- (BOOL)checkResourceIsReachableAndReturnError:(NSError **)error {
    struct stat s;
    NSInteger code = !self.isFileURL ? NSFileReadUnsupportedSchemeError
        : lstat(self.path.fileSystemRepresentation, &s) == 0 ? 0 : NSFileReadNoSuchFileError;
    if (code && error) *error = missing(self, code);
    return code == 0;
}

- (BOOL)getResourceValue:(out id *)result forKey:(NSURLResourceKey)key error:(out NSError **)error {
    if (result) *result = nil;
    if (!self.isFileURL) return YES;
    struct stat s;
    if (lstat(self.path.fileSystemRepresentation, &s) != 0) {
        if (error) *error = missing(self, NSFileReadNoSuchFileError);
        return NO;
    }
    if (result) *result = value(self, key, &s);
    return YES;
}

- (NSDictionary *)resourceValuesForKeys:(NSArray *)keys error:(NSError **)error {
    NSMutableDictionary *values = [NSMutableDictionary dictionary];
    for (NSString *key in keys) {
        id found = nil;
        if (![self getResourceValue:&found forKey:key error:error]) return nil;
        if (found) values[key] = found;
    }
    return values;
}

- (BOOL)setResourceValue:(id)newValue forKey:(NSURLResourceKey)key error:(NSError **)error {
    if (!self.isFileURL) return YES;
    NSString *attribute = [key isEqualToString:NSURLContentModificationDateKey] ? NSFileModificationDate
        : [key isEqualToString:NSURLCreationDateKey] ? NSFileCreationDate : nil;
    if (attribute) {
        return [[NSFileManager defaultManager] setAttributes:@{attribute: newValue} ofItemAtPath:self.path error:error];
    }
    struct stat s;
    if (lstat(self.path.fileSystemRepresentation, &s) != 0) {
        if (error) *error = missing(self, NSFileNoSuchFileError);
        return NO;
    }
    if ([key isEqualToString:NSURLIsHiddenKey]) {
        unsigned flags = [newValue boolValue] ? s.st_flags | UF_HIDDEN : s.st_flags & ~UF_HIDDEN;
        if (lchflags(self.path.fileSystemRepresentation, flags) == 0) return YES;
        if (error) *error = missing(self, NSFileWriteNoPermissionError);
        return NO;
    }
    return YES;
}

- (BOOL)setResourceValues:(NSDictionary *)keyedValues error:(NSError **)error {
    for (NSString *key in keyedValues) {
        if (![self setResourceValue:keyedValues[key] forKey:key error:error]) return NO;
    }
    return YES;
}

// nothing is cached: every question looks at the file
- (void)removeCachedResourceValueForKey:(NSURLResourceKey)key {}
- (void)removeAllCachedResourceValues {}
- (void)setTemporaryResourceValue:(id)value forKey:(NSURLResourceKey)key {}

@end

@implementation NSURL (PearBookmarks)

- (NSData *)bookmarkDataWithOptions:(NSURLBookmarkCreationOptions)options includingResourceValuesForKeys:(NSArray *)keys
                      relativeToURL:(NSURL *)base error:(NSError **)error {
    CFErrorRef failure = NULL;
    CFDataRef data = CFURLCreateBookmarkData(NULL, (CFURLRef)self, options, (CFArrayRef)keys, (CFURLRef)base, &failure);
    if (!data && error) *error = [(NSError *)failure autorelease];
    else if (failure) CFRelease(failure);
    return [(NSData *)data autorelease];
}

- (instancetype)initByResolvingBookmarkData:(NSData *)data options:(NSURLBookmarkResolutionOptions)options
                              relativeToURL:(NSURL *)base bookmarkDataIsStale:(BOOL *)stale error:(NSError **)error {
    CFErrorRef failure = NULL;
    Boolean isStale = false;
    CFURLRef url = CFURLCreateByResolvingBookmarkData(NULL, (CFDataRef)data, options, (CFURLRef)base, NULL, &isStale, &failure);
    if (stale) *stale = isStale;
    if (!url && error) *error = [(NSError *)failure autorelease];
    else if (failure) CFRelease(failure);
    [self release];
    return (NSURL *)url;
}

+ (instancetype)URLByResolvingBookmarkData:(NSData *)data options:(NSURLBookmarkResolutionOptions)options
                             relativeToURL:(NSURL *)base bookmarkDataIsStale:(BOOL *)stale error:(NSError **)error {
    return [[[self alloc] initByResolvingBookmarkData:data options:options relativeToURL:base bookmarkDataIsStale:stale
                                                error:error] autorelease];
}

@end
