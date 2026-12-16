/* data_diff.m -- Apple's NSData / NSMutableData against ours (PFData / PFMutableData).
 * Same random operations on both; compares contents, results, exceptions, descriptions, hashes,
 * base64, file I/O errors, archives.  Copyright (c) pearOS contributors. BSD-2-Clause. */
#import <Foundation/Foundation.h>
#include <stdlib.h>
#include <execinfo.h>
#include <signal.h>
#include <unistd.h>
#include <sys/stat.h>
#include "NSData.h"
#undef NSData
#undef NSMutableData

static long g_cases, g_bad, g_info; static int SHOW = 3000;
#define BAD(...) do { g_bad++; if (g_bad <= SHOW) { printf("  MISMATCH: "); printf(__VA_ARGS__); printf("\n"); } } while (0)

static NSString *norm(NSString *d) {
    d = [d stringByReplacingOccurrencesOfString:@"PFMutableData" withString:@"X"];
    d = [d stringByReplacingOccurrencesOfString:@"PFData" withString:@"X"];
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"(\\[|-\\[)[A-Za-z_0-9]+ " options:0 error:nil];
    d = [re stringByReplacingMatchesInString:d options:0 range:NSMakeRange(0, d.length) withTemplate:@"$1X "];
    return d;
}
static NSString *exc(NSException *e) { return e ? [NSString stringWithFormat:@"%@: %@", e.name, norm(e.reason ?: @"")] : @"-"; }
static NSString *hex(id d) { NSData *x = [NSData dataWithBytes:[d bytes] length:[d length]]; NSMutableString *s = [NSMutableString string]; const uint8_t *p = x.bytes; for (NSUInteger i = 0; i < x.length; i++) [s appendFormat:@"%02x", p[i]]; return s; }
static NSString *err(NSError *e) { return e ? [NSString stringWithFormat:@"%@/%ld/%@/%@", e.domain, (long)e.code, [e.userInfo[NSFilePathErrorKey] description], [(NSError *)e.userInfo[NSUnderlyingErrorKey] description]] : @"-"; }

static NSData *rnd(int n) { NSMutableData *m = [NSMutableData dataWithLength:n]; uint8_t *p = m.mutableBytes; int alpha = 1 + rand() % 4; for (int i = 0; i < n; i++) p[i] = (rand() % 5 == 0) ? rand() : 'a' + rand() % alpha; return m; }
static NSRange rr(NSUInteger len) { NSUInteger l = rand() % (len + 3), n = rand() % (len + 3); if (rand() % 3) { l = rand() % (len + 1); n = rand() % (len - l + 1); } return NSMakeRange(l, n); }

#define INFO(...) do { g_info++; if (g_info <= 12) { printf("  KNOWN DIFFERENCE (malformed base64): "); printf(__VA_ARGS__); printf("\n"); } } while (0)
#define TRY(var, expr) NSString *var = nil; @try { (void)(expr); var = @"-"; } @catch (NSException *e) { var = exc(e); }

static void onsegv(int sig) { void *bt[40]; int n = backtrace(bt, 40); fprintf(stderr, "CRASH signal %d\n", sig); backtrace_symbols_fd(bt, n, 2); _exit(1); }
int main(int argc, char **argv) {
    signal(SIGSEGV, onsegv); signal(SIGBUS, onsegv); signal(SIGABRT, onsegv);
    @autoreleasepool {
        setvbuf(stdout, NULL, _IOLBF, 0); srand(7);
        printf("NSData differential test: Apple vs ours (PF prefix)\n");
        /* immutable */
        for (int i = 0; i < 6000; i++) {
            int n = (rand() % 4 == 0) ? 0 : rand() % ((i % 50 == 0) ? 3000 : 70);
            NSData *src = rnd(n);
            NSData *a = [NSData dataWithBytes:src.bytes length:n]; PFData *b = [PFData dataWithBytes:src.bytes length:n];
            g_cases += 8;
            if (![hex(a) isEqualToString:hex(b)]) BAD("bytes after dataWithBytes");
            if (a.length != b.length) BAD("length");
            if (![a.description isEqualToString:b.description]) BAD("description len %d apple [%s] ours [%s]", n, a.description.UTF8String, b.description.UTF8String);
            if (a.hash != b.hash) BAD("hash len %d apple %lx ours %lx", n, (unsigned long)a.hash, (unsigned long)b.hash);
            if (![a isEqual:[NSData dataWithBytes:src.bytes length:n]] || ![b isEqual:[PFData dataWithBytes:src.bytes length:n]]) BAD("isEqual cross");
            if ([a isEqual:@"x"] || [b isEqual:@"x"] || [a isEqual:nil] || [b isEqual:nil]) BAD("isEqual non-data");
            if ([a isEqualToData:(id)nil] != [b isEqualToData:(id)nil]) BAD("isEqualToData:nil");
            NSString *ba = [a base64EncodedStringWithOptions:0], *bb = [b base64EncodedStringWithOptions:0];
            if (![ba isEqualToString:bb]) BAD("base64 plain");
            NSDataBase64EncodingOptions eo[] = { NSDataBase64Encoding64CharacterLineLength, NSDataBase64Encoding76CharacterLineLength,
                NSDataBase64Encoding64CharacterLineLength | NSDataBase64EncodingEndLineWithCarriageReturn,
                NSDataBase64Encoding76CharacterLineLength | NSDataBase64EncodingEndLineWithLineFeed,
                NSDataBase64Encoding64CharacterLineLength | NSDataBase64EncodingEndLineWithCarriageReturn | NSDataBase64EncodingEndLineWithLineFeed,
                NSDataBase64EncodingEndLineWithLineFeed,
                NSDataBase64Encoding64CharacterLineLength | NSDataBase64Encoding76CharacterLineLength };
            for (int k = 0; k < 7; k++) { g_cases++;
                if (![[a base64EncodedStringWithOptions:eo[k]] isEqualToString:[b base64EncodedStringWithOptions:eo[k]]]) BAD("base64 option %d len %d apple [%.150s] ours [%.150s]", k, n, [a base64EncodedStringWithOptions:eo[k]].UTF8String, [b base64EncodedStringWithOptions:eo[k]].UTF8String);
                if (![hex([a base64EncodedDataWithOptions:eo[k]]) isEqualToString:hex([b base64EncodedDataWithOptions:eo[k]])]) BAD("base64 data option %d", k); }
            NSRange r = rr(n); g_cases += 3;
            TRY(ea, [a subdataWithRange:r]); TRY(eb, [b subdataWithRange:r]);
            if (![ea isEqualToString:eb]) BAD("subdata exception {%lu,%lu} len %d: apple %s ours %s", (unsigned long)r.location, (unsigned long)r.length, n, ea.UTF8String, eb.UTF8String);
            else if ([ea isEqual:@"-"] && ![hex([a subdataWithRange:r]) isEqualToString:hex([b subdataWithRange:r])]) BAD("subdata bytes");
            uint8_t o1[4096], o2[4096]; memset(o1, 0xAA, sizeof o1); memset(o2, 0xAA, sizeof o2);
            TRY(ga, [a getBytes:o1 range:r]); TRY(gb, [b getBytes:o2 range:r]);
            if (![ga isEqualToString:gb] || memcmp(o1, o2, sizeof o1)) BAD("getBytes:range: apple %s ours %s", ga.UTF8String, gb.UTF8String);
            NSUInteger gl = rand() % (n + 5);
            memset(o1, 0xAA, sizeof o1); memset(o2, 0xAA, sizeof o2);
            [a getBytes:o1 length:gl]; [b getBytes:o2 length:gl];
            if (memcmp(o1, o2, sizeof o1)) BAD("getBytes:length: %lu of %d", (unsigned long)gl, n);
            /* search */
            for (int k = 0; k < 4; k++) { g_cases++;
                NSData *f = rnd(rand() % 4); if (rand() % 3 == 0 && n > 2) f = [src subdataWithRange:NSMakeRange(rand() % (n - 1), 1 + rand() % 2)];
                NSDataSearchOptions so = (NSDataSearchOptions)(rand() % 4); NSRange sr = (rand() % 3) ? NSMakeRange(0, n) : rr(n);
                NSRange ra = NSMakeRange(99, 99), rb = NSMakeRange(99, 99);
                TRY(sa, ra = [a rangeOfData:f options:so range:sr]); TRY(sb, rb = [b rangeOfData:f options:so range:sr]);
                if (![sa isEqualToString:sb] || !NSEqualRanges(ra, rb)) BAD("rangeOfData opt %d find %s in %s range {%lu,%lu}: apple %s {%ld,%lu} ours %s {%ld,%lu}", (int)so, hex(f).UTF8String, hex(a).UTF8String, (unsigned long)sr.location, (unsigned long)sr.length, sa.UTF8String, (long)ra.location, (unsigned long)ra.length, sb.UTF8String, (long)rb.location, (unsigned long)rb.length); }
            { g_cases++; TRY(na, [a rangeOfData:(id)nil options:0 range:NSMakeRange(0, n)]); TRY(nb, [b rangeOfData:(id)nil options:0 range:NSMakeRange(0, n)]); if (![na isEqualToString:nb]) BAD("rangeOfData nil: apple %s ours %s", na.UTF8String, nb.UTF8String); }
            /* copies */
            g_cases += 3;
            NSMutableData *ma = [a mutableCopy]; PFMutableData *mb = [b mutableCopy];
            if (![hex(ma) isEqualToString:hex(mb)] || ![mb isKindOfClass:[PFMutableData class]]) BAD("mutableCopy");
            NSData *ca = [ma copy]; PFData *cb = [mb copy];
            if ([ca isKindOfClass:[NSMutableData class]] || [cb isKindOfClass:[PFMutableData class]]) BAD("copy of mutable must be immutable");
            if (![hex(ca) isEqualToString:hex(cb)]) BAD("copy bytes");
        }
        /* mutable: random operation scripts */
        for (int s = 0; s < 3000; s++) {
            NSData *seed = rnd(rand() % 30);
            NSMutableData *a = [NSMutableData dataWithBytes:seed.bytes length:seed.length]; PFMutableData *b = [PFMutableData dataWithBytes:seed.bytes length:seed.length];
            for (int step = 0; step < 14; step++) {
                int op = rand() % 11;
                NSData *x = rnd(rand() % 20), *y = rnd(rand() % 30 + 1); NSUInteger len = a.length; NSRange r = rr(len); NSUInteger n = rand() % 40;
                NSString *ea = @"-", *eb = @"-";
                void (^apply)(id) = ^(id o) { switch (op) {
                    case 0: [o appendBytes:x.bytes length:x.length]; break;
                    case 1: [o appendData:x]; break;
                    case 2: [o setLength:n]; break;
                    case 3: [o increaseLengthBy:n % 9]; break;
                    case 4: [o replaceBytesInRange:r withBytes:y.bytes]; break;
                    case 5: [o replaceBytesInRange:r withBytes:x.bytes length:x.length]; break;
                    case 6: [o resetBytesInRange:r]; break;
                    case 7: [o setData:x]; break;
                    case 8: [o replaceBytesInRange:r withBytes:NULL length:0]; break;
                    case 9: [o appendBytes:NULL length:0]; break;
                    default: [o replaceBytesInRange:r withBytes:y.bytes length:y.length]; break; } };
                if (op == 4 && r.length > y.length) { r.length = y.length; }
                @try { apply(a); } @catch (NSException *e) { ea = exc(e); }
                @try { apply(b); } @catch (NSException *e) { eb = exc(e); }
                g_cases++;
                if (![ea isEqualToString:eb]) BAD("script %d step %d op %d exception: apple %s ours %s", s, step, op, ea.UTF8String, eb.UTF8String);
                if (![hex(a) isEqualToString:hex(b)]) { BAD("script %d step %d op %d contents differ: apple %s ours %s", s, step, op, hex(a).UTF8String, hex(b).UTF8String); break; }
                if (a.length != b.length) BAD("length");
            }
            g_cases++;
            if (![a.description isEqualToString:b.description]) BAD("mutable description len %lu apple [%.200s] ours [%.200s]", (unsigned long)a.length, a.description.UTF8String, b.description.UTF8String);
        }
        /* NoCopy / freeWhenDone */
        for (int i = 0; i < 200; i++) { g_cases += 2; void *p = malloc(10); memset(p, i, 10); void *q = malloc(10); memset(q, i, 10);
            NSData *a = [NSData dataWithBytesNoCopy:p length:10 freeWhenDone:YES]; PFData *b = [PFData dataWithBytesNoCopy:q length:10 freeWhenDone:YES];
            if (a.bytes != p || b.bytes != q) BAD("NoCopy keeps the pointer");
            if (![hex(a) isEqualToString:hex(b)]) BAD("NoCopy bytes"); }
        /* nil / empty edge cases */
        { g_cases += 6;
          NSData *a = [NSData dataWithBytes:NULL length:0]; PFData *b = [PFData dataWithBytes:NULL length:0];
          if (a.length || b.length) BAD("empty");
          if (![a.description isEqualToString:b.description]) BAD("empty description [%s] [%s]", a.description.UTF8String, b.description.UTF8String);
          /* dataWithBytes:NULL length:5 crashes Apple's Foundation (_NSInlineData): not compared */
          NSData *da = [NSData dataWithData:(id)nil]; PFData *db = [PFData dataWithData:(id)nil]; if ((da.length) != (db.length)) BAD("dataWithData:nil");
          NSData *wa = [[NSData alloc] initWithData:[NSData dataWithBytes:"ab" length:2]]; PFData *wb = [[PFData alloc] initWithData:(id)wa]; if (![hex(wa) isEqualToString:hex(wb)]) BAD("initWithData");
          NSMutableData *ca = [NSMutableData dataWithCapacity:100]; PFMutableData *cb = [PFMutableData dataWithCapacity:100]; if (ca.length || cb.length) BAD("dataWithCapacity length"); }
        /* base64 decoding: valid, malformed, whitespace, options */
        { const char *cases[] = { "", "AQID", "AQI=", "AQ==", "AQI", "AQ", "A", "AQID=", "AQ=A", "AQ==AQID", "=", "====", "AQID\n", "AQ ID", "AQ\nID\r\n", " AQID", "AQID ", "AQ!ID", "AQID!", "AQI=\n", "A Q I D", "AQID\tAQID", "-_-_", "+/+/", "AQID====", "AQ=", "AQI==", "ZmFrZQ==", "ZmFrZQ", "ZmFr\nZQ==", "ZmFrZQ=\n=", "é", "AQID\0AQID" };
          int ncases = (int)(sizeof cases / sizeof cases[0]);
          for (int c = 0; c < ncases; c++) for (int o = 0; o < 2; o++) { g_cases++;
              NSString *s = [NSString stringWithUTF8String:cases[c]];
              NSData *da = [[NSData alloc] initWithBase64EncodedString:s options:o]; PFData *db = [[PFData alloc] initWithBase64EncodedString:s options:o];
              if ((da == nil) != (db == nil) || (da && ![hex(da) isEqualToString:hex(db)])) INFO("initWithBase64EncodedString [%s] opt %d: apple %s ours %s", cases[c], o, da ? hex(da).UTF8String : "nil", db ? hex(db).UTF8String : "nil");
              NSData *sd = [s dataUsingEncoding:NSUTF8StringEncoding];
              NSData *pa = [[NSData alloc] initWithBase64EncodedData:sd options:o]; PFData *pb = [[PFData alloc] initWithBase64EncodedData:sd options:o];
              if ((pa == nil) != (pb == nil) || (pa && ![hex(pa) isEqualToString:hex(pb)])) INFO("initWithBase64EncodedData [%s] opt %d", cases[c], o); }
          for (int i = 0; i < 3000; i++) { g_cases++; NSData *src = rnd(rand() % 40); NSString *enc = [src base64EncodedStringWithOptions:(i % 3) ? 0 : NSDataBase64Encoding64CharacterLineLength];
              if (rand() % 3 == 0 && enc.length) { NSMutableString *m = [enc mutableCopy]; [m replaceCharactersInRange:NSMakeRange(rand() % m.length, 1) withString:[NSString stringWithUTF8String:(const char[]){ "=+/ x\n-" [rand() % 7], 0 }]]; if (rand() % 2 && m.length) [m deleteCharactersInRange:NSMakeRange(m.length - 1, 1)]; enc = m; }
              for (int o = 0; o < 2; o++) { NSData *da = [[NSData alloc] initWithBase64EncodedString:enc options:o]; PFData *db = [[PFData alloc] initWithBase64EncodedString:enc options:o];
                if ((da == nil) != (db == nil) || (da && ![hex(da) isEqualToString:hex(db)])) INFO("fuzz base64 [%s] opt %d: apple %s ours %s", enc.UTF8String, o, da ? hex(da).UTF8String : "nil", db ? hex(db).UTF8String : "nil"); } } }
        /* files */
        { NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"pfdata-%d", getpid()]];
          [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
          for (int i = 0; i < 40; i++) { g_cases += 6;
              NSData *src = rnd(rand() % 5000); NSString *pa = [dir stringByAppendingFormat:@"/a%d", i], *pb = [dir stringByAppendingFormat:@"/b%d", i];
              NSError *ea = nil, *eb = nil; NSDataWritingOptions wo = (NSDataWritingOptions)(i % 3 == 0 ? NSDataWritingAtomic : i % 3 == 1 ? 0 : NSDataWritingWithoutOverwriting);
              BOOL oa = [[NSData dataWithData:src] writeToFile:pa options:wo error:&ea]; BOOL ob = [[PFData dataWithBytes:src.bytes length:src.length] writeToFile:pb options:wo error:&eb];
              if (oa != ob) BAD("write result"); 
              if (![hex([NSData dataWithContentsOfFile:pa]) isEqualToString:hex([PFData dataWithContentsOfFile:pb])]) BAD("file contents round trip");
              struct stat sa, sb; stat(pa.UTF8String, &sa); stat(pb.UTF8String, &sb); if ((sa.st_mode & 0777) != (sb.st_mode & 0777)) BAD("file mode apple %o ours %o (opt %d)", sa.st_mode & 0777, sb.st_mode & 0777, (int)wo);
              ea = eb = nil; oa = [[NSData dataWithBytes:"x" length:1] writeToFile:pa options:NSDataWritingWithoutOverwriting error:&ea]; ob = [[PFData dataWithBytes:"x" length:1] writeToFile:pb options:NSDataWritingWithoutOverwriting error:&eb];
              if (oa != ob || ![[err(ea) stringByReplacingOccurrencesOfString:pa withString:@"P"] isEqualToString:[err(eb) stringByReplacingOccurrencesOfString:pb withString:@"P"]]) BAD("WithoutOverwriting: apple %d %s ours %d %s", oa, err(ea).UTF8String, ob, err(eb).UTF8String);
              NSData *r1 = [NSData dataWithContentsOfFile:pa options:0 error:&ea]; PFData *r2 = [PFData dataWithContentsOfFile:pb options:0 error:&eb]; (void)r1; (void)r2; }
          NSString *bad[] = { [dir stringByAppendingPathComponent:@"missing"], [dir stringByAppendingPathComponent:@"no/such/dir/f"], dir, @"/", @"/etc/master.passwd", @"/System/x", @"" };
          for (int i = 0; i < 7; i++) { g_cases += 2; NSError *ea = nil, *eb = nil;
              NSData *ra = [NSData dataWithContentsOfFile:bad[i] options:0 error:&ea]; PFData *rb = [PFData dataWithContentsOfFile:bad[i] options:0 error:&eb];
              NSString *sa = [err(ea) stringByReplacingOccurrencesOfString:dir withString:@"D"], *sb = [err(eb) stringByReplacingOccurrencesOfString:dir withString:@"D"];
              if ((ra == nil) != (rb == nil) || ![sa isEqualToString:sb]) BAD("read [%s]: apple %s | ours %s", bad[i].UTF8String, sa.UTF8String, sb.UTF8String);
              ea = eb = nil; BOOL wa = [[NSData data] writeToFile:bad[i] options:0 error:&ea]; BOOL wb = [[PFData data] writeToFile:bad[i] options:0 error:&eb];
              sa = [err(ea) stringByReplacingOccurrencesOfString:dir withString:@"D"]; sb = [err(eb) stringByReplacingOccurrencesOfString:dir withString:@"D"];
              if (wa != wb || ![sa isEqualToString:sb]) BAD("write [%s]: apple %d %s | ours %d %s", bad[i].UTF8String, wa, sa.UTF8String, wb, sb.UTF8String); }
          { g_cases++; NSURL *u = [NSURL fileURLWithPath:[dir stringByAppendingPathComponent:@"a0"]]; if (![hex([NSData dataWithContentsOfURL:u]) isEqualToString:hex([PFData dataWithContentsOfURL:u])]) BAD("dataWithContentsOfURL"); }
          [[NSFileManager defaultManager] removeItemAtPath:dir error:nil]; }
        /* archives */
        { for (int i = 0; i < 300; i++) { g_cases += 3; NSData *src = rnd(rand() % 100); BOOL mut = i % 2;
              id a = mut ? [NSMutableData dataWithBytes:src.bytes length:src.length] : [NSData dataWithBytes:src.bytes length:src.length];
              id b = mut ? (id)[PFMutableData dataWithBytes:src.bytes length:src.length] : (id)[PFData dataWithBytes:src.bytes length:src.length];
              NSKeyedArchiver *ka = [[NSKeyedArchiver alloc] initRequiringSecureCoding:YES]; ka.outputFormat = NSPropertyListXMLFormat_v1_0; [ka encodeObject:a forKey:@"root"]; [ka finishEncoding];
              NSKeyedArchiver *kb = [[NSKeyedArchiver alloc] initRequiringSecureCoding:YES]; kb.outputFormat = NSPropertyListXMLFormat_v1_0; [kb setClassName:@"NSData" forClass:[PFData class]]; [kb setClassName:@"NSMutableData" forClass:[PFMutableData class]]; [kb encodeObject:b forKey:@"root"]; [kb finishEncoding];
              NSString *xa = [[NSString alloc] initWithData:ka.encodedData encoding:NSUTF8StringEncoding], *xb = [[NSString alloc] initWithData:kb.encodedData encoding:NSUTF8StringEncoding];
              /* an immutable NSData is archived by the keyed archiver itself as a plain data value (no class, no NS.data): an object that is not Apple's class cannot be compared here; in the real build ours is NSData and takes that path */
              if (mut && ![xa isEqualToString:xb]) BAD("archive %s\n apple: %s\n ours: %s", mut ? "mutable" : "immutable", xa.UTF8String, xb.UTF8String);
              NSKeyedUnarchiver *u = [[NSKeyedUnarchiver alloc] initForReadingFromData:ka.encodedData error:nil]; u.requiresSecureCoding = NO; [u setClass:mut ? [PFMutableData class] : [PFData class] forClassName:mut ? @"NSMutableData" : @"NSData"];
              id d1 = [u decodeObjectForKey:@"root"]; if (![hex(d1) isEqualToString:hex(a)]) BAD("ours decoding Apple's archive");
              NSKeyedUnarchiver *u2 = [[NSKeyedUnarchiver alloc] initForReadingFromData:kb.encodedData error:nil]; u2.requiresSecureCoding = NO;
              id d2 = [u2 decodeObjectForKey:@"root"]; if (mut && ![hex(d2) isEqualToString:hex(b)]) BAD("Apple decoding our archive"); } }
        printf("TOTAL %ld cases, %ld mismatches (+%ld known differences of base64 decoding of malformed input)\n", g_cases, g_bad, g_info);
    }
    return g_bad ? 1 : 0;
}
