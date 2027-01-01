// pearOS: the discovery of app extensions. macOS asks pkd (PlugInKit); pearOS has no such daemon yet, so no extension
// is ever found. The calls, their timing and their errors are those of macOS 26.7.2.
#import <Foundation/Foundation.h>
#include <dispatch/dispatch.h>

@interface NSExtension : NSObject
@end

@interface PKDiscoveryDriver : NSObject {
@public
    void (^completion)(NSArray *, NSError *);
    dispatch_queue_t queue;
}
@end

@implementation PKDiscoveryDriver
- (void)dealloc {
    [completion release];
    if (queue) dispatch_release(queue);
    [super dealloc];
}
@end

@implementation NSExtension (PearDiscovery)

+ (id)beginMatchingExtensionsWithAttributes:(NSDictionary *)attributes completion:(void (^)(NSArray *, NSError *))completion {
    PKDiscoveryDriver *driver = [[PKDiscoveryDriver new] autorelease];
    driver->queue = dispatch_queue_create("PKDiscoveryDriver", DISPATCH_QUEUE_SERIAL);
    driver->completion = [completion copy];
    void (^block)(NSArray *, NSError *) = driver->completion;
    if (block) dispatch_async(driver->queue, ^{ block(@[], nil); });
    return driver;
}

+ (void)endMatchingExtensions:(id)token {
    if (![token isKindOfClass:[PKDiscoveryDriver class]]) return;
    PKDiscoveryDriver *driver = token;
    dispatch_async(driver->queue, ^{
        if (!driver->completion) return;
        NSError *cancelled = [NSError errorWithDomain:@"PlugInKit" code:13
                                             userInfo:@{NSLocalizedDescriptionKey: @"query cancelled"}];
        driver->completion(@[], cancelled);
        [driver->completion release];
        driver->completion = nil;
    });
}

+ (id)extensionWithIdentifier:(NSString *)identifier error:(NSError **)error {
    return nil;
}

@end
