#import <Foundation/Foundation.h>
#include <sys/xattr.h>
extern NSString *NSFileTypeForHFSTypeCode(OSType); extern NSString *NSHFSTypeOfFile(NSString *);
int main(){ @autoreleasepool{
 for(int b=1;b<256;b++){ NSString*s=NSFileTypeForHFSTypeCode(((OSType)b<<24)|0x00202020); printf("T %02x %lu %04x\n",b,(unsigned long)s.length,[s characterAtIndex:1]); }
 NSString*p=@"/tmp/pear-hfs-test"; [@"x" writeToFile:p atomically:YES encoding:NSUTF8StringEncoding error:nil];
 unsigned char fi[32]={0}; memcpy(fi,"TEXT",4); memcpy(fi+4,"ttxt",4);
 setxattr(p.UTF8String,"com.apple.FinderInfo",fi,32,0,0); printf("typeofFile TEXT: %s\n",[NSHFSTypeOfFile(p) UTF8String]?:"nil");
 memcpy(fi,"\0\0\0\0",4); setxattr(p.UTF8String,"com.apple.FinderInfo",fi,32,0,0); printf("zero type: %s\n",[NSHFSTypeOfFile(p) UTF8String]?:"nil");
 memcpy(fi,"\xff\xfe\x80\x01",4); setxattr(p.UTF8String,"com.apple.FinderInfo",fi,32,0,0); printf("odd type: %s\n",[NSHFSTypeOfFile(p) UTF8String]?:"nil");
 removexattr(p.UTF8String,"com.apple.FinderInfo",0); printf("no xattr: %s\n",[NSHFSTypeOfFile(p) UTF8String]?:"nil");
 NSString*d=@"/tmp/pear-hfs-dir"; [[NSFileManager defaultManager] createDirectoryAtPath:d withIntermediateDirectories:YES attributes:nil error:nil]; memcpy(fi,"fold",4); setxattr(d.UTF8String,"com.apple.FinderInfo",fi,32,0,0); printf("dir with type: %s\n",[NSHFSTypeOfFile(d) UTF8String]?:"nil");
 symlink("/etc/hosts","/tmp/pear-hfs-link"); printf("symlink: %s\n",[NSHFSTypeOfFile(@"/tmp/pear-hfs-link") UTF8String]?:"nil");
 unlink("/tmp/pear-hfs-link"); unlink(p.UTF8String); rmdir(d.UTF8String);
 printf("empty path: %s  nil: %s\n",[NSHFSTypeOfFile(@"") UTF8String]?:"nil",[NSHFSTypeOfFile(nil) UTF8String]?:"nil");
}return 0;}
