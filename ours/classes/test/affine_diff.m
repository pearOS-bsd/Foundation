/* affine_diff.m -- random operation sequences on Apple's NSAffineTransform and ours
 * (PFAffineTransform), compared bit for bit after every step.
 * Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <math.h>
#include <stdlib.h>
#include "NSAffineTransform.h"
#undef NSAffineTransform    /* from here NSAffineTransform is Apple's, PFAffineTransform ours */

static long g_cases, g_bad; static int SHOW = 12;
#define BAD(...) do { g_bad++; if (g_bad <= SHOW) { printf("  MISMATCH: "); printf(__VA_ARGS__); printf("\n"); } } while (0)
static BOOL same(double a, double b) { if (isnan(a) && isnan(b)) return YES; return memcmp(&a, &b, sizeof a) == 0; }
static NSString *exc(NSException *e) { return e ? [NSString stringWithFormat:@"%@: %@", e.name, e.reason] : @"-"; }
static double pick(void) {
    static double v[] = {0, 1, -1, 2, 0.5, -0.5, 3.25, 10, -7.5, 90, 45, 180, 360, 1e-9, 1e6, M_PI, M_PI / 2, 33.3, 0.1, -0.2};
    return (rand() % 4 == 0) ? (rand() % 2001 - 1000) / 8.0 : v[rand() % (sizeof v / sizeof *v)];
}
static BOOL structEqZ(NSAffineTransformStruct a, NSAffineTransformStruct b) { /* -0 equals 0 */ a.m11 += 0.0; a.m12 += 0.0; a.m21 += 0.0; a.m22 += 0.0; a.tX += 0.0; a.tY += 0.0; b.m11 += 0.0; b.m12 += 0.0; b.m21 += 0.0; b.m22 += 0.0; b.tX += 0.0; b.tY += 0.0; return a.m11 == b.m11 && a.m12 == b.m12 && a.m21 == b.m21 && a.m22 == b.m22 && a.tX == b.tX && a.tY == b.tY; }
static BOOL structEq(NSAffineTransformStruct a, NSAffineTransformStruct b) { return same(a.m11, b.m11) && same(a.m12, b.m12) && same(a.m21, b.m21) && same(a.m22, b.m22) && same(a.tX, b.tX) && same(a.tY, b.tY); }
static NSString *S(NSAffineTransformStruct s) { return [NSString stringWithFormat:@"{%.17g %.17g %.17g %.17g %.17g %.17g}", s.m11, s.m12, s.m21, s.m22, s.tX, s.tY]; }
static NSString *dataOf(NSString *x) { NSRange r = [x rangeOfString:@"<data>"]; if (r.location == NSNotFound) return @"(no data)"; NSString *t = [x substringFromIndex:r.location + 6]; return [[t substringToIndex:[t rangeOfString:@"</data>"].location] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]; }
static NSString *archiveText(id o) {
    NSKeyedArchiver *a = [[NSKeyedArchiver alloc] initRequiringSecureCoding:YES]; a.outputFormat = NSPropertyListXMLFormat_v1_0;
    [a setClassName:@"NSAffineTransform" forClass:[PFAffineTransform class]];
    [a encodeObject:o forKey:@"root"]; [a finishEncoding];
    return [[NSString alloc] initWithData:a.encodedData encoding:NSUTF8StringEncoding];
}

int main(int argc, char **argv) {
    @autoreleasepool {
        setvbuf(stdout, NULL, _IOLBF, 0);
        if (getenv("FN_DIFF_SHOW")) SHOW = atoi(getenv("FN_DIFF_SHOW"));
        int seeds = argc > 1 ? atoi(argv[1]) : 500, steps = argc > 2 ? atoi(argv[2]) : 30;
        printf("NSAffineTransform differential test: Apple vs ours (PF prefix)\n");
        for (int seed = 1; seed <= seeds; seed++) {
            srand(seed);
            NSAffineTransform *a = [NSAffineTransform transform]; PFAffineTransform *b = [PFAffineTransform transform];
            for (int step = 0; step < steps; step++) {
                int op = rand() % 11; double x = pick(), y = pick();
                NSAffineTransform *a2 = [NSAffineTransform transform]; PFAffineTransform *b2 = [PFAffineTransform transform];
                { NSAffineTransformStruct s = {pick(), pick(), pick(), pick(), pick(), pick()}; if (rand() % 3) a2.transformStruct = s, b2.transformStruct = s; }
                NSException *ea = nil, *eb = nil; g_cases++; NSAffineTransformStruct before = a.transformStruct;
                @try { switch (op) { case 0: [a translateXBy:x yBy:y]; break; case 1: [a rotateByDegrees:x]; break; case 2: [a rotateByRadians:x]; break;
                    case 3: [a scaleBy:x]; break; case 4: [a scaleXBy:x yBy:y]; break; case 5: [a invert]; break; case 6: [a appendTransform:a2]; break;
                    case 7: [a prependTransform:a2]; break; case 8: a.transformStruct = a2.transformStruct; break; case 9: [a translateXBy:x yBy:y]; [a rotateByDegrees:y]; break; default: [a scaleXBy:x yBy:y]; [a translateXBy:y yBy:x]; break; } } @catch (NSException *e) { ea = e; }
                @try { switch (op) { case 0: [b translateXBy:x yBy:y]; break; case 1: [b rotateByDegrees:x]; break; case 2: [b rotateByRadians:x]; break;
                    case 3: [b scaleBy:x]; break; case 4: [b scaleXBy:x yBy:y]; break; case 5: [b invert]; break; case 6: [b appendTransform:b2]; break;
                    case 7: [b prependTransform:b2]; break; case 8: b.transformStruct = b2.transformStruct; break; case 9: [b translateXBy:x yBy:y]; [b rotateByDegrees:y]; break; default: [b scaleXBy:x yBy:y]; [b translateXBy:y yBy:x]; break; } } @catch (NSException *e) { eb = e; }
                if (![exc(ea) isEqualToString:exc(eb)]) BAD("op %d x %.17g y %.17g: exception apple [%s] ours [%s]  matrix before %s det %.17g", op, x, y, exc(ea).UTF8String, exc(eb).UTF8String, S(before).UTF8String, before.m11 * before.m22 - before.m12 * before.m21);
                if (!structEq(a.transformStruct, b.transformStruct)) { BAD("seed %d step %d op %d x %.17g y %.17g: apple %s ours %s", seed, step, op, x, y, S(a.transformStruct).UTF8String, S(b.transformStruct).UTF8String); b.transformStruct = a.transformStruct; }
                for (int k = 0; k < 3; k++) { NSPoint p = NSMakePoint(pick(), pick()); NSSize z = NSMakeSize(pick(), pick()); g_cases += 2;
                    NSPoint p1 = [a transformPoint:p], p2 = [b transformPoint:p]; if (!same(p1.x, p2.x) || !same(p1.y, p2.y)) BAD("transformPoint {%g,%g} apple {%.17g,%.17g} ours {%.17g,%.17g}", p.x, p.y, p1.x, p1.y, p2.x, p2.y);
                    NSSize z1 = [a transformSize:z], z2 = [b transformSize:z]; if (!same(z1.width, z2.width) || !same(z1.height, z2.height)) BAD("transformSize {%g,%g} apple {%.17g,%.17g} ours {%.17g,%.17g}", z.width, z.height, z1.width, z1.height, z2.width, z2.height); }
                g_cases += 5;
                NSString *d1 = [a description], *d2 = [b description]; d2 = [d2 stringByReplacingOccurrencesOfString:@"PFAffineTransform" withString:@"NSAffineTransform"];
                NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"0x[0-9a-f]+" options:0 error:nil];
                d1 = [re stringByReplacingMatchesInString:d1 options:0 range:NSMakeRange(0, d1.length) withTemplate:@"ADDR"]; d2 = [re stringByReplacingMatchesInString:d2 options:0 range:NSMakeRange(0, d2.length) withTemplate:@"ADDR"];
                if (![d1 isEqualToString:d2]) BAD("description [%s] [%s]", d1.UTF8String, d2.UTF8String);
                if (![archiveText(a) isEqualToString:archiveText(b)]) BAD("archive differs for %s: apple data %s ours data %s", S(a.transformStruct).UTF8String, dataOf(archiveText(a)).UTF8String, dataOf(archiveText(b)).UTF8String);
                NSKeyedUnarchiver *u = [[NSKeyedUnarchiver alloc] initForReadingFromData:[archiveText(a) dataUsingEncoding:NSUTF8StringEncoding] error:nil]; u.requiresSecureCoding = NO;
                [u setClass:[PFAffineTransform class] forClassName:@"NSAffineTransform"]; PFAffineTransform *dec = [u decodeObjectForKey:@"root"];
                NSAffineTransformStruct fs; { NSAffineTransformStruct s = a.transformStruct; fs = (NSAffineTransformStruct){(float)s.m11, (float)s.m12, (float)s.m21, (float)s.m22, (float)s.tX, (float)s.tY};
                    BOOL noRot = s.m12 == 0 && s.m21 == 0; if (noRot && s.m11 == 1 && s.m22 == 1 && s.tX == 0 && s.tY == 0) fs = (NSAffineTransformStruct){1, 0, 0, 1, 0, 0};
                    else if (noRot && s.m11 == 1 && s.m22 == 1) fs = (NSAffineTransformStruct){1, 0, 0, 1, (float)s.tX, (float)s.tY};
                    else if (noRot) fs = (NSAffineTransformStruct){(float)s.m11, 0, 0, (float)s.m22, (float)s.tX, (float)s.tY}; }
                if (!structEqZ(dec.transformStruct, fs)) BAD("ours decoding Apple's archive: %s vs float-rounded %s", S(dec.transformStruct).UTF8String, S(fs).UTF8String);
                NSKeyedUnarchiver *u2 = [[NSKeyedUnarchiver alloc] initForReadingFromData:[archiveText(b) dataUsingEncoding:NSUTF8StringEncoding] error:nil]; u2.requiresSecureCoding = NO;
                NSAffineTransform *dec2 = [u2 decodeObjectForKey:@"root"]; if (!structEqZ(dec2.transformStruct, fs)) BAD("Apple decoding our archive: %s vs %s", S(dec2.transformStruct).UTF8String, S(fs).UTF8String);
                if ([a isEqual:[a copy]] != [b isEqual:[b copy]]) BAD("isEqual copy");
                if (!structEq([[NSAffineTransform alloc] initWithTransform:a].transformStruct, [[PFAffineTransform alloc] initWithTransform:b].transformStruct)) BAD("initWithTransform");
            }
        }
        printf("TOTAL %ld cases, %ld mismatches\n", g_cases, g_bad);
    }
    return g_bad ? 1 : 0;
}
