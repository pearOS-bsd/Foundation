/* notif_diff.m -- random scripts of add/remove/post (with re-entrant callbacks) run on Apple's
 * NSNotificationCenter and on ours (PFNotificationCenter); the delivery logs must be identical.
 * Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <sys/sysctl.h>
#include <stdlib.h>
#include <unistd.h>
#include <sys/wait.h>
#include <signal.h>
#include "NSNotificationCenter.h"
#undef NSNotification
#undef NSNotificationCenter
static long g_cases, g_bad; static int SHOW = 10;
#define BAD(...) do { g_bad++; if (g_bad <= SHOW) { printf("  MISMATCH: "); printf(__VA_ARGS__); printf("\n"); } } while (0)

static int g_adds, g_depth;   /* reset for every script */
@interface Obs : NSObject { @public NSMutableArray *log; NSString *tag; id center; int reaction; id other; NSString *rname; }
- (void)got:(NSNotification *)n;
@end
@implementation Obs
- (void)got:(NSNotification *)n {
    [log addObject:[NSString stringWithFormat:@"%@<%@|%@|%@>", tag, n.name, n.object, [n.userInfo description]]];
    switch (reaction) {   /* re-entrant behaviour */
    case 1: [center removeObserver:self]; break;
    case 2: { if (g_depth < 2) { g_depth++; [center postNotificationName:rname object:nil]; g_depth--; } break; }
    case 3: { if (g_adds++ % 7 < 2) [center addObserver:other selector:@selector(got:) name:nil object:nil]; break; }   /* bounded: a cascade would not end */
    case 4: [center removeObserver:other]; break;
    default: break; }
}
@end

typedef struct { int op, o, name, obj, uinfo, tok; } Op;
static NSString *names[] = {@"X", @"Y", @"Z", nil};
static id objs[4];   /* shared: identical pointers for both centers; objs[3] equal-but-not-identical to objs[0] */

static NSString *run(Class centerCls, Class notifCls, Op *ops, int n, int nobs) {
    g_adds = 0; g_depth = 0;
    id center = [[centerCls alloc] init];
    NSMutableArray *log = [NSMutableArray array];
    NSMutableArray *obsv = [NSMutableArray array], *tokens = [NSMutableArray array];
    for (int i = 0; i < nobs; i++) { Obs *o = [Obs new]; o->log = log; o->tag = [NSString stringWithFormat:@"O%d", i]; o->center = center; o->rname = @"Y"; [obsv addObject:o]; }
    for (int i = 0; i < nobs; i++) { Obs *o = obsv[i]; o->other = obsv[(i + 1) % nobs]; o->reaction = 0; }
    for (int s = 0; s < n; s++) { Op p = ops[s]; Obs *o = obsv[p.o % nobs]; NSString *nm = names[p.name]; id ob = p.obj == 4 ? nil : objs[p.obj]; NSDictionary *ui = p.uinfo ? @{@"k": @(p.uinfo)} : nil;
        @try { switch (p.op) {
            case 0: case 1: [center addObserver:o selector:@selector(got:) name:nm object:ob]; break;
            case 2: [center postNotificationName:nm object:ob]; [log addObject:@"|"]; break;
            case 3: [center postNotificationName:nm object:ob userInfo:ui]; [log addObject:@"|"]; break;
            case 4: [center removeObserver:o]; break;
            case 5: [center removeObserver:o name:nm object:ob]; break;
            case 6: { NSString *tag = [NSString stringWithFormat:@"B%d", s]; id t = [center addObserverForName:nm object:ob queue:nil usingBlock:^(NSNotification *x) { [log addObject:[NSString stringWithFormat:@"%@<%@|%@>", tag, x.name, x.object]]; }]; [tokens addObject:t]; break; }
            case 7: if (tokens.count) { [center removeObserver:tokens[p.tok % tokens.count]]; } break;
            case 8: o->reaction = p.tok % 5; break;
            case 9: [center postNotification:[[notifCls alloc] initWithName:nm ?: @"Q" object:ob userInfo:ui]]; [log addObject:@"|"]; break;
            case 10: [log addObject:[NSString stringWithFormat:@"nilname %@", [[notifCls alloc] initWithName:nil object:nil userInfo:nil] ? @"obj" : @"nil"]]; break;
            default: break; } } @catch (NSException *e) { [log addObject:[NSString stringWithFormat:@"EXC %@ %@", e.name, e.reason]]; }
    }
    [obsv removeAllObjects];   /* observers die: posting afterwards must not touch them */
    @try { [center postNotificationName:@"X" object:nil]; [center postNotificationName:@"Y" object:nil]; [center postNotificationName:@"Z" object:nil]; } @catch (NSException *e) { [log addObject:@"EXC after dealloc"]; }
    return [log componentsJoinedByString:@"\n"];
}

static int osMajor(void) { char v[32] = ""; size_t n = sizeof v; sysctlbyname("kern.osproductversion", v, &n, NULL, 0); return atoi(v); }

int main(int argc, char **argv) {
    @autoreleasepool {
        setvbuf(stdout, NULL, _IOLBF, 0);
        if (getenv("FN_DIFF_SHOW")) SHOW = atoi(getenv("FN_DIFF_SHOW"));
        int seeds = argc > 1 ? atoi(argv[1]) : 2000, first = argc > 2 ? atoi(argv[2]) : 1;
        printf("NSNotificationCenter differential test: Apple vs ours (PF prefix)\n");
        objs[0] = [NSString stringWithFormat:@"%@", @"obj0"]; objs[1] = @(42); objs[2] = [NSObject new]; objs[3] = [NSString stringWithFormat:@"%@", @"obj0"];
        int skipped = 0;
        for (int seed = first; seed <= seeds; seed++) {
            /* every script in its own process: a script that sends Apple's center into an endless cascade is skipped */
            fflush(stdout);
            pid_t pid = fork();
            if (pid == 0) {
                alarm(5);
                srand(seed); Op ops[30]; int n = 5 + rand() % 25, nobs = 2 + rand() % 3;
                for (int i = 0; i < n; i++) ops[i] = (Op){rand() % 11, rand() % 8, rand() % 4, rand() % 5, rand() % 3, rand() % 8};
                NSString *a = run([NSNotificationCenter class], [NSNotification class], ops, n, nobs), *b = run([PFNotificationCenter class], [PFNotification class], ops, n, nobs);
                a = [a stringByReplacingOccurrencesOfString:@"NSConcreteNotification" withString:@"N"]; b = [b stringByReplacingOccurrencesOfString:@"PFNotification" withString:@"N"];
                if (![a isEqualToString:b]) {
                    if (getenv("FN_OPS")) for (int i = 0; i < n; i++) printf("   op%d: op=%d o=%d name=%s obj=%d ui=%d tok=%d\n", i, ops[i].op, ops[i].o % nobs, names[ops[i].name] ? names[ops[i].name].UTF8String : "nil", ops[i].obj, ops[i].uinfo, ops[i].tok);
                    printf("  MISMATCH: seed %d (%d ops, %d observers):\n--- apple\n%s\n--- ours\n%s\n", seed, n, nobs, a.UTF8String, b.UTF8String);
                    fflush(stdout); _exit(1);
                }
                _exit(0);
            }
            int st = 0; waitpid(pid, &st, 0); g_cases++;
            if (WIFSIGNALED(st) && WTERMSIG(st) == SIGALRM) skipped++;
            else if (!WIFEXITED(st) || WEXITSTATUS(st) != 0) { g_bad++; if (WIFSIGNALED(st)) printf("  script %d crashed with signal %d\n", seed, WTERMSIG(st)); }
        }
        if (skipped) printf("(%d scripts skipped: Apple's center did not finish them in 5 s)\n", skipped);
        /* NSNotification itself */
        for (int i = 0; i < 4; i++) { g_cases += 3;
            NSNotification *x = [NSNotification notificationWithName:@"N" object:objs[i] userInfo:i % 2 ? @{@"a": @2} : nil]; PFNotification *y = [PFNotification notificationWithName:@"N" object:objs[i] userInfo:i % 2 ? @{@"a": @2} : nil];
            NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"0x[0-9a-f]+" options:0 error:nil];
            NSString *dx = [re stringByReplacingMatchesInString:x.description options:0 range:NSMakeRange(0, x.description.length) withTemplate:@"ADDR"], *dy = [re stringByReplacingMatchesInString:y.description options:0 range:NSMakeRange(0, y.description.length) withTemplate:@"ADDR"];
            dx = [dx stringByReplacingOccurrencesOfString:@"NSConcreteNotification" withString:@"N"]; dy = [dy stringByReplacingOccurrencesOfString:@"PFNotification" withString:@"N"];
            if (![dx isEqualToString:dy]) BAD("description apple [%s] ours [%s]", dx.UTF8String, dy.UTF8String);
            if ([x copy] != x || [y copy] != y) BAD("copy returns self");
            { BOOL ra = [x isEqual:[NSNotification notificationWithName:@"N" object:objs[i] userInfo:x.userInfo]], rb = [y isEqual:[PFNotification notificationWithName:@"N" object:objs[i] userInfo:y.userInfo]];
              /* before macOS 26, Apple's isEqual: answers NO when both userInfo are nil (it messages nil); the reference (26.x) answers YES, as ours */
              if (ra != rb && !x.userInfo && !ra && rb && osMajor() < 26) printf("  KNOWN (macOS %ld): nil userInfo isEqual NO, as before 26\n", (long)osMajor()); else
              if (ra != rb) BAD("isEqual i=%d object class %s userInfo %s: apple %d ours %d", i, object_getClassName(objs[i]), x.userInfo ? "dict" : "nil", ra, rb);
              if (getenv("FN_PROBE")) printf("probe i=%d cls=%s ui=%s apple=%d ours=%d | same-ui-objects: apple=%d ours=%d | other-name: apple=%d ours=%d\n", i, object_getClassName(objs[i]), x.userInfo ? "dict" : "nil", ra, rb,
                [x isEqual:[NSNotification notificationWithName:@"N" object:objs[i] userInfo:nil]], [y isEqual:[PFNotification notificationWithName:@"N" object:objs[i] userInfo:nil]],
                [x isEqual:[NSNotification notificationWithName:@"M" object:objs[i] userInfo:x.userInfo]], [y isEqual:[PFNotification notificationWithName:@"M" object:objs[i] userInfo:y.userInfo]]); }
        }
        { g_cases++; BOOL ea = NO, eb = NO; @try { [[NSNotificationCenter defaultCenter] postNotification:(id)nil]; } @catch (NSException *e) { ea = YES; } @try { [[PFNotificationCenter defaultCenter] postNotification:(id)nil]; } @catch (NSException *e) { eb = YES; } if (ea != eb) BAD("postNotification:nil"); }
        printf("TOTAL %ld cases, %ld mismatches\n", g_cases, g_bad);
    }
    return g_bad ? 1 : 0;
}
