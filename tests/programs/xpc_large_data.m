// SPDX-License-Identifier: BSD-2-Clause
// NSData over NSXPCConnection between two Foundations (larger than 65525 bytes goes out of line): run "serve" as the
// launchd service org.pear.fmtxd with one Foundation and the client with the other.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
@protocol P
- (void)get:(NSUInteger)n reply:(void (^)(NSData *, NSArray *))reply;
@end
@interface Box : NSObject <NSSecureCoding> @property (retain) NSData *d; @end
@implementation Box
+ (BOOL)supportsSecureCoding { return YES; }
- (void)encodeWithCoder:(NSCoder *)c { [c encodeObject:_d forKey:@"d"]; }
- (id)initWithCoder:(NSCoder *)c { self = [super init]; self.d = [c decodeObjectOfClass:[NSData class] forKey:@"d"]; return self; }
@end
@interface S : NSObject <P, NSXPCListenerDelegate> @end
@implementation S
- (void)get:(NSUInteger)n reply:(void (^)(NSData *, NSArray *))reply {
    NSMutableData *d = [NSMutableData dataWithLength:n]; memset(d.mutableBytes, 7, n);
    Box *b = [Box new]; b.d = d;
    reply(d, @[b]);
}
- (BOOL)listener:(NSXPCListener *)l shouldAcceptNewConnection:(NSXPCConnection *)c {
    c.exportedInterface = [NSXPCInterface interfaceWithProtocol:@protocol(P)];
    [c.exportedInterface setClasses:[NSSet setWithObjects:[NSArray class], [Box class], nil] forSelector:@selector(get:reply:) argumentIndex:1 ofReply:YES];
    c.exportedObject = self; [c resume]; return YES;
}
@end
int main(int argc, char **argv) {
    @autoreleasepool {
        S *s = [S new];
        NSXPCListener *l;
        if (argc > 1 && !strcmp(argv[1], "serve")) {
            l = [[NSXPCListener alloc] initWithMachServiceName:@"org.pear.fmtxd"]; l.delegate = s; [l resume];
            [[NSRunLoop currentRunLoop] run];
        }
        NSXPCConnection *c = [[NSXPCConnection alloc] initWithMachServiceName:@"org.pear.fmtxd" options:0];
        c.remoteObjectInterface = [NSXPCInterface interfaceWithProtocol:@protocol(P)];
        [c.remoteObjectInterface setClasses:[NSSet setWithObjects:[NSArray class], [Box class], nil] forSelector:@selector(get:reply:) argumentIndex:1 ofReply:YES];
        [c resume];
        NSUInteger sizes[] = {0, 10, 4096, 16383, 16384, 100000};
        for (int i = 0; i < 6; i++) {
            NSUInteger n = sizes[i];
            [[c synchronousRemoteObjectProxyWithErrorHandler:^(NSError *e) { printf("error %s\n", e.description.UTF8String); }]
             get:n reply:^(NSData *d, NSArray *a) {
                Box *b = a.firstObject;
                printf("%lu: arg %lu %s boxed %lu %s\n", n, d.length, object_getClassName(d), b.d.length, object_getClassName(b.d));
            }];
        }
    }
    return 0;
}
