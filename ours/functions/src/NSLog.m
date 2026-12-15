/* NSLog.m -- NSLog / NSLogv.  Apple writes to stderr:
 *   "YYYY-MM-DD HH:MM:SS.mmm progname[pid:tid] message\n"
 * (local time, tid in decimal, a newline appended unless the message ends in one,
 * an empty message prints nothing).  Observed on macOS 26.7.2.
 * Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <stdarg.h>
#include <stdio.h>
#include <string.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>
#include <pthread.h>
#include "pear_rename.h"

static unsigned long long pfTid(void) {
#ifdef __APPLE__
    uint64_t t = 0; pthread_threadid_np(NULL, &t); return t;
#elif defined(__FreeBSD__)
    return (unsigned long long)pthread_getthreadid_np();
#else
    return (unsigned long long)(uintptr_t)pthread_self();
#endif
}

void NSLogv(NSString *format, va_list args) {
    NSString *msg = [[NSString alloc] initWithFormat:format arguments:args];
    if (msg == nil || [msg length] == 0) return;
    struct timeval tv; gettimeofday(&tv, NULL);
    struct tm tmv; time_t sec = tv.tv_sec; localtime_r(&sec, &tmv);
    char head[160];
    const char *prog = getprogname();
    int n = snprintf(head, sizeof head, "%04d-%02d-%02d %02d:%02d:%02d.%03d %s[%d:%llu] ",
                     tmv.tm_year + 1900, tmv.tm_mon + 1, tmv.tm_mday, tmv.tm_hour, tmv.tm_min,
                     tmv.tm_sec, (int)(tv.tv_usec / 1000), prog ? prog : "?", (int)getpid(), pfTid());
    const char *body = [msg UTF8String];
    size_t bl = body ? strlen(body) : 0;
    BOOL nl = bl && body[bl - 1] == '\n';
    size_t total = (size_t)n + bl + (nl ? 0 : 1);
    char *buf = malloc(total + 1);
    memcpy(buf, head, (size_t)n);
    if (bl) memcpy(buf + n, body, bl);
    if (!nl) buf[n + bl] = '\n';
    ssize_t w = write(STDERR_FILENO, buf, total);   /* one write: lines of threads do not mix */
    (void)w;
    free(buf);
}

void NSLog(NSString *format, ...) {
    va_list ap;
    va_start(ap, format);
    NSLogv(format, ap);
    va_end(ap);
}
