/* NSDate.m -- see NSDate.h.  Copyright (c) pearOS contributors. BSD-2-Clause. */
#import "NSDate.h"
#include <math.h>
#include <stdio.h>
#include <sys/time.h>
#import <objc/runtime.h>

#define PF_REFERENCE_TO_1970 978307200.0   /* seconds from 1970-01-01 to 2001-01-01 */

static NSTimeInterval pfNow(void) {
    struct timeval tv; gettimeofday(&tv, NULL);
    return (NSTimeInterval)tv.tv_sec - PF_REFERENCE_TO_1970 + (NSTimeInterval)tv.tv_usec / 1000000.0;
}

#define PF_NEED(o, sel) if (!(o)) [NSException raise:NSInvalidArgumentException format:@"*** -[%s " sel "]: date cannot be nil", class_getName(object_getClass(self))]

@implementation NSDate
+ (instancetype)date { return [[self alloc] init]; }
+ (instancetype)now { return [[self alloc] init]; }
+ (instancetype)dateWithTimeIntervalSinceNow:(NSTimeInterval)s { return [[self alloc] initWithTimeIntervalSinceNow:s]; }
+ (instancetype)dateWithTimeIntervalSinceReferenceDate:(NSTimeInterval)t { return [[self alloc] initWithTimeIntervalSinceReferenceDate:t]; }
+ (instancetype)dateWithTimeIntervalSince1970:(NSTimeInterval)s { return [[self alloc] initWithTimeIntervalSince1970:s]; }
+ (instancetype)dateWithTimeInterval:(NSTimeInterval)s sinceDate:(NSDate *)d { return [[self alloc] initWithTimeInterval:s sinceDate:d]; }
+ (NSDate *)distantFuture { static NSDate *d; static dispatch_once_t once; dispatch_once(&once, ^{ d = [[self alloc] initWithTimeIntervalSinceReferenceDate:63113904000.0]; }); return d; }
+ (NSDate *)distantPast { static NSDate *d; static dispatch_once_t once; dispatch_once(&once, ^{ d = [[self alloc] initWithTimeIntervalSinceReferenceDate:-63114076800.0]; }); return d; }
- (instancetype)init { return [self initWithTimeIntervalSinceReferenceDate:pfNow()]; }
- (instancetype)initWithTimeIntervalSinceReferenceDate:(NSTimeInterval)t { self = [super init]; if (self) _time = t; return self; }
- (instancetype)initWithTimeIntervalSinceNow:(NSTimeInterval)s { return [self initWithTimeIntervalSinceReferenceDate:pfNow() + s]; }
- (instancetype)initWithTimeIntervalSince1970:(NSTimeInterval)s { return [self initWithTimeIntervalSinceReferenceDate:s - PF_REFERENCE_TO_1970]; }
- (instancetype)initWithTimeInterval:(NSTimeInterval)s sinceDate:(NSDate *)d { PF_NEED(d, "initWithTimeInterval:sinceDate:"); return [self initWithTimeIntervalSinceReferenceDate:d->_time + s]; }
- (NSTimeInterval)timeIntervalSinceReferenceDate { return _time; }
- (NSTimeInterval)timeIntervalSinceNow { return _time - pfNow(); }
- (NSTimeInterval)timeIntervalSince1970 { return _time + PF_REFERENCE_TO_1970; }
- (NSTimeInterval)timeIntervalSinceDate:(NSDate *)o { PF_NEED(o, "timeIntervalSinceDate:"); return _time - o->_time; }
- (instancetype)dateByAddingTimeInterval:(NSTimeInterval)t { return [[[self class] alloc] initWithTimeIntervalSinceReferenceDate:_time + t]; }
/* as compare: answers: equal (and not comparable) gives the receiver */
- (NSDate *)earlierDate:(NSDate *)o { return [self compare:o] == NSOrderedDescending ? o : self; }
- (NSDate *)laterDate:(NSDate *)o { return [self compare:o] == NSOrderedAscending ? o : self; }
- (NSComparisonResult)compare:(NSDate *)o { PF_NEED(o, "compare:"); return _time < o->_time ? NSOrderedAscending : _time > o->_time ? NSOrderedDescending : NSOrderedSame; }
- (BOOL)isEqualToDate:(NSDate *)o { return o && _time == o->_time; }
- (BOOL)isEqual:(id)o { return o == self || ([o isKindOfClass:[NSDate class]] && _time == ((NSDate *)o)->_time); }
/* the hash of a double as CoreFoundation makes it (CFNumber, CFDate): Knuth's factor on the rounded value plus the fraction scaled to the word */
/* double to word as the Mac's compilers do it for the CF formula (a negative fraction wraps round, as on x86; arm64's own conversion would give 0) */
static NSUInteger pfD2U(double x) {
    if (x >= 9223372036854775808.0) return (NSUInteger)x;
    if (x > -9223372036854775808.0) return (NSUInteger)(long long)x;
    return (NSUInteger)0x8000000000000000ULL;
}
- (NSUInteger)hash {
    double d = _time < 0 ? -_time : _time;
    double dInt = floor(d + 0.5);
    NSUInteger integral = 2654435761U * (NSUInteger)fmod(dInt, (double)ULONG_MAX);
    return (NSUInteger)(integral + pfD2U((d - dInt) * (double)ULONG_MAX));
}
- (id)copyWithZone:(NSZone *)z { return self; }
- (NSString *)description {
    /* "2001-01-01 00:00:00 +0000": UTC, whole seconds, the Gregorian calendar from 1582-10-15 and the Julian one before it (as ICU's calendar does);
     * outside what ICU's calendar can hold (about +-5.8 million years) Apple's text is empty */
    if (!(fabs(_time + PF_REFERENCE_TO_1970) <= 183882168921600.0)) return @"";
    double secs = floor(floor(_time * 1000.0 + 0.5) / 1000.0);   /* the formatter works in milliseconds, rounded */
    double days = floor(secs / 86400.0);
    long long rem = (long long)(secs - days * 86400.0);
    long long ud = (long long)days + 11323;        /* days since 1970-01-01 */
    long long y, m, d;
    if (ud >= -141427) {    /* Gregorian (civil_from_days) */
        long long z = ud + 719468;
        long long era = (z >= 0 ? z : z - 146096) / 146097;
        long long doe = z - era * 146097;
        long long yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
        y = yoe + era * 400;
        long long doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
        long long mp = (5 * doy + 2) / 153;
        d = doy - (153 * mp + 2) / 5 + 1;
        m = mp < 10 ? mp + 3 : mp - 9;
        if (m <= 2) y++;
    } else {                /* Julian */
        long long z = ud + 719470;                  /* days since 0000-03-01 of the Julian calendar */
        long long c = (z >= 0 ? z : z - 1460) / 1461;   /* four year cycles */
        long long doc = z - c * 1461;
        long long yoc = (doc - (doc >= 1460 ? 1 : 0) - 0) / 365; if (yoc > 3) yoc = 3;
        long long doy = doc - 365 * yoc;
        y = c * 4 + yoc;
        long long mp = (5 * doy + 2) / 153;
        d = doy - (153 * mp + 2) / 5 + 1;
        m = mp < 10 ? mp + 3 : mp - 9;
        if (m <= 2) y++;
    }
    return [NSString stringWithFormat:@"%s%04lld-%02lld-%02lld %02lld:%02lld:%02lld +0000", y < 0 ? "-" : "", y < 0 ? -y : y, m, d, rem / 3600, rem / 60 % 60, rem % 60];
}
+ (BOOL)supportsSecureCoding { return YES; }
- (void)encodeWithCoder:(NSCoder *)c { if ([c allowsKeyedCoding]) [c encodeDouble:_time forKey:@"NS.time"]; else [c encodeValueOfObjCType:@encode(double) at:&_time]; }
- (instancetype)initWithCoder:(NSCoder *)c {
    double t = 0;
    if ([c allowsKeyedCoding]) t = [c decodeDoubleForKey:@"NS.time"]; else [c decodeValueOfObjCType:@encode(double) at:&t size:sizeof t];
    return [self initWithTimeIntervalSinceReferenceDate:t];
}
@end
