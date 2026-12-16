/* number_diff.m -- Apple's NSNumber against ours (PFNumber).  Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <stdlib.h>
#include <math.h>
#include <limits.h>
#include <string.h>
#include "NSNumber.h"
#undef NSNumber

static long g_cases, g_bad; static int SHOW = 400;
#define BAD(...) do { g_bad++; if (g_bad <= SHOW) { printf("  MISMATCH: "); printf(__VA_ARGS__); printf("\n"); } } while (0)
static BOOL same(double a, double b) { return (isnan(a) && isnan(b)) || (a == b && signbit(a) == signbit(b)); }
static const double dsp[] = { 0, -0.0, 0.1, 0.5, -0.5, 1, -1, 1.5, 100, 127, 128, 255, 256, 32767, 32768, 65536, 2147483647.0, 2147483648.0, 4294967295.0, 4294967296.0, 9.2e18, 9223372036854775807.0, 1.8446744073709552e19, 1e19, 1e20, -1e20, 1e30, 1e-5, 1.0/3, 123456789.123456789, 1e15, 1e16, 1e17, 3.4e38, 1e308, 5e-324, INFINITY, -INFINITY, NAN, 0.30000000000000004, 100.0/3 };
static const long long lsp[] = { 0, 1, -1, 2, 12, 13, -2, 127, 128, 255, 256, -128, -129, 32767, 32768, 65535, 65536, 2147483647LL, 2147483648LL, -2147483648LL, 4294967295LL, 4294967296LL, 1LL << 53, (1LL << 53) + 1, 9223372036854775807LL, -9223372036854775807LL - 1 };
static const unsigned long long usp[] = { 0, 1, 255, 65535, 4294967295ULL, 9223372036854775807ULL, 9223372036854775808ULL, 18446744073709551615ULL, 12345678901234567890ULL };
/* make the same number with both classes: kind selects the factory */
static void make(int kind, long long l, unsigned long long u, double d, id *a, id *b) {
    switch (kind) {
    case 0: *a = [NSNumber numberWithChar:(char)l]; *b = [PFNumber numberWithChar:(char)l]; break;
    case 1: *a = [NSNumber numberWithUnsignedChar:(unsigned char)l]; *b = [PFNumber numberWithUnsignedChar:(unsigned char)l]; break;
    case 2: *a = [NSNumber numberWithShort:(short)l]; *b = [PFNumber numberWithShort:(short)l]; break;
    case 3: *a = [NSNumber numberWithUnsignedShort:(unsigned short)l]; *b = [PFNumber numberWithUnsignedShort:(unsigned short)l]; break;
    case 4: *a = [NSNumber numberWithInt:(int)l]; *b = [PFNumber numberWithInt:(int)l]; break;
    case 5: *a = [NSNumber numberWithUnsignedInt:(unsigned)l]; *b = [PFNumber numberWithUnsignedInt:(unsigned)l]; break;
    case 6: *a = [NSNumber numberWithLong:(long)l]; *b = [PFNumber numberWithLong:(long)l]; break;
    case 7: *a = [NSNumber numberWithUnsignedLong:(unsigned long)u]; *b = [PFNumber numberWithUnsignedLong:(unsigned long)u]; break;
    case 8: *a = [NSNumber numberWithLongLong:l]; *b = [PFNumber numberWithLongLong:l]; break;
    case 9: *a = [NSNumber numberWithUnsignedLongLong:u]; *b = [PFNumber numberWithUnsignedLongLong:u]; break;
    case 10: *a = [NSNumber numberWithFloat:(float)d]; *b = [PFNumber numberWithFloat:(float)d]; break;
    case 11: *a = [NSNumber numberWithDouble:d]; *b = [PFNumber numberWithDouble:d]; break;
    case 12: *a = [NSNumber numberWithBool:l & 1]; *b = [PFNumber numberWithBool:l & 1]; break;
    case 13: *a = [NSNumber numberWithInteger:(NSInteger)l]; *b = [PFNumber numberWithInteger:(NSInteger)l]; break;
    default: *a = [NSNumber numberWithUnsignedInteger:(NSUInteger)u]; *b = [PFNumber numberWithUnsignedInteger:(NSUInteger)u]; break;
    }
}
#define NK 15
static const char *kn[NK] = { "char", "uchar", "short", "ushort", "int", "uint", "long", "ulong", "longlong", "ulonglong", "float", "double", "bool", "integer", "uinteger" };
static void pick(int *kind, long long *l, unsigned long long *u, double *d) {
    *kind = rand() % NK;
    int k = rand() % 3;
    *l = k == 0 ? lsp[rand() % (sizeof lsp / sizeof *lsp)] : k == 1 ? (long long)(((unsigned long long)rand() << 33) ^ ((unsigned long long)rand() << 11) ^ rand()) >> (rand() % 60) : (long long)(rand() % 300) - 150;
    *u = (rand() % 3 == 0) ? usp[rand() % (sizeof usp / sizeof *usp)] : (unsigned long long)*l;
    *d = (rand() % 3 == 0) ? dsp[rand() % (sizeof dsp / sizeof *dsp)] : (rand() % 2) ? (rand() / (double)RAND_MAX - 0.5) * pow(10, rand() % 40 - 10) : (double)*l / (rand() % 7 + 1);
}
int main(int argc, char **argv) {
    @autoreleasepool {
        setvbuf(stdout, NULL, _IOLBF, 0); srand(5);
        printf("NSNumber differential test: Apple vs ours (PF prefix)\n");
        for (int i = 0; i < 60000; i++) {
            int kind, kind2; long long l, l2; unsigned long long u, u2; double d, d2; id a, b, a2, b2;
            pick(&kind, &l, &u, &d); pick(&kind2, &l2, &u2, &d2);
            make(kind, l, u, d, &a, &b); make(kind2, l2, u2, d2, &a2, &b2); g_cases += 24;
            NSNumber *na = a, *na2 = a2; PFNumber *nb = b, *nb2 = b2;
            char w[160]; snprintf(w, sizeof w, "%s l=%lld u=%llu d=%.17g", kn[kind], l, u, d);
            if (strcmp(na.objCType, nb.objCType)) BAD("objCType %s apple %s ours %s", w, na.objCType, nb.objCType);
            if (na.charValue != nb.charValue) BAD("charValue %s apple %d ours %d", w, na.charValue, nb.charValue);
            if (na.unsignedCharValue != nb.unsignedCharValue) BAD("unsignedCharValue %s apple %d ours %d", w, na.unsignedCharValue, nb.unsignedCharValue);
            if (na.shortValue != nb.shortValue) BAD("shortValue %s apple %d ours %d", w, na.shortValue, nb.shortValue);
            if (na.unsignedShortValue != nb.unsignedShortValue) BAD("unsignedShortValue %s apple %d ours %d", w, na.unsignedShortValue, nb.unsignedShortValue);
            if (na.intValue != nb.intValue) BAD("intValue %s apple %d ours %d", w, na.intValue, nb.intValue);
            if (na.unsignedIntValue != nb.unsignedIntValue) BAD("unsignedIntValue %s apple %u ours %u", w, na.unsignedIntValue, nb.unsignedIntValue);
            if (na.longLongValue != nb.longLongValue) BAD("longLongValue %s apple %lld ours %lld", w, na.longLongValue, nb.longLongValue);
            if (na.unsignedLongLongValue != nb.unsignedLongLongValue) BAD("unsignedLongLongValue %s apple %llu ours %llu", w, na.unsignedLongLongValue, nb.unsignedLongLongValue);
            if (na.integerValue != nb.integerValue || na.longValue != nb.longValue || na.unsignedIntegerValue != nb.unsignedIntegerValue || na.unsignedLongValue != nb.unsignedLongValue) BAD("integer/long values %s", w);
            if (!same(na.floatValue, nb.floatValue)) BAD("floatValue %s apple %.9g ours %.9g", w, na.floatValue, nb.floatValue);
            if (!same(na.doubleValue, nb.doubleValue)) BAD("doubleValue %s apple %.17g ours %.17g", w, na.doubleValue, nb.doubleValue);
            if (na.boolValue != nb.boolValue) BAD("boolValue %s apple %d ours %d", w, na.boolValue, nb.boolValue);
            if (![na.description isEqualToString:nb.description]) BAD("description %s apple [%s] ours [%s]", w, na.description.UTF8String, nb.description.UTF8String);
            if (![na.stringValue isEqualToString:nb.stringValue]) BAD("stringValue %s", w);
            if (![[na descriptionWithLocale:nil] isEqualToString:[nb descriptionWithLocale:nil]]) BAD("descriptionWithLocale:nil %s apple [%s] ours [%s]", w, [na descriptionWithLocale:nil].UTF8String, [nb descriptionWithLocale:nil].UTF8String);
            if (na.hash != nb.hash) BAD("hash %s apple %lu ours %lu", w, (unsigned long)na.hash, (unsigned long)nb.hash);
            if ([na compare:na2] != [nb compare:nb2]) BAD("compare %s | %s apple %ld ours %ld", w, [na2 description].UTF8String, (long)[na compare:na2], (long)[nb compare:nb2]);
            if ([na isEqualToNumber:na2] != [nb isEqualToNumber:nb2]) BAD("isEqualToNumber %s | %s", w, [na2 description].UTF8String);
            if ([na isEqual:na2] != [nb isEqual:nb2]) BAD("isEqual %s | %s", w, [na2 description].UTF8String);
            if (![na isEqual:na] || ![nb isEqual:nb] || [na isEqual:@"x"] || [nb isEqual:@"x"] || [na isEqual:nil] || [nb isEqual:nil]) BAD("isEqual self/other %s", w);
            if ([na copy] != na || [nb copy] != nb) BAD("copy returns self %s", w);
            /* getValue: through the number's own type */
            { char ba[16] = {0}, bb[16] = {0}; [na getValue:ba]; [nb getValue:bb]; if (memcmp(ba, bb, 8)) BAD("getValue %s", w); g_cases++; }
        }
        /* nil / wrong-class arguments */
        { id a = [NSNumber numberWithInt:5]; id b = [PFNumber numberWithInt:5]; g_cases += 3;
          for (int k = 0; k < 2; k++) {
              id arg = k ? (id)@"x" : nil; int ea = 0, eb = 0; long ra = 0, rb = 0; NSString *na = nil, *nb = nil;
              @try { ra = (long)[a compare:arg]; } @catch (NSException *e) { ea = 1; na = e.name; } @try { rb = (long)[b compare:arg]; } @catch (NSException *e) { eb = 1; nb = e.name; }
              if (ea != eb || ra != rb || (na && ![na isEqualToString:nb])) BAD("compare:%s apple exc %d %ld %s ours exc %d %ld %s", k ? "string" : "nil", ea, ra, na.UTF8String, eb, rb, nb.UTF8String);
              BOOL x = NO, y = NO; ea = eb = 0; @try { x = [a isEqualToNumber:arg]; } @catch (NSException *e) { ea = 1; } @try { y = [b isEqualToNumber:arg]; } @catch (NSException *e) { eb = 1; }
              if (ea != eb || x != y) BAD("isEqualToNumber:%s apple exc %d %d ours exc %d %d", k ? "string" : "nil", ea, x, eb, y);
          } }
        printf("TOTAL %ld cases, %ld mismatches\n", g_cases, g_bad);
    }
    return g_bad ? 1 : 0;
}
