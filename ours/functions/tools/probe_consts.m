#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <objc/runtime.h>
#include <mach/mach.h>
#include <sys/wait.h>
#include <unistd.h>
static int rd(const void *a, void *o, size_t n){ vm_size_t got=0; return vm_read_overwrite(mach_task_self(),(vm_address_t)a,n,(vm_address_t)o,&got)==KERN_SUCCESS && got==n; }
static void one(const char*line){ @autoreleasepool{
  void *s=dlsym(RTLD_DEFAULT,line); if(!s){printf("MISSING\t%s\n",line);return;}
  void *p; if(!rd(s,&p,8)){printf("UNREADABLE\t%s\n",line);return;}
  void *isa; if(!p||!rd(p,&isa,8)){ printf("DATA\t%s\t%p\n",line,p); return;}
  id o=(__bridge id)p; Class c=object_getClass(o);
  const char*cn=class_getName(c);
  if([o isKindOfClass:[NSString class]]) printf("STR\t%s\t%s\t%s\n",line,cn,[(NSString*)o UTF8String]);
  else printf("OBJ\t%s\t%s\n",line,cn);
}}
int main(){ char line[512];
 while(fgets(line,sizeof line,stdin)){ line[strcspn(line,"\n")]=0; if(!*line) continue; fflush(stdout);
  pid_t pid=fork(); if(pid==0){ one(line); fflush(stdout); _exit(0);} int st; waitpid(pid,&st,0); if(st) printf("CRASH\t%s\n",line); }
 return 0;}
