// SPDX-License-Identifier: BSD-2-Clause
// The same program run with Apple's Foundation and with ours (DYLD_FRAMEWORK_PATH) prints one line per check;
// run.py compares them.  Sections follow the usage ranking of tools/measure.  One section per process, so that a
// crash loses only its own section.
#include <objc/runtime.h>
#import <objc/message.h>
#import <Foundation/Foundation.h>
extern NSString * const NSItemProviderOptionsIssueSandboxExtensionKey;
#include <CoreFoundation/CoreFoundation.h>
#include <dlfcn.h>
#include <xpc/xpc.h>

static const char *section;

static void line(NSString *name, id value) {
    NSString *s = value ? [value description] : @"(nil)";
    s = [s stringByReplacingOccurrencesOfString:@"\n" withString:@"\\n"];
    printf("%s.%s: %s\n", section, name.UTF8String, s.UTF8String);
    fflush(stdout);
}
#define S(label, ...) @try { line(@label, (__VA_ARGS__)); } @catch (NSException *e) { line(@label, [@"raises " stringByAppendingString:e.name]); }
#define I(name, ...) S(name, ([NSString stringWithFormat:@"%lld", (long long)(__VA_ARGS__)]))
#define D(name, ...) S(name, ([NSString stringWithFormat:@"%.12g", (double)(__VA_ARGS__)]))

static NSDate *fixedDate(void) { return [NSDate dateWithTimeIntervalSince1970:1700000000.25]; }
static NSLocale *posix(void) { return [[[NSLocale alloc] initWithLocaleIdentifier:@"en_US_POSIX"] autorelease]; }
static NSTimeZone *utc(void) { return [NSTimeZone timeZoneForSecondsFromGMT:0]; }
static NSString *join(NSArray *a) { return [a componentsJoinedByString:@"|"]; }

static void strings(void) {
    NSString *s = @"Hello, Wörld /tmp/a.b.txt";
    I("length", s.length);
    S("upper", s.uppercaseString);
    S("lower", s.lowercaseString);
    S("capitalized", [@"hELLO wORLD-again" capitalizedString]);
    S("substring", [s substringWithRange:NSMakeRange(7, 5)]);
    S("from", [s substringFromIndex:20]);
    S("split", join([s componentsSeparatedByString:@" "]));
    S("splitSet", join([@"a,b;c" componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@",;"]]));
    I("range", [s rangeOfString:@"w" options:NSCaseInsensitiveSearch].location);
    I("rangeBack", [s rangeOfString:@"." options:NSBackwardsSearch].location);
    I("missing", [s rangeOfString:@"zz"].location);
    S("replace", [s stringByReplacingOccurrencesOfString:@"l" withString:@"L"]);
    S("replaceRange", [s stringByReplacingCharactersInRange:NSMakeRange(0, 5) withString:@"Howdy"]);
    S("trim", [@"  \t pad  " stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]]);
    S("pad", [@"ab" stringByPaddingToLength:5 withString:@"." startingAtIndex:0]);
    I("compare", [@"a2" compare:@"a10"]);
    I("numeric", [@"a2" compare:@"a10" options:NSNumericSearch]);
    I("caseCompare", [@"ABC" caseInsensitiveCompare:@"abc"]);
    I("localizedStandard", [@"file2" localizedStandardCompare:@"file10"]);
    I("prefix", [s hasPrefix:@"Hello"]);
    I("suffix", [s hasSuffix:@"txt"]);
    I("contains", [s containsString:@"örl"]);
    I("integer", [@"  -42abc" integerValue]);
    D("double", [@"3.5e2x" doubleValue]);
    I("bool", [@"Yes" boolValue]);
    I("equal", [s isEqualToString:s.copy]);
    S("utf8", [s dataUsingEncoding:NSUTF8StringEncoding]);
    I("ascii", [s canBeConvertedToEncoding:NSASCIIStringEncoding]);
    S("lossy", [s dataUsingEncoding:NSASCIIStringEncoding allowLossyConversion:YES]);
    S("fromData", [[[NSString alloc] initWithData:[s dataUsingEncoding:NSUTF16StringEncoding] encoding:NSUTF16StringEncoding] autorelease]);
    S("format", ([NSString stringWithFormat:@"%@ %d %.3f %5s|%-5d|%lu %%", @"x", -3, 1.5, "ab", 7, 9ul]));
    S("positional", ([NSString stringWithFormat:@"%2$@-%1$@", @"a", @"b"]));
    S("mutable", ({ NSMutableString *m = [NSMutableString stringWithString:@"abc"];
        [m appendString:@"def"]; [m insertString:@">" atIndex:0]; [m deleteCharactersInRange:NSMakeRange(2, 2)];
        [m appendFormat:@"%d", 5]; [m replaceOccurrencesOfString:@"d" withString:@"DD" options:0 range:NSMakeRange(0, m.length)]; m; }));
    S("folding", [@"Éàç" stringByFoldingWithOptions:NSDiacriticInsensitiveSearch locale:nil]);
    S("percent", [@"a b&c=ü" stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]]);
    S("unpercent", [@"a%20b%C3%BC" stringByRemovingPercentEncoding]);
    S("enumerate", ({ NSMutableArray *a = [NSMutableArray array];
        [@"one two\nthree" enumerateSubstringsInRange:NSMakeRange(0, 13) options:NSStringEnumerationByWords
            usingBlock:^(NSString *w, NSRange r, NSRange er, BOOL *stop) { [a addObject:w]; }]; join(a); }));
    S("lines", ({ NSMutableArray *a = [NSMutableArray array];
        [@"l1\r\nl2\nl3" enumerateLinesUsingBlock:^(NSString *l, BOOL *stop) { [a addObject:l]; }]; join(a); }));
}

static void paths(void) {
    NSString *p = @"/usr//local/lib/foo.tar.gz";
    S("last", p.lastPathComponent);
    S("ext", p.pathExtension);
    S("noExt", p.stringByDeletingPathExtension);
    S("parent", p.stringByDeletingLastPathComponent);
    S("append", [@"/a/b/" stringByAppendingPathComponent:@"c/d/"]);
    S("appendExt", [@"/a/b/" stringByAppendingPathExtension:@"z"]);
    S("components", join(p.pathComponents));
    S("fromComponents", [NSString pathWithComponents:@[ @"/", @"a", @"b" ]]);
    I("absolute", p.isAbsolutePath);
    S("standardize", [@"/usr/./local/../lib" stringByStandardizingPath]);
    S("tilde", [[NSHomeDirectory() stringByAppendingPathComponent:@"x"] stringByAbbreviatingWithTildeInPath]);
    S("expand", [[@"~/y" stringByExpandingTildeInPath] substringFromIndex:NSHomeDirectory().length]);
}

static void numbers(void) {
    S("int", @42);
    S("neg", [NSNumber numberWithLongLong:-9000000000LL]);
    S("double", @3.25);
    S("float", @0.1f);
    S("bool", @YES);
    S("objcType", ([NSString stringWithFormat:@"%s %s %s %s", (@1).objCType, (@1.5).objCType, @YES.objCType, [@'a' objCType]]));
    I("compare", [@2 compare:@2.5]);
    I("equal", [@1 isEqual:@1.0]);
    I("hash", (@1234).hash);
    S("string", [@1e21 stringValue]);
    S("decimal", [NSDecimalNumber decimalNumberWithString:@"123.450"]);
    S("decimalAdd", [[NSDecimalNumber decimalNumberWithString:@"0.1"] decimalNumberByAdding:[NSDecimalNumber decimalNumberWithString:@"0.2"]]);
    S("decimalDiv", [[NSDecimalNumber one] decimalNumberByDividingBy:[NSDecimalNumber decimalNumberWithString:@"3"]]);
    S("value", [NSValue valueWithRange:NSMakeRange(3, 4)]);
    I("pointValue", [[NSValue valueWithPoint:NSMakePoint(5, 6)] pointValue].y);
}

static void collections(void) {
    NSArray *a = @[ @"b", @"a", @"c", @"a" ];
    S("join", join(a));
    S("sorted", join([a sortedArrayUsingSelector:@selector(compare:)]));
    S("comparator", join([a sortedArrayUsingComparator:^NSComparisonResult(id x, id y) { return [y compare:x]; }]));
    S("sortDesc", join([a sortedArrayUsingDescriptors:@[ [NSSortDescriptor sortDescriptorWithKey:@"self" ascending:NO] ]]));
    S("filtered", join([a filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"self > 'a'"]]));
    S("subarray", join([a subarrayWithRange:NSMakeRange(1, 2)]));
    I("indexOf", [a indexOfObject:@"c"]);
    S("plus", join([a arrayByAddingObjectsFromArray:@[ @"z" ]]));
    S("kvc", join([a valueForKey:@"uppercaseString"]));
    S("description", a);
    S("first", a.firstObject);
    I("firstCommon", [[a firstObjectCommonWithArray:@[ @"c", @"a" ]] isEqual:@"a"]);
    S("set", join([[[NSSet setWithArray:a] allObjects] sortedArrayUsingSelector:@selector(compare:)]));
    S("orderedSet", join([[NSOrderedSet orderedSetWithArray:a] array]));
    NSCountedSet *c = [NSCountedSet setWithArray:a];
    I("counted", [c countForObject:@"a"]);
    NSDictionary *d = @{ @"k2" : @2, @"k1" : @1 };
    S("dict", d);
    S("keys", join([d.allKeys sortedArrayUsingSelector:@selector(compare:)]));
    S("keysByValue", join([d keysSortedByValueUsingSelector:@selector(compare:)]));
    S("valuesFor", join([d objectsForKeys:@[ @"k1", @"no" ] notFoundMarker:@"-"]));
    S("outOfRange", a[10]);
    S("nilInsert", ({ NSMutableArray *m = [NSMutableArray array]; id n = nil; [m addObject:n]; @"no"; }));
    NSMutableIndexSet *is = [NSMutableIndexSet indexSet];
    [is addIndexesInRange:NSMakeRange(3, 4)]; [is addIndex:10]; [is removeIndex:4];
    I("indexCount", is.count);
    I("indexAfter", [is indexGreaterThanIndex:6]);
    S("indexPath", ({ NSIndexPath *ip = [[NSIndexPath indexPathWithIndex:1] indexPathByAddingIndex:2];
        [NSString stringWithFormat:@"%lu %lu", (unsigned long)ip.length, (unsigned long)[ip indexAtPosition:1]]; }));
    NSPointerArray *pa = [NSPointerArray strongObjectsPointerArray];
    [pa addPointer:@"x"]; [pa addPointer:NULL];
    I("pointerArray", pa.count);
    NSHashTable *h = [NSHashTable weakObjectsHashTable];
    [h addObject:a]; I("hashTable", h.count);
    NSMapTable *mt = [NSMapTable strongToStrongObjectsMapTable];
    [mt setObject:@"v" forKey:@"k"]; S("mapTable", [mt objectForKey:@"k"]);
    S("enumerator", join([[a reverseObjectEnumerator] allObjects]));
}

static void errors(void) {
    NSError *e = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileReadNoSuchFileError userInfo:@{ NSFilePathErrorKey : @"/no/such" }];
    S("domain", e.domain);
    I("code", e.code);
    S("localized", e.localizedDescription);
    S("reason", e.localizedFailureReason);
    NSError *p = [NSError errorWithDomain:NSPOSIXErrorDomain code:2 userInfo:nil];
    S("posix", p.localizedDescription);
    S("custom", [[NSError errorWithDomain:@"x" code:7 userInfo:nil] localizedDescription]);
    S("description", [[NSError errorWithDomain:@"x" code:7 userInfo:nil] description]);
    @try { [NSException raise:@"PearTest" format:@"n=%d", 3]; }
    @catch (NSException *x) { S("exception", ([NSString stringWithFormat:@"%@ %@", x.name, x.reason])); }
    @finally { S("finally", @"yes"); }
}

static void attributed(void) {
    NSAttributedString *a = [[[NSAttributedString alloc] initWithString:@"hello" attributes:@{ @"A" : @1 }] autorelease];
    I("length", a.length);
    S("attr", [a attribute:@"A" atIndex:2 effectiveRange:NULL]);
    NSMutableAttributedString *m = [[[NSMutableAttributedString alloc] initWithAttributedString:a] autorelease];
    [m addAttribute:@"B" value:@2 range:NSMakeRange(1, 2)];
    [m replaceCharactersInRange:NSMakeRange(0, 1) withString:@"J"];
    [m appendAttributedString:a];
    S("string", m.string);
    NSRange r; [m attributesAtIndex:1 effectiveRange:&r];
    S("effective", NSStringFromRange(r));
    S("sub", [[m attributedSubstringFromRange:NSMakeRange(1, 3)] string]);
    __block int runs = 0;
    [m enumerateAttributesInRange:NSMakeRange(0, m.length) options:0 usingBlock:^(NSDictionary *d, NSRange rr, BOOL *stop) { runs++; }];
    I("runs", runs);
}

@interface Observer : NSObject
@property (retain) NSMutableString *log;
@property (copy) NSString *name;
@property (assign) NSInteger count;
@end
@implementation Observer
- (void)got:(NSNotification *)n { [self.log appendFormat:@"%@(%@);", n.name, n.userInfo[@"v"]]; }
- (void)observeValueForKeyPath:(NSString *)k ofObject:(id)o change:(NSDictionary *)c context:(void *)ctx {
    [self.log appendFormat:@"%@:%@>%@;", k, c[NSKeyValueChangeOldKey], c[NSKeyValueChangeNewKey]];
}
@end

static void notifications(void) {
    Observer *o = [[Observer new] autorelease];
    o.log = [NSMutableString string];
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:o selector:@selector(got:) name:@"N1" object:nil];
    id token = [nc addObserverForName:@"N2" object:nil queue:nil usingBlock:^(NSNotification *n) { [o.log appendString:@"block;"]; }];
    [nc postNotificationName:@"N1" object:nil userInfo:@{ @"v" : @1 }];
    [nc postNotificationName:@"N2" object:o];
    [nc removeObserver:o];
    [nc removeObserver:token];
    [nc postNotificationName:@"N1" object:nil];
    S("log", o.log);
    Observer *q = [[Observer new] autorelease];
    q.log = [NSMutableString string];
    [[NSNotificationQueue defaultQueue] enqueueNotification:[NSNotification notificationWithName:@"Q" object:q] postingStyle:NSPostNow];
    I("queued", q.log.length);
}

static void kvc(void) {
    Observer *o = [[Observer new] autorelease];
    o.log = [NSMutableString string];
    Observer *t = [[Observer new] autorelease];
    t.log = [NSMutableString string];
    [t addObserver:o forKeyPath:@"name" options:NSKeyValueObservingOptionOld | NSKeyValueObservingOptionNew context:NULL];
    t.name = @"a";
    [t setValue:@"b" forKey:@"name"];
    [t removeObserver:o forKeyPath:@"name"];
    t.name = @"c";
    S("kvo", o.log);
    [t setValue:@5 forKey:@"count"];
    I("scalar", t.count);
    S("boxed", [t valueForKey:@"count"]);
    S("keyPath", [@{ @"a" : @{ @"b" : @3 } } valueForKeyPath:@"a.b"]);
    S("sum", [(@[ @1, @2, @3 ]) valueForKeyPath:@"@sum.self"]);
    S("unknown", [t valueForKey:@"nothing"]);
}

static void dates(void) {
    NSDate *d = fixedDate();
    D("since1970", d.timeIntervalSince1970);
    D("interval", [[d dateByAddingTimeInterval:10] timeIntervalSinceDate:d]);
    S("description", d);
    NSDateFormatter *f = [[NSDateFormatter new] autorelease];
    f.locale = posix(); f.timeZone = utc(); f.dateFormat = @"yyyy-MM-dd'T'HH:mm:ss.SSS EEE MMM z";
    S("format", [f stringFromDate:d]);
    D("parse", [[f dateFromString:@"2001-02-03T04:05:06.000 Sat Feb GMT"] timeIntervalSince1970]);
    f.locale = [[[NSLocale alloc] initWithLocaleIdentifier:@"en_US"] autorelease];
    f.dateStyle = NSDateFormatterLongStyle; f.timeStyle = NSDateFormatterShortStyle;
    S("styles", [f stringFromDate:d]);
    f.locale = [[[NSLocale alloc] initWithLocaleIdentifier:@"ro_RO"] autorelease];
    S("ro", [f stringFromDate:d]);
    NSISO8601DateFormatter *iso = [[NSISO8601DateFormatter new] autorelease];
    S("iso", [iso stringFromDate:d]);
    NSCalendar *c = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    c.timeZone = utc();
    NSDateComponents *k = [c components:NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay | NSCalendarUnitHour fromDate:d];
    S("components", ([NSString stringWithFormat:@"%ld-%ld-%ld %ld", (long)k.year, (long)k.month, (long)k.day, (long)k.hour]));
    NSDateComponents *add = [[NSDateComponents new] autorelease]; add.month = 3; add.day = -1;
    D("adding", [[c dateByAddingComponents:add toDate:d options:0] timeIntervalSince1970]);
    D("startOfDay", [[c startOfDayForDate:d] timeIntervalSince1970]);
    I("weekday", [c component:NSCalendarUnitWeekday fromDate:d]);
    S("timeZone", [[NSTimeZone timeZoneWithName:@"Europe/Bucharest"] abbreviationForDate:d]);
    I("offset", [[NSTimeZone timeZoneWithName:@"Europe/Bucharest"] secondsFromGMTForDate:d]);
}

static void formatters(void) {
    NSNumberFormatter *n = [[NSNumberFormatter new] autorelease];
    n.locale = [[[NSLocale alloc] initWithLocaleIdentifier:@"en_US"] autorelease];
    n.numberStyle = NSNumberFormatterDecimalStyle;
    S("decimal", [n stringFromNumber:@1234567.891]);
    n.numberStyle = NSNumberFormatterCurrencyStyle;
    S("currency", [n stringFromNumber:@-12.5]);
    n.numberStyle = NSNumberFormatterPercentStyle;
    S("percent", [n stringFromNumber:@0.25]);
    n.numberStyle = NSNumberFormatterSpellOutStyle;
    S("spell", [n stringFromNumber:@123]);
    n.numberStyle = NSNumberFormatterNoStyle;
    n.minimumIntegerDigits = 3; n.maximumFractionDigits = 1;
    S("digits", [n stringFromNumber:@7.25]);
    S("parse", [n numberFromString:@"12"]);
    S("bytes", [NSByteCountFormatter stringFromByteCount:12345678 countStyle:NSByteCountFormatterCountStyleFile]);
    S("bytesZero", [NSByteCountFormatter stringFromByteCount:0 countStyle:NSByteCountFormatterCountStyleMemory]);
    NSDateComponentsFormatter *dc = [[NSDateComponentsFormatter new] autorelease];
    dc.unitsStyle = NSDateComponentsFormatterUnitsStyleFull;
    S("duration", [dc stringFromTimeInterval:3725]);
    NSISO8601DateFormatter *iso = [[NSISO8601DateFormatter new] autorelease];
    D("isoParse", [[iso dateFromString:@"2020-01-02T03:04:05Z"] timeIntervalSince1970]);
    if (NSClassFromString(@"NSListFormatter")) S("list", [NSListFormatter localizedStringByJoiningStrings:@[ @"a", @"b", @"c" ]]);
}

static void predicates(void) {
    NSDictionary *o = @{ @"name" : @"Alice", @"age" : @30, @"tags" : @[ @"x", @"y" ] };
    for (NSString *f in @[ @"name == 'Alice'", @"age > 20 AND age < 40", @"name BEGINSWITH[c] 'al'", @"name CONTAINS 'lic'",
                           @"name LIKE 'A*e'", @"name MATCHES 'A.+'", @"ANY tags == 'y'", @"age BETWEEN {1, 40}",
                           @"name IN {'Bob', 'Alice'}", @"NOT (age == 30) OR name ENDSWITH 'e'" ]) {
        @try {
            NSPredicate *p = [NSPredicate predicateWithFormat:f];
            line(f, [NSString stringWithFormat:@"%d %@", [p evaluateWithObject:o], p.predicateFormat]);
        } @catch (NSException *e) { line(f, e.name); }
    }
    S("args", ([[NSPredicate predicateWithFormat:@"%K = %@", @"name", @"x"] predicateFormat]));
    S("expression", [[NSExpression expressionWithFormat:@"2*3+1"] expressionValueWithObject:nil context:nil]);
}

static void serialization(void) {
    {
        NSString *description = nil;
        NSPropertyListFormat format = 0;
        NSData *old = [NSPropertyListSerialization dataFromPropertyList:@{@"a" : @[ @1, @"b" ]}
                                                                 format:NSPropertyListBinaryFormat_v1_0
                                                       errorDescription:&description];
        id back = [NSPropertyListSerialization propertyListFromData:old
                                                   mutabilityOption:NSPropertyListMutableContainers
                                                             format:&format
                                                   errorDescription:&description];
        line(@"old", [NSString stringWithFormat:@"%@ %d %d %@", back, (int)format, description != nil,
                                               @([[back objectForKey:@"a"] isKindOfClass:[NSMutableArray class]])]);
    }
    NSDictionary *o = @{ @"b" : @YES, @"i" : @3, @"d" : @1.5, @"s" : @"ü\"/\n", @"a" : @[ @1, [NSNull null] ] };
    NSData *j = [NSJSONSerialization dataWithJSONObject:o options:NSJSONWritingSortedKeys error:NULL];
    S("json", [[[NSString alloc] initWithData:j encoding:NSUTF8StringEncoding] autorelease]);
    NSData *jp = [NSJSONSerialization dataWithJSONObject:@{ @"a" : @[] } options:NSJSONWritingPrettyPrinted error:NULL];
    S("jsonPretty", [[[NSString alloc] initWithData:jp encoding:NSUTF8StringEncoding] autorelease]);
    S("parsed", [NSJSONSerialization JSONObjectWithData:[@"{\"x\":[1,2.5,true,null,\"\\u0041\"]}" dataUsingEncoding:NSUTF8StringEncoding] options:0 error:NULL]);
    NSError *err = nil;
    [NSJSONSerialization JSONObjectWithData:[@"{bad" dataUsingEncoding:NSUTF8StringEncoding] options:0 error:&err];
    S("jsonError", ([NSString stringWithFormat:@"%@ %ld", err.domain, (long)err.code]));
    I("valid", [NSJSONSerialization isValidJSONObject:@[ fixedDate() ]]);
    NSDictionary *pl = @{ @"k" : @[ @1, @"two", fixedDate() ] };
    NSData *x = [NSPropertyListSerialization dataWithPropertyList:pl format:NSPropertyListXMLFormat_v1_0 options:0 error:NULL];
    S("plist", [[[NSString alloc] initWithData:x encoding:NSUTF8StringEncoding] autorelease]);
    S("plistBack", [NSPropertyListSerialization propertyListWithData:x options:0 format:NULL error:NULL]);
    NSData *k = [NSKeyedArchiver archivedDataWithRootObject:pl requiringSecureCoding:NO error:NULL];
    S("keyed", [NSKeyedUnarchiver unarchiveObjectWithData:k]);
    I("keyedLength", k.length);
    I("classNameShared", NSStringFromClass([NSDate class]) == NSStringFromClass([NSDate class]));
    S("base64", [[@"pearOS" dataUsingEncoding:NSUTF8StringEncoding] base64EncodedStringWithOptions:0]);
    NSData *z = [[@"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" dataUsingEncoding:NSUTF8StringEncoding] compressedDataUsingAlgorithm:NSDataCompressionAlgorithmZlib error:NULL];
    I("compressed", z.length > 0 && z.length < 20);
}

// a note posted from -dealloc: nothing may keep it after the post, the object is gone
static int dyingPosts;
@interface PearDying : NSObject
@end
@implementation PearDying
- (void)dealloc {
    [[NSNotificationCenter defaultCenter] postNotificationName:@"PearDying" object:self];
    [super dealloc];
}
@end

// private connection methods system frameworks use
@interface NSXPCConnection (PearPrivate)
- (dispatch_queue_t)_queue;
- (id)userInfo;
- (void)setUserInfo:(id)info;
- (void)addBarrierBlock:(void (^)(void))block;
- (void (^)(void))_additionalInvalidationHandler;
- (void)set_additionalInvalidationHandler:(void (^)(void))handler;
@end

static void connections(void) {
    NSXPCConnection *c = [[NSXPCConnection alloc] initWithServiceName:@"com.apple.pearos.none"];
    line(@"queue", [NSString stringWithFormat:@"%d", [c _queue] != NULL]);
    line(@"user-info", [NSString stringWithFormat:@"%@", c.userInfo]);
    c.userInfo = @{@"a": @1};
    line(@"user-info-set", [NSString stringWithFormat:@"%@", c.userInfo]);
    __block int order = 0, additional = 0, public = 0;
    dispatch_semaphore_t done = dispatch_semaphore_create(0), barrier = dispatch_semaphore_create(0);
    [c set_additionalInvalidationHandler:^{ additional = ++order; }];
    c.invalidationHandler = ^{ public = ++order; dispatch_semaphore_signal(done); };
    [c resume];
    [c addBarrierBlock:^{ dispatch_semaphore_signal(barrier); }];
    line(@"barrier", [NSString stringWithFormat:@"%ld",
                      dispatch_semaphore_wait(barrier, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC))]);
    [c invalidate];
    dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC));
    usleep(200000);
    line(@"invalidation-order", [NSString stringWithFormat:@"additional %d public %d", additional, public]);
}

// the private delegate of a connection takes incoming messages and replies and invokes them itself
@protocol PearEcho
- (void)echo:(NSString *)text reply:(void (^)(NSString *))reply;
@end

@interface PearEchoServer : NSObject <PearEcho, NSXPCListenerDelegate> {
@public
    id invocationDelegate;
    NSXPCConnection *peer;
}
@end

@interface PearInvoker : NSObject {
@public
    dispatch_queue_t queue;
    int messages, replies;
}
@end
@implementation PearInvoker
- (void)connection:(NSXPCConnection *)connection handleInvocation:(NSInvocation *)invocation isReply:(BOOL)isReply {
    if (isReply) replies++; else messages++;
    [invocation retainArguments];      // as ViewBridge does: the connection does not
    dispatch_async(queue, ^{ [invocation invoke]; });
}
@end

@implementation PearEchoServer
- (void)echo:(NSString *)text reply:(void (^)(NSString *))reply { reply([text uppercaseString]); }
- (BOOL)listener:(NSXPCListener *)listener shouldAcceptNewConnection:(NSXPCConnection *)connection {
    connection.exportedInterface = [NSXPCInterface interfaceWithProtocol:@protocol(PearEcho)];
    connection.exportedObject = self;
    [(id)connection setDelegate:invocationDelegate];
    peer = [connection retain];
    [connection resume];
    return YES;
}
@end

static void delegates(void) {
    PearInvoker *invoker = [PearInvoker new];
    invoker->queue = dispatch_queue_create("pear.invoker", NULL);
    PearEchoServer *server = [PearEchoServer new];
    server->invocationDelegate = invoker;
    NSXPCListener *listener = [NSXPCListener anonymousListener];
    listener.delegate = server;
    [listener resume];
    NSXPCConnection *c = [[NSXPCConnection alloc] initWithListenerEndpoint:listener.endpoint];
    c.remoteObjectInterface = [NSXPCInterface interfaceWithProtocol:@protocol(PearEcho)];
    [(id)c setDelegate:invoker];
    [c resume];
    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    __block NSString *answer = nil;
    __block int onQueue = 0;
    [[c remoteObjectProxy] echo:@"pear" reply:^(NSString *text) {
        answer = [text copy];
        onQueue = !strcmp(dispatch_queue_get_label(DISPATCH_CURRENT_QUEUE_LABEL), "pear.invoker");
        dispatch_semaphore_signal(done);
    }];
    long timedOut = dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC));
    line(@"echo", [NSString stringWithFormat:@"%ld %@", timedOut, answer]);
    line(@"handled", [NSString stringWithFormat:@"messages %d replies %d on-queue %d", invoker->messages,
                                                invoker->replies, onQueue]);
    [c invalidate];
    [listener invalidate];
}

// the spell checker's record of a key press
@interface NSTextCheckingKeyEvent : NSObject <NSSecureCoding>
- (instancetype)initWithKeyboardLayoutType:(long)type keyboardType:(unsigned long)keyboard identifier:(NSString *)identifier
                           primaryLanguage:(NSString *)language flags:(unsigned long)flags timestamp:(double)time
                                characters:(NSString *)characters charactersIgnoringModifiers:(NSString *)unmodified;
@end

static void keyevents(void) {
    Class class = NSClassFromString(@"NSTextCheckingKeyEvent");
    for (long type = -1; type < 4; type++) {
        id e = [[class alloc] initWithKeyboardLayoutType:type keyboardType:40 identifier:@"com.apple.keylayout.US"
                                         primaryLanguage:@"en" flags:256 timestamp:1234567.8912345 characters:@"A"
                             charactersIgnoringModifiers:@"a"];
        line([NSString stringWithFormat:@"event%ld", type],
             [NSString stringWithFormat:@"%@ | %lu", e, (unsigned long)[e hash]]);
        NSData *data = [NSKeyedArchiver archivedDataWithRootObject:e requiringSecureCoding:YES error:NULL];
        id back = [NSKeyedUnarchiver unarchivedObjectOfClass:class fromData:data error:NULL];
        id other = [[class alloc] initWithKeyboardLayoutType:type keyboardType:41 identifier:@"com.apple.keylayout.US"
                                             primaryLanguage:@"en" flags:256 timestamp:1234567.8912345 characters:@"A"
                                 charactersIgnoringModifiers:@"a"];
        line([NSString stringWithFormat:@"round%ld", type],
             [NSString stringWithFormat:@"%d %d %@", [back isEqual:e], [other isEqual:e], back]);
    }
}

// orthographies: the ones that are only flags, and the ones with a language map
@interface NSOrthography (PearFlags)
+ (id)orthographyWithFlags:(unsigned)flags;
- (unsigned)orthographyFlags;
@end

static void describeOrthography(NSString *name, NSOrthography *o) {
    NSData *data = [NSKeyedArchiver archivedDataWithRootObject:o requiringSecureCoding:YES error:NULL];
    NSOrthography *back = [NSKeyedUnarchiver unarchivedObjectOfClass:[NSOrthography class] fromData:data error:NULL];
    NSString *text = o.description;
    NSMutableString *map = [NSMutableString string];
    for (NSString *script in [o.languageMap.allKeys sortedArrayUsingSelector:@selector(compare:)])
        [map appendFormat:@"%@=%@;", script, [o.languageMap[script] componentsJoinedByString:@","]];
    line(name, [NSString stringWithFormat:@"%@ %@ %u %@ %@ %@ | %@ %d %d", NSStringFromClass([o class]),
                NSStringFromClass([o classForCoder]), o.orthographyFlags, [text substringFromIndex:[text rangeOfString:@">"].location],
                [o.allLanguages componentsJoinedByString:@","], map, NSStringFromClass([back class]), [back isEqual:o],
                o.orthographyFlags ? o.hash == o.orthographyFlags : 1]);
}

static void orthographies(void) {
    Class simple = NSClassFromString(@"NSSimpleOrthography");
    unsigned flags[] = {0x08000000, 0x30000001, 0x30000102, 0x42c00103, 0x38000000, 0x30000000, 0x5a8c6302};
    for (int i = 0; i < 7; i++)
        describeOrthography([NSString stringWithFormat:@"flags%x", flags[i]], [simple orthographyWithFlags:flags[i]]);
    describeOrthography(@"three", [NSOrthography orthographyWithDominantScript:@"Latn" languageMap:@{@"Latn": @[@"en", @"fr", @"de"]}]);
    describeOrthography(@"two", [NSOrthography orthographyWithDominantScript:@"Latn" languageMap:@{@"Latn": @[@"en", @"fr"]}]);
    describeOrthography(@"scripts", [NSOrthography orthographyWithDominantScript:@"Latn" languageMap:@{@"Latn": @[@"en"], @"Grek": @[@"el"], @"Cyrl": @[@"ru"]}]);
    describeOrthography(@"default", [NSOrthography defaultOrthographyForLanguage:@"ru"]);
}

// the text checking results: kinds, descriptions, archives, moved ranges
@interface NSTextCheckingResult (PearPrivate)
+ (id)correctionCheckingResultWithRange:(NSRange)r replacementString:(NSString *)s alternativeStrings:(NSArray *)a;
- (NSArray *)alternativeStrings;
- (BOOL)_adjustRangesWithOffset:(NSInteger)offset;
- (BOOL)timeIsSignificant;
- (id)initWithRange:(NSRange)range replacementString:(NSString *)string;
@end

static NSString *oneLine(id o) {
    if (!o)
        return @"(nil)";
    NSString *s = [[o description] stringByReplacingOccurrencesOfString:@"\n" withString:@""];
    s = [s stringByReplacingOccurrencesOfString:@"    " withString:@""];
    return [[NSRegularExpression regularExpressionWithPattern:@"0x[0-9a-f]{6,}" options:0 error:NULL]
        stringByReplacingMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:@"P"];
}

static void textresults(void) {
    NSRange g = NSMakeRange(1, 4), two[2] = {{1, 4}, {2, 1}};
    NSArray *details = @[@{@"NSGrammarRange": [NSValue valueWithRange:NSMakeRange(2, 1)], @"NSGrammarUserDescription": @"u"}];
    NSArray *all = @[
        [NSTextCheckingResult orthographyCheckingResultWithRange:g orthography:[NSOrthography defaultOrthographyForLanguage:@"en"]],
        [NSTextCheckingResult spellCheckingResultWithRange:g],
        [NSTextCheckingResult grammarCheckingResultWithRange:g details:details],
        [NSTextCheckingResult correctionCheckingResultWithRange:g replacementString:@"the" alternativeStrings:@[@"a", @"b"]],
        [NSTextCheckingResult correctionCheckingResultWithRange:g replacementString:@"the"],
        [NSTextCheckingResult replacementCheckingResultWithRange:g replacementString:@"the"],
        [NSTextCheckingResult dashCheckingResultWithRange:g replacementString:@"-"],
        [NSTextCheckingResult quoteCheckingResultWithRange:g replacementString:@"q"],
        [NSTextCheckingResult linkCheckingResultWithRange:g URL:[NSURL URLWithString:@"http://a.b/c"]],
        [NSTextCheckingResult addressCheckingResultWithRange:g components:@{@"City": @"x"}],
        [NSTextCheckingResult transitInformationCheckingResultWithRange:g components:@{@"Airline": @"x"}],
        [NSTextCheckingResult phoneNumberCheckingResultWithRange:g phoneNumber:@"123"],
        [NSTextCheckingResult dateCheckingResultWithRange:g date:[NSDate dateWithTimeIntervalSinceReferenceDate:1000]
                                                 timeZone:[NSTimeZone timeZoneWithName:@"Europe/Bucharest"] duration:60],
        [NSTextCheckingResult regularExpressionCheckingResultWithRanges:two count:2
            regularExpression:[NSRegularExpression regularExpressionWithPattern:@"a(b)" options:0 error:NULL]],
    ];
    int i = 0;
    for (NSTextCheckingResult *r in all) {
        NSString *name = [NSString stringWithFormat:@"r%d", i++];
        NSMutableString *chain = [NSMutableString string];
        for (Class c = [r class]; c != [NSObject class]; c = class_getSuperclass(c))
            [chain appendFormat:@"%s ", class_getName(c)];
        NSTextCheckingResult *moved = [r resultByAdjustingRangesWithOffset:3];
        NSData *data = [NSKeyedArchiver archivedDataWithRootObject:r requiringSecureCoding:YES error:NULL];
        NSTextCheckingResult *back = data ? [NSKeyedUnarchiver unarchivedObjectOfClass:[NSTextCheckingResult class] fromData:data error:NULL] : nil;
        line(name, [NSString stringWithFormat:@"%@| %llu %@ %@ %@ %d | %@ | %@", chain, r.resultType, oneLine(r),
                    NSStringFromRange(moved.range), oneLine([r alternativeStrings]), [r timeIsSignificant], oneLine(back),
                    oneLine(back.grammarDetails)]);
    }
    NSTextCheckingResult *completion = [[NSClassFromString(@"NSCompletionCheckingResult") alloc] initWithRange:g replacementString:@"x"];
    NSData *packed = [NSKeyedArchiver archivedDataWithRootObject:completion requiringSecureCoding:YES error:NULL];
    line(@"completion", [NSString stringWithFormat:@"%llu %@ %@", completion.resultType, oneLine(completion),
                        oneLine([NSKeyedUnarchiver unarchivedObjectOfClass:[NSTextCheckingResult class] fromData:packed error:NULL])]);
    NSTextCheckingResult *spell = [NSTextCheckingResult spellCheckingResultWithRange:g];
    BOOL did = [spell _adjustRangesWithOffset:2];
    line(@"inPlace", [NSString stringWithFormat:@"%d %@", did, NSStringFromRange(spell.range)]);
}

// what UIFoundation's text storage is built on reports every change through edited:range:changeInLength:
static NSMutableString *edits;

@interface PearEdits : NSObject
@end
@implementation PearEdits
- (void)edited:(NSUInteger)mask range:(NSRange)range changeInLength:(NSInteger)delta {
    [edits appendFormat:@"[%lu %@ %ld]", (unsigned long)mask, NSStringFromRange(range), (long)delta];
}
@end

static void editing(void) {
    Class sub = objc_allocateClassPair(NSClassFromString(@"NSConcreteMutableAttributedString"), "PearEditedString", 0);
    Method m = class_getInstanceMethod([PearEdits class], @selector(edited:range:changeInLength:));
    class_addMethod(sub, method_getName(m), method_getImplementation(m), method_getTypeEncoding(m));
    objc_registerClassPair(sub);
    NSAttributedString *other = [[NSAttributedString alloc] initWithString:@"XY" attributes:@{@"k": @1}];
    void (^check)(NSString *, void (^)(NSMutableAttributedString *)) = ^(NSString *name, void (^change)(NSMutableAttributedString *)) {
        edits = [NSMutableString string];
        NSMutableAttributedString *s = [[sub alloc] initWithString:@"hello world"];
        [edits appendString:@" "];
        change(s);
        line(name, [NSString stringWithFormat:@"%@ %@", edits, s.string]);
    };
    check(@"replace", ^(NSMutableAttributedString *s) { [s replaceCharactersInRange:NSMakeRange(1, 2) withString:@"ABC"]; });
    check(@"empty", ^(NSMutableAttributedString *s) { [s replaceCharactersInRange:NSMakeRange(0, 0) withString:@""]; });
    check(@"set", ^(NSMutableAttributedString *s) { [s setAttributes:@{@"k": @2} range:NSMakeRange(2, 3)]; });
    check(@"setNothing", ^(NSMutableAttributedString *s) { [s setAttributes:@{} range:NSMakeRange(2, 0)]; });
    check(@"add", ^(NSMutableAttributedString *s) { [s addAttribute:@"k" value:@3 range:NSMakeRange(0, 4)]; });
    check(@"remove", ^(NSMutableAttributedString *s) { [s removeAttribute:@"k" range:NSMakeRange(0, 4)]; });
    check(@"attributed", ^(NSMutableAttributedString *s) { [s replaceCharactersInRange:NSMakeRange(1, 2) withAttributedString:other]; });
    check(@"insert", ^(NSMutableAttributedString *s) { [s insertAttributedString:other atIndex:2]; });
    check(@"append", ^(NSMutableAttributedString *s) { [s appendAttributedString:other]; });
    check(@"delete", ^(NSMutableAttributedString *s) { [s deleteCharactersInRange:NSMakeRange(1, 2)]; });
    check(@"setAll", ^(NSMutableAttributedString *s) { [s setAttributedString:other]; });
    check(@"mutableString", ^(NSMutableAttributedString *s) { [s.mutableString appendString:@"zz"]; });
}

// private methods of attributed strings that text editing calls
@interface NSMutableAttributedString (PearPrivate)
- (id)_intentResolver;
- (BOOL)_mayRequireIntentResolution;
- (void)_markRequiringIntentResolution;
- (void)_markIntentsResolved;
- (BOOL)_willRequireIntentResolutionWhenContainingAttributes:(NSDictionary *)attributes;
- (void)addAttributesWeakly:(NSDictionary *)attributes range:(NSRange)range;
- (NSAttributedString *)attributedStringByWeaklyAddingAttributes:(NSDictionary *)attributes;
- (NSDictionary *)_identicalAttributesInRange:(NSRange)range;
- (id)_firstValueOfAttributeWithKey:(NSString *)key inRange:(NSRange)range;
- (BOOL)_attributesAreEqualToAttributesInAttributedString:(NSAttributedString *)other;
@end

static NSString *runs(NSAttributedString *a) {
    NSMutableString *out = [NSMutableString string];
    [a enumerateAttributesInRange:NSMakeRange(0, a.length) options:0 usingBlock:^(NSDictionary *d, NSRange r, BOOL *stop) {
        [out appendFormat:@"%@", [a.string substringWithRange:r]];
        for (NSString *k in [d.allKeys sortedArrayUsingSelector:@selector(compare:)])
            [out appendFormat:@" %@=%@", k, d[k]];
        [out appendString:@";"];
    }];
    return out;
}

static void attributedPrivate(void) {
    NSMutableAttributedString *a = [[NSClassFromString(@"NSConcreteMutableAttributedString") alloc] initWithString:@"hello"];
    [a addAttribute:@"k" value:@1 range:NSMakeRange(0, 2)];
    [a addAttribute:@"l" value:@2 range:NSMakeRange(0, 5)];
    BOOL before = [a _mayRequireIntentResolution];
    [a _markRequiringIntentResolution];
    BOOL marked = [a _mayRequireIntentResolution];
    [a _markIntentsResolved];
    line(@"intents", [NSString stringWithFormat:@"%d %d %d %d %d %d", [a _intentResolver] == nil, before, marked,
                      [a _mayRequireIntentResolution], [a _willRequireIntentResolutionWhenContainingAttributes:@{@"k": @1}],
                      [a _willRequireIntentResolutionWhenContainingAttributes:@{@"NSPresentationIntent": @1}]]);
    line(@"identical", [NSString stringWithFormat:@"%lu %lu %lu", (unsigned long)[a _identicalAttributesInRange:NSMakeRange(0, 2)].count,
                        (unsigned long)[a _identicalAttributesInRange:NSMakeRange(0, 5)].count,
                        (unsigned long)[a _identicalAttributesInRange:NSMakeRange(1, 0)].count]);
    line(@"first", [NSString stringWithFormat:@"%@ %@ %@", [a _firstValueOfAttributeWithKey:@"k" inRange:NSMakeRange(0, 5)],
                    [a _firstValueOfAttributeWithKey:@"k" inRange:NSMakeRange(2, 3)],
                    [a _firstValueOfAttributeWithKey:@"l" inRange:NSMakeRange(2, 3)]]);
    line(@"equal", [NSString stringWithFormat:@"%d %d", [a _attributesAreEqualToAttributesInAttributedString:a],
                    [a _attributesAreEqualToAttributesInAttributedString:[[NSAttributedString alloc] initWithString:@"hello"]]]);
    line(@"weaklyCopy", runs([a attributedStringByWeaklyAddingAttributes:@{@"k": @9, @"m": @3}]));
    [a addAttributesWeakly:@{@"k": @9, @"m": @3} range:NSMakeRange(1, 3)];
    line(@"weakly", runs(a));
}

// timers made with a target, a block and an invocation, fired by the run loop
@interface PearTimed : NSObject {
@public
    int fired;
}
- (void)fire:(NSTimer *)timer;
@end
@implementation PearTimed
- (void)fire:(NSTimer *)timer { fired++; }
@end

static void timers(void) {
    PearTimed *o = [PearTimed new];
    __block int blocks = 0;
    @try {
        NSTimer *scheduled = [NSTimer scheduledTimerWithTimeInterval:0.01 target:o selector:@selector(fire:) userInfo:@"i" repeats:NO];
        line(@"scheduled", [NSString stringWithFormat:@"%s %d %@ %g", object_getClassName(scheduled), scheduled.isValid,
                            scheduled.userInfo, scheduled.timeInterval]);
        NSTimer *later = [NSTimer timerWithTimeInterval:0.01 target:o selector:@selector(fire:) userInfo:nil repeats:NO];
        [[NSRunLoop currentRunLoop] addTimer:later forMode:NSDefaultRunLoopMode];
        [NSTimer scheduledTimerWithTimeInterval:0.01 repeats:NO block:^(NSTimer *t) { blocks++; }];
        line(@"nilTarget", [NSString stringWithFormat:@"%d", [NSTimer timerWithTimeInterval:1 target:nil selector:@selector(fire:)
                                                                                   userInfo:nil repeats:NO] != nil]);
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.2]];
        line(@"fired", [NSString stringWithFormat:@"%d %d %d", o->fired, blocks, scheduled.isValid]);
    } @catch (NSException *e) {
        line(@"raised", e.name);
    }
}

// extension discovery: an extension point nothing provides
@interface NSExtension : NSObject
+ (id)beginMatchingExtensionsWithAttributes:(NSDictionary *)attributes completion:(void (^)(NSArray *, NSError *))completion;
+ (void)endMatchingExtensions:(id)token;
+ (id)extensionWithIdentifier:(NSString *)identifier error:(NSError **)error;
@end

static void extensions(void) {
    dispatch_semaphore_t answered = dispatch_semaphore_create(0);
    id token = [NSExtension beginMatchingExtensionsWithAttributes:@{@"NSExtensionPointName": @"com.apple.pearos.none"}
                                                       completion:^(NSArray *found, NSError *error) {
        line(@"matched", [NSString stringWithFormat:@"%lu %@ %ld %d", (unsigned long)found.count, error.domain,
                                                    (long)error.code, [NSThread isMainThread]]);
        dispatch_semaphore_signal(answered);
    }];
    line(@"token", NSStringFromClass([token class]));
    dispatch_semaphore_wait(answered, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC));
    [NSExtension endMatchingExtensions:token];
    dispatch_semaphore_wait(answered, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC));
    NSError *error = nil;
    id found = [NSExtension extensionWithIdentifier:@"com.apple.pearos.none" error:&error];
    line(@"by-identifier", [NSString stringWithFormat:@"%@ %@", found, error]);
}

static void files(void) {
    id token = [[NSNotificationCenter defaultCenter] addObserverForName:@"PearDying" object:nil queue:nil
                                                            usingBlock:^(NSNotification *n) { dyingPosts++; }];
    for (int round = 0; round < 50; round++) {
        NSAutoreleasePool *pool = [NSAutoreleasePool new];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"PearDying" object:nil];
        [[PearDying new] release];
        [pool drain];
    }
    [[NSNotificationCenter defaultCenter] removeObserver:token];
    line(@"posted-dying", [NSString stringWithFormat:@"%d", dyingPosts]);
    for (NSString *p in @[ @"/", @"/tmp", @"/System/Applications", NSHomeDirectory(), @"/dev/null" ]) {
        id volume = nil, name = nil;
        NSURL *url = [NSURL fileURLWithPath:p];
        BOOL ok = [url getResourceValue:&volume forKey:NSURLVolumeURLKey error:nil];
        [url getResourceValue:&name forKey:NSURLVolumeNameKey error:nil];
        line(@"volume", [NSString stringWithFormat:@"%d %@ %@", ok, [volume absoluteString], name]);
    }
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *d = [NSTemporaryDirectory() stringByAppendingPathComponent:[NSString stringWithFormat:@"pear-fnd-%d", getpid()]];
    I("mkdir", [fm createDirectoryAtPath:[d stringByAppendingPathComponent:@"sub"] withIntermediateDirectories:YES attributes:nil error:NULL]);
    NSString *f = [d stringByAppendingPathComponent:@"a.txt"];
    I("write", [@"content" writeToFile:f atomically:YES encoding:NSUTF8StringEncoding error:NULL]);
    I("exists", [fm fileExistsAtPath:f]);
    BOOL dir = NO; [fm fileExistsAtPath:d isDirectory:&dir]; I("isDir", dir);
    S("read", [NSString stringWithContentsOfFile:f encoding:NSUTF8StringEncoding error:NULL]);
    S("contents", join([[fm contentsOfDirectoryAtPath:d error:NULL] sortedArrayUsingSelector:@selector(compare:)]));
    S("subpaths", join([[fm subpathsAtPath:d] sortedArrayUsingSelector:@selector(compare:)]));
    S("enumerator", join([[[fm enumeratorAtPath:d] allObjects] sortedArrayUsingSelector:@selector(compare:)]));
    NSDictionary *at = [fm attributesOfItemAtPath:f error:NULL];
    I("size", at.fileSize);
    S("type", at.fileType);
    I("copy", [fm copyItemAtPath:f toPath:[d stringByAppendingPathComponent:@"b"] error:NULL]);
    I("move", [fm moveItemAtPath:[d stringByAppendingPathComponent:@"b"] toPath:[d stringByAppendingPathComponent:@"c"] error:NULL]);
    I("link", [fm createSymbolicLinkAtPath:[d stringByAppendingPathComponent:@"l"] withDestinationPath:@"c" error:NULL]);
    S("linkDest", [fm destinationOfSymbolicLinkAtPath:[d stringByAppendingPathComponent:@"l"] error:NULL]);
    I("equal", [fm contentsEqualAtPath:f andPath:[d stringByAppendingPathComponent:@"c"]]);
    NSError *e = nil;
    I("missing", [fm removeItemAtPath:[d stringByAppendingPathComponent:@"none"] error:&e]);
    S("missingError", ([NSString stringWithFormat:@"%@ %ld", e.domain, (long)e.code]));
    NSFileHandle *h = [NSFileHandle fileHandleForReadingAtPath:f];
    [h seekToFileOffset:3];
    S("handle", [h readDataToEndOfFile]);
    [h closeFile];
    S("dataFile", [NSData dataWithContentsOfFile:f]);
    I("remove", [fm removeItemAtPath:d error:NULL]);
}

static void formatted(void) {
    NSMutableAttributedString *format = [[NSMutableAttributedString alloc] initWithString:@"Open %@ (%ld) now"];
    [format addAttribute:@"k" value:@"v" range:NSMakeRange(0, 7)];
    NSAttributedString *r = [[NSAttributedString alloc] initWithFormat:format options:0 locale:nil, @"file", (long)3];
    S("format.string", r.string);
    NSRange range;
    S("format.attribute", [r attribute:@"k" atIndex:0 longestEffectiveRange:&range inRange:NSMakeRange(0, r.length)]);
    I("format.range", range.length);
}

static void urls(void) {
    NSURLComponents *c = [NSURLComponents componentsWithString:@"https://u:p@host.example:81/a%20b?q=1&r=%26#f"];
    S("scheme", c.scheme); S("host", c.host); S("port", c.port); S("path", c.path); S("query", c.query);
    S("items", c.queryItems);
    S("itemClass", NSStringFromClass([[NSURLQueryItem queryItemWithName:@"a" value:nil] class]));
    S("itemAlone", [NSURLQueryItem queryItemWithName:@"a" value:nil]);
    S("itemsEncoded", c.percentEncodedQueryItems);
    c.queryItems = @[ [NSURLQueryItem queryItemWithName:@"n" value:@"v w&"] ];
    S("string", c.string);
    NSURL *u = [NSURL URLWithString:@"b/c.txt" relativeToURL:[NSURL URLWithString:@"http://h/a/"]];
    S("absolute", u.absoluteString);
    S("last", u.lastPathComponent);
    S("file", [NSURL fileURLWithPath:@"/tmp/x y"].absoluteString);
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:@"parity-resource.txt"];
    [@"12345" writeToFile:path atomically:NO encoding:NSUTF8StringEncoding error:NULL];
    NSURL *file = [NSURL fileURLWithPath:path], *none = [NSURL fileURLWithPath:@"/nowhere/at-all"];
    NSError *error = nil;
    I("reachable", [file checkResourceIsReachableAndReturnError:NULL]);
    I("unreachable", [none checkResourceIsReachableAndReturnError:&error]);
    I("unreachable.code", error.code);
    error = nil;
    [u checkResourceIsReachableAndReturnError:&error];
    I("unsupported.code", error.code);
    NSDictionary *values = [file resourceValuesForKeys:@[ NSURLNameKey, NSURLIsDirectoryKey, NSURLIsRegularFileKey, NSURLFileSizeKey,
        NSURLIsPackageKey, NSURLIsHiddenKey, NSURLTypeIdentifierKey, NSURLFileResourceTypeKey ] error:NULL];
    S("value.name", values[NSURLNameKey]);
    S("value.directory", [values[NSURLIsDirectoryKey] description]);
    S("value.regular", [values[NSURLIsRegularFileKey] description]);
    S("value.size", [values[NSURLFileSizeKey] description]);
    S("value.package", [values[NSURLIsPackageKey] description]);
    S("value.hidden", [values[NSURLIsHiddenKey] description]);
    S("value.type", values[NSURLTypeIdentifierKey]);
    S("value.kind", values[NSURLFileResourceTypeKey]);
    id value = @"unset";
    I("missing.value", [none getResourceValue:&value forKey:NSURLFileSizeKey error:&error]);
    I("missing.code", error.code);
    [[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
}

static void defaults(void) {
    NSString *suite = [NSString stringWithFormat:@"org.pearos.parity.%d", getpid()];
    NSUserDefaults *d = [[[NSUserDefaults alloc] initWithSuiteName:suite] autorelease];
    [d registerDefaults:@{ @"reg" : @"r", @"s" : @"registered" }];
    S("registered", [d objectForKey:@"reg"]);
    [d setObject:@"v" forKey:@"s"]; S("string", [d stringForKey:@"s"]);
    [d setInteger:12 forKey:@"i"]; I("integer", [d integerForKey:@"i"]); S("intString", [d stringForKey:@"i"]);
    [d setBool:YES forKey:@"b"]; I("bool", [d boolForKey:@"b"]);
    [d setObject:@"YES" forKey:@"bs"]; I("boolString", [d boolForKey:@"bs"]);
    [d setDouble:1.25 forKey:@"d"]; D("double", [d doubleForKey:@"d"]);
    [d setObject:@[ @"a" ] forKey:@"a"]; S("array", join([d arrayForKey:@"a"])); S("stringArray", join([d stringArrayForKey:@"a"]));
    S("wrongType", [d dictionaryForKey:@"a"]);
    [d setURL:[NSURL fileURLWithPath:@"/tmp/u"] forKey:@"u"]; S("url", [d URLForKey:@"u"].path); S("urlStored", [d objectForKey:@"u"]);
    S("kvc", [d valueForKey:@"s"]);
    [d removeObjectForKey:@"s"]; S("removed", [d objectForKey:@"s"]);
    // a non-property-list value aborts on macOS, so it is not tried here
    I("sync", [d synchronize]);
    S("persistent", [[d persistentDomainForName:suite] objectForKey:@"i"]);
    [d removePersistentDomainForName:suite];
    S("afterRemove", [d objectForKey:@"i"]);
}

static void concurrency(void) {
    NSOperationQueue *q = [[NSOperationQueue new] autorelease];
    q.maxConcurrentOperationCount = 1;
    NSMutableString *log = [NSMutableString string];
    NSBlockOperation *a = [NSBlockOperation blockOperationWithBlock:^{ [log appendString:@"a"]; }];
    NSBlockOperation *b = [NSBlockOperation blockOperationWithBlock:^{ [log appendString:@"b"]; }];
    [a addDependency:b];
    [q addOperations:@[ a, b ] waitUntilFinished:YES];
    S("dependency", log);
    I("finished", a.finished && b.finished);
    [q addOperationWithBlock:^{ [log appendString:@"c"]; }];
    [q waitUntilAllOperationsAreFinished];
    S("block", log);
    __block int n = 0;
    NSThread *t = [[[NSThread alloc] initWithBlock:^{ n = [NSThread isMainThread] ? 1 : 2; }] autorelease];
    [t start];
    while (!t.finished) usleep(1000);
    I("thread", n);
    I("main", [NSThread isMainThread]);
    NSThread.currentThread.threadDictionary[@"k"] = @1;
    S("threadDictionary", NSThread.currentThread.threadDictionary[@"k"]);
    NSLock *l = [[NSLock new] autorelease]; [l lock]; I("tryLock", [l tryLock]); [l unlock];
    NSRecursiveLock *r = [[NSRecursiveLock new] autorelease]; [r lock]; I("recursive", [r tryLock]); [r unlock]; [r unlock];
    __block int fired = 0;
    [NSTimer scheduledTimerWithTimeInterval:0.02 repeats:YES block:^(NSTimer *tm) { if (++fired == 3) [tm invalidate]; }];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.3]];
    I("timer", fired);
}

static void misc(void) {
    {
        NSProcessInfo *info = [NSProcessInfo processInfo];
        BOOL (*ask)(id, SEL) = (void *)[info methodForSelector:NSSelectorFromString(@"_isAutoQuittable")];
        NSMutableString *states = [NSMutableString string];
        [states appendFormat:@"%d", ask(info, NSSelectorFromString(@"_isAutoQuittable"))];
        [info performSelector:NSSelectorFromString(@"_enableAutomaticTerminationSupport")];
        [states appendFormat:@"%d", ask(info, NSSelectorFromString(@"_isAutoQuittable"))];
        [info disableAutomaticTermination:@"a"];
        [states appendFormat:@"%d", ask(info, NSSelectorFromString(@"_isAutoQuittable"))];
        [info enableAutomaticTermination:@"a"];
        [states appendFormat:@"%d", ask(info, NSSelectorFromString(@"_isAutoQuittable"))];
        line(@"autoquit", states);
    }
    NSScanner *s = [NSScanner scannerWithString:@"  12 apples, 3.5 0x1F end"];
    int i = 0; float f = 0; unsigned h = 0; NSString *w = nil;
    [s scanInt:&i]; [s scanUpToString:@"," intoString:&w]; [s scanString:@"," intoString:NULL]; [s scanFloat:&f]; [s scanHexInt:&h];
    S("scan", ([NSString stringWithFormat:@"%d %@ %g %u %d", i, w, f, h, s.atEnd]));
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"(\\d+)-(\\d+)" options:0 error:NULL];
    S("regex", [re stringByReplacingMatchesInString:@"10-20 and 3-4" options:0 range:NSMakeRange(0, 13) withTemplate:@"$2:$1"]);
    I("matches", [re numberOfMatchesInString:@"10-20 and 3-4" options:0 range:NSMakeRange(0, 13)]);
    NSUUID *u = [[[NSUUID alloc] initWithUUIDString:@"e621e1f8-c36c-495a-93fc-0c247a3e6e5f"] autorelease];
    S("uuid", u.UUIDString);
    S("charset", ([NSString stringWithFormat:@"%d%d%d", [[NSCharacterSet decimalDigitCharacterSet] characterIsMember:'4'],
                  [[NSCharacterSet letterCharacterSet] characterIsMember:'4'],
                  [[[NSCharacterSet whitespaceCharacterSet] invertedSet] characterIsMember:' ']]));
    S("locale", [[[[NSLocale alloc] initWithLocaleIdentifier:@"de_DE"] autorelease] objectForKey:NSLocaleDecimalSeparator]);
    S("localeName", [posix() localizedStringForLanguageCode:@"ro"]);
    I("processors", [NSProcessInfo processInfo].processorCount > 0);
    I("args", [NSProcessInfo processInfo].arguments.count);
    S("process", [NSProcessInfo processInfo].processName);
    S("env", [NSProcessInfo processInfo].environment[@"PEAR_PARITY"]);
    S("bundle", [NSBundle mainBundle].bundlePath.lastPathComponent);
    S("bundleId", [NSBundle mainBundle].bundleIdentifier);
    S("localizedMissing", [[NSBundle mainBundle] localizedStringForKey:@"Key" value:@"" table:nil]);
    S("system", [NSBundle bundleWithPath:@"/System/Library/CoreServices/Finder.app"].bundleIdentifier);
    S("classFromString", NSStringFromClass(NSClassFromString(@"NSMutableArray")));
    S("geometry", NSStringFromRect(NSIntersectionRect(NSMakeRect(0, 0, 10, 10), NSMakeRect(5, 5, 10, 10))));
    NSProgress *p = [NSProgress progressWithTotalUnitCount:4]; p.completedUnitCount = 1;
    D("progress", p.fractionCompleted);
    NSUndoManager *um = [[NSUndoManager new] autorelease];
    NSMutableArray *st = [NSMutableArray arrayWithObject:@1];
    um.groupsByEvent = NO;
    [um beginUndoGrouping]; [um registerUndoWithTarget:st selector:@selector(removeObject:) object:@1]; [um endUndoGrouping];
    I("canUndo", um.canUndo); [um undo]; I("undone", st.count);
    NSCache *cache = [[NSCache new] autorelease]; [cache setObject:@"v" forKey:@"k"]; S("cache", [cache objectForKey:@"k"]);
}

// what Foundation adds to CoreFoundation's classes
static void categories(void) {
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:
                      [NSString stringWithFormat:@"pear-fnd-cat%d", [NSProcessInfo processInfo].processIdentifier]];
    NSDictionary *d = @{@"a" : @[ @1, @"x" ], @"b" : @2.5};
    I("dictWrite", [d writeToFile:path atomically:YES]);
    S("dictFile", [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:NULL]);
    S("dictRead", [NSDictionary dictionaryWithContentsOfFile:path]);
    S("dictReadURL", [NSDictionary dictionaryWithContentsOfURL:[NSURL fileURLWithPath:path]]);
    S("dictInit", [[[NSDictionary alloc] initWithContentsOfFile:path] autorelease]);
    NSMutableDictionary *md = [NSMutableDictionary dictionaryWithContentsOfFile:path];
    md[@"c"] = @3;
    I("dictMutable", md.count);
    S("arrayFromDict", [NSArray arrayWithContentsOfFile:path]);
    I("arrayWrite", [@[ @"q", @7 ] writeToURL:[NSURL fileURLWithPath:path] atomically:NO]);
    S("arrayRead", [NSArray arrayWithContentsOfFile:path]);
    S("arrayInit", [[[NSMutableArray alloc] initWithContentsOfURL:[NSURL fileURLWithPath:path]] autorelease]);
    S("missing", [NSDictionary dictionaryWithContentsOfFile:@"/nonexistent/x"]);
    [[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
    NSNumber *n = @300.75;
    S("numberAccessors", ([NSString stringWithFormat:@"%d %d %d %u %lld %g %g %d", n.boolValue, n.charValue, n.shortValue,
                           n.unsignedIntValue, n.longLongValue, n.floatValue, n.doubleValue, n.intValue]));
    I("charsetCount", [(id)[NSCharacterSet characterSetWithCharactersInString:@"abca\U0001F600"] count]);
    I("charsetRange", [(id)[NSCharacterSet characterSetWithRange:NSMakeRange('0', 10)] count]);
    S("cstring", [[[NSString alloc] initWithCString:"abc"] autorelease]);
    S("cstringLength", [[[NSString alloc] initWithCString:"abcdef" length:3] autorelease]);
    S("null", [NSKeyedUnarchiver unarchiveObjectWithData:[NSKeyedArchiver archivedDataWithRootObject:@[ [NSNull null] ]]]);
}

// the orthography functions AppKit's spelling takes (not in the SDK)
static void orthography(void) {
    id (*scriptFor)(uint32_t) = dlsym(RTLD_DEFAULT, "NSOrthographyDominantScriptForFlags");
    id (*languageFor)(uint32_t) = dlsym(RTLD_DEFAULT, "NSOrthographyDominantLanguageForFlags");
    uint32_t (*flagsFor)(id, id) = dlsym(RTLD_DEFAULT, "NSOrthographyFlagsForDominantScriptAndLanguageMap");
    void (*indexes)(uint32_t, NSUInteger *, NSUInteger *, NSUInteger *, NSUInteger *, NSUInteger *, NSUInteger *) =
        dlsym(RTLD_DEFAULT, "NSOrthographyGetScriptAndOrthographyIndexesForFlags");
    NSUInteger (*scriptIndex)(const unichar *, NSUInteger, NSUInteger *) =
        dlsym(RTLD_DEFAULT, "NSOrthographyScriptIndexForCharacters");
    NSMutableString *scripts = [NSMutableString string];
    for (uint32_t i = 0; i < 32; i++)
        [scripts appendFormat:@"%@=%@ ", scriptFor(i << 27), languageFor(i << 27)];
    line(@"scripts", scripts);
    NSArray *maps = @[ @[ @"Latn", @{@"Latn" : @[ @"en" ]} ], @[ @"Latn", @{@"Latn" : @[ @"fr" ], @"Cyrl" : @[ @"ru" ]} ],
                       @[ @"Cyrl", @{@"Cyrl" : @[ @"uk" ]} ], @[ @"Arab", @{@"Arab" : @[ @"fa" ], @"Latn" : @[ @"de" ]} ],
                       @[ @"Deva", @{@"Deva" : @[ @"mr" ]} ], @[ @"Jpan", @{@"Jpan" : @[ @"ja" ], @"Latn" : @[ @"en" ]} ],
                       @[ @"Latn", @{@"Latn" : @[ @"en", @"de" ]} ], @[ @"Latn", @{@"Grek" : @[ @"el" ]} ],
                       @[ @"Latn", @{@"Grek" : @[ @"en" ]} ], @[ @"Latn", @{@"Grek" : @[ @"el" ], @"Hebr" : @[ @"he" ]} ],
                       @[ @"Hans", @{@"Hans" : @[ @"zh-Hans" ]} ], @[ @"Hans", @{@"Hans" : @[ @"en" ]} ],
                       @[ @"Zyyy", @{} ], @[ @"Latn", @{} ], @[ @"Cyrl", @{} ], @[ @"Xxxx", @{} ],
                       @[ @"Latn", @{@"Latn" : @[ @"xx" ]} ], @[ @"Latn", @{@"Latn" : @[ @"und" ]} ] ];
    for (NSArray *m in maps) {
        uint32_t flags = flagsFor(m[0], m[1]);
        NSUInteger v[6] = {99, 99, 99, 99, 99, 99};
        indexes(flags, v, v + 1, v + 2, v + 3, v + 4, v + 5);
        line(m[0], [NSString stringWithFormat:@"%x %lu %lu %lu %lu %lu %lu %@ %@", flags, v[0], v[1], v[2], v[3], v[4],
                                              v[5], scriptFor(flags), languageFor(flags)]);
    }
    unsigned long hash = 0;
    for (uint32_t c = 0; c < 0x10000; c++) {
        unichar u = (unichar)c;
        hash = hash * 31 + scriptIndex(&u, 1, NULL);
    }
    line(@"every character", @(hash));
    unichar texts[][4] = {{'a', 'b', ' ', '1'}, {'a', 0x431, 0x5d0, ' '}, {' ', '1', '.', 0x301}, {0xd840, 0xdc00, 'a', 'a'},
                          {0xd83d, 0xde00, 0xd840, ' '}};
    for (int i = 0; i < 5; i++) {
        NSUInteger counts[32] = {0}, dominant = scriptIndex(texts[i], 4, counts);
        NSMutableString *text = [NSMutableString stringWithFormat:@"%lu", dominant];
        for (int j = 0; j < 32; j++)
            if (counts[j])
                [text appendFormat:@" %d:%lu", j, counts[j]];
        line(@"text", text);
    }
    line(@"empty", @(scriptIndex(texts[0], 0, NULL)));
}

// NSXPCEncoder used without a connection: the bytes BaseBoard sends
static void xpccoder(void) {
    NSArray *values = @[ @"abc", @[ @1, @2 ], @{@"k" : @"v"}, [NSData dataWithBytes:"xyz" length:3], @3.5, @YES ];
    for (id value in @[ values, @[] ]) {
        id coder = [[NSClassFromString(@"NSXPCEncoder") alloc] init];
        [coder performSelector:NSSelectorFromString(@"beginEncoding")];
        NSUInteger i = 0;
        for (id v in value)
            [coder encodeObject:v forKey:[NSString stringWithFormat:@"key%lu", i++]];
        if (i) {
            [coder encodeBool:YES forKey:@"b"];
            [coder encodeInt64:1234567 forKey:@"q"];
            [coder encodeDouble:2.25 forKey:@"d"];
        }
        xpc_object_t root = (xpc_object_t)[coder performSelector:NSSelectorFromString(@"finishEncoding")];
        size_t length = 0;
        const uint8_t *bytes = xpc_dictionary_get_data(root, "root", &length);
        line(@"root", [NSData dataWithBytes:bytes length:length]);
        line(@"ool", @(xpc_dictionary_get_value(root, "ool") != NULL));
    }
}

// what AppKit saves and opens documents with: growth of mutable data, containers a bplist17 refers back to,
// coordinated access that the accessor ends itself, and the version store question
static void documents(void) {
    NSMutableData *data = [NSMutableData data];
    NSMutableArray *capacities = [NSMutableArray array];
    NSUInteger last = 0;
    uint8_t chunk[96] = {0};
    for (int i = 0; i < 24; i++) {
        [data appendBytes:chunk length:sizeof chunk];
        NSUInteger c = [[data valueForKey:@"capacity"] unsignedIntegerValue];
        if (c != last) [capacities addObject:@(c)];
        last = c;
    }
    line(@"data.capacities", join(capacities));

    NSURL *url = [NSURL fileURLWithPath:@"/tmp/pear-parity-document.txt"];
    [@"saved" writeToURL:url atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    NSFileCoordinator *coordinator = [[[NSFileCoordinator alloc] init] autorelease];
    __block void (^end)(void) = nil;
    __block NSString *text = nil;
    @autoreleasepool {
        void (*hold)(id, SEL, id, NSUInteger, id *, id) = (void *)objc_msgSend;
        hold(coordinator, sel_registerName("_coordinateReadingItemAtURL:options:error:byAccessor:"), url, 0, NULL,
                       ^(NSURL *at, void (^done)(void)) {
            end = [done copy];
            text = [[NSString alloc] initWithContentsOfURL:at encoding:NSUTF8StringEncoding error:NULL];
        });
        line(@"coordinate.read", text);
    }
    end();   // after the method returned and its pool drained, as AppKit does
    line(@"coordinate.ended", @"yes");

    BOOL (*versions)(id, SEL, id, id *, id *) = (void *)objc_msgSend;
    SEL permanent = sel_registerName("_permanentVersionStorageSupportedForURL:temporaryStorageIdentifier:error:");
    line(@"versions.supported", @(versions([NSFileVersion class], permanent, url, NULL, NULL)));

    NSUserDefaults *defaults = [[[NSUserDefaults alloc] init] autorelease];
    for (NSString *value in @[@"first", @"second"]) {
        [defaults setVolatileDomain:@{@"PearVolatile" : value} forName:@"pear.parity.volatile"];
        line(@"defaults.volatile", [defaults volatileDomainForName:@"pear.parity.volatile"][@"PearVolatile"]);
    }
    [defaults removeVolatileDomainForName:@"pear.parity.volatile"];

    // Finder: every volume on the physical disk of the startup volume
    id (*disks)(id, SEL, id, NSError **) = (void *)objc_msgSend;
    SEL matching = sel_registerName("_mountedVolumeURLsWithPhysicalDisksMatchingVolumeAtURL:error:");
    NSError *error = nil;
    NSArray *volumes = disks(NSFileManager.defaultManager, matching, [NSURL fileURLWithPath:@"/"], &error);
    line(@"volumes.samedisk", join([[volumes valueForKey:@"path"] sortedArrayUsingSelector:@selector(compare:)]));
    volumes = disks(NSFileManager.defaultManager, matching, [NSURL fileURLWithPath:@"/dev"], &error);
    line(@"volumes.devfs", [NSString stringWithFormat:@"%lu %@ %ld", (unsigned long)volumes.count, error.domain, (long)error.code]);
}

// private functions the system's frameworks import
extern NSString *_NSNewStringByAppendingStrings(NSZone *, NSString *, ...);
extern void _NSRequestConcreteObject(id, SEL);
extern NSError *_NSErrorWithFilePathErrnoVariantAndExtraUserInfo(NSInteger, id, BOOL, NSString *, NSDictionary *);
extern NSString *const NSImageURLAttributeName;

static void finderSymbols(void) {
    NSString *joined = _NSNewStringByAppendingStrings(NULL, @"a", @"b", @"", @"c", nil);
    line(@"finder.append", joined);
    line(@"finder.imageURL", NSImageURLAttributeName);
    @try {
        _NSRequestConcreteObject([[[NSObject alloc] init] autorelease], @selector(count));
    } @catch (NSException *e) {
        line(@"finder.abstract", [NSString stringWithFormat:@"%@ | %@", e.name, e.reason]);
    }
    int errors[] = {EPERM, ENOENT, EIO, EACCES, EEXIST, EISDIR, EFBIG, ENOSPC, EROFS, ENAMETOOLONG, EDQUOT};
    for (int i = 0; i < 11; i++) {
        for (int reading = 0; reading < 2; reading++) {
            NSError *e = _NSErrorWithFilePathErrnoVariantAndExtraUserInfo(errors[i], @"/p", reading, reading ? @"Copy" : nil, @{@"x": @1});
            line([NSString stringWithFormat:@"finder.errno.%d.%d", errors[i], reading],
                 [NSString stringWithFormat:@"%ld %@ %@", (long)e.code, join([e.userInfo.allKeys sortedArrayUsingSelector:@selector(compare:)]), e.userInfo[@"NSUserStringVariant"]]);
        }
    }
}

// the search path directories and the trash, which Finder asks for by number: 102 is the trash, 103 the home folder
static void searchPaths(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSSearchPathDirectory dirs[] = { NSApplicationDirectory, NSLibraryDirectory, NSCoreServiceDirectory, NSCachesDirectory,
                                     (NSSearchPathDirectory)100, (NSSearchPathDirectory)101, NSTrashDirectory, (NSSearchPathDirectory)103 };
    NSUInteger masks[] = { 1, 2, 8, 0xffff, 0x10000 };
    for (unsigned d = 0; d < sizeof dirs / sizeof *dirs; d++) {
        for (unsigned m = 0; m < sizeof masks / sizeof *masks; m++) {
            NSString *name = [NSString stringWithFormat:@"paths.%lu.%lx", (unsigned long)dirs[d], (unsigned long)masks[m]];
            line(name, [NSSearchPathForDirectoriesInDomains(dirs[d], masks[m], YES) componentsJoinedByString:@"|"]);
        }
    }
    for (NSString *p in @[ @"/", @"/Applications", NSHomeDirectory(), @"/nonexistent/x" ]) {
        NSError *e = nil;
        NSURL *u = [fm URLForDirectory:NSTrashDirectory inDomain:NSUserDomainMask appropriateForURL:[NSURL fileURLWithPath:p]
                                create:NO error:&e];
        line([@"trash for " stringByAppendingString:[p isEqual:NSHomeDirectory()] ? @"home" : p],
             u ? u.path : [NSString stringWithFormat:@"%@ %ld", e.domain, (long)e.code]);
    }
}

// what AppKit and Terminal need of an unarchiver and of an observed URL
@interface NSKeyedUnarchiver (ParityIdentifier)
- (unsigned int)_currentUniqueIdentifier;
@end

@interface ParityDidDecode : NSObject <NSKeyedUnarchiverDelegate>
@property (retain) NSMutableArray *seen;
@end
@implementation ParityDidDecode
- (id)unarchiver:(NSKeyedUnarchiver *)u didDecodeObject:(id)o {
    [self.seen addObject:[NSString stringWithFormat:@"%u", [u _currentUniqueIdentifier]]];
    return o;
}
@end

@interface ParityURLWatcher : NSObject
@property (retain) NSURL *url;
@end
@implementation ParityURLWatcher
- (void)observeValueForKeyPath:(NSString *)k ofObject:(id)o change:(NSDictionary *)c context:(void *)x {}
@end

static void observed(void) {
    NSData *d = [NSKeyedArchiver archivedDataWithRootObject:@[ [NSMutableArray arrayWithObject:@1], @{ @"k" : @2 } ]
                                      requiringSecureCoding:NO error:NULL];
    ParityDidDecode *watch = [[ParityDidDecode alloc] init];
    watch.seen = [NSMutableArray array];
    NSKeyedUnarchiver *u = [[NSKeyedUnarchiver alloc] initForReadingFromData:d error:NULL];
    u.requiresSecureCoding = NO;
    u.delegate = watch;
    [u decodeObjectForKey:NSKeyedArchiveRootObjectKey];
    line(@"identifiers", [watch.seen componentsJoinedByString:@" "]);

    ParityURLWatcher *w = [[ParityURLWatcher alloc] init];
    w.url = [NSURL URLWithString:@"file://host/tmp/a"];
    [w addObserver:w forKeyPath:@"url.host" options:0 context:NULL];
    line(@"observed url.host", w.url.host);
    line(@"observed url.absolute", w.url.absoluteURL.absoluteString);
    w.url = [NSURL URLWithString:@"file://other/tmp/b"];
    line(@"changed url.host", w.url.host);
    [w removeObserver:w forKeyPath:@"url.host"];
    line(@"removed", @"yes");

    NSNumberFormatter *attr = [[NSNumberFormatter alloc] init];
    attr.textAttributesForNegativeValues = @{ @"a" : @1 };
    id values[] = { @1, @-1, @0, [NSDate date], @"x", [NSDateComponents new], nil };
    NSArray *fs = @[ [NSByteCountFormatter new], [NSNumberFormatter new], attr, [NSDateFormatter new],
                     [NSDateComponentsFormatter new], [NSMeasurementFormatter new] ];
    for (NSFormatter *f in fs) {
        SEL s = sel_registerName("_mayDecorateAttributedStringForObjectValue:");
        BOOL (*send)(id, SEL, id) = (void *)[f methodForSelector:s];
        NSMutableString *r = [NSMutableString string];
        for (int i = 0; i < 7; i++) [r appendFormat:@"%d", send(f, s, values[i])];
        line(NSStringFromClass([f class]), r);
    }
}

// where the classes of this process come from, so that a run that silently used Apple's is noticed
static void origin(void) {
    Dl_info di;
    Class c = NSClassFromString(@"NSFileManager");
    dladdr((void *)[c instanceMethodForSelector:@selector(contentsOfDirectoryAtPath:error:)], &di);
    fprintf(stderr, "foundation %s\n", di.dli_fname);
}

static NSString *md(NSString *s, NSAttributedStringMarkdownParsingOptions *o) {
    NSError *e = nil;
    NSAttributedString *a = [[[NSAttributedString alloc] initWithMarkdownString:s options:o baseURL:nil error:&e] autorelease];
    return a ? [NSString stringWithFormat:@"%s %@", class_getName(a.class), a] : [NSString stringWithFormat:@"error %@ %ld", e.domain, (long)e.code];
}
static void dump(NSString *source, NSInteger syntax, BOOL extended, BOOL positions) {
    static int count;
    NSAttributedStringMarkdownParsingOptions *o = [[NSAttributedStringMarkdownParsingOptions new] autorelease];
    o.interpretedSyntax = syntax;
    o.allowsExtendedAttributes = extended;
    o.appliesSourcePositionAttributes = positions;
    NSError *e = nil;
    NSAttributedString *a = [[[NSAttributedString alloc] initWithMarkdownString:source options:o baseURL:[NSURL URLWithString:@"https://h.example/d/"] error:&e] autorelease];
    NSMutableString *out = [NSMutableString stringWithFormat:@"[%@] %ld%d%d", source, (long)syntax, extended, positions];
    if (!a) {
        [out appendFormat:@" error %@ %ld", e.domain, (long)e.code];
    } else {
        [out appendFormat:@" %s", class_getName(a.class)];
        [a enumerateAttributesInRange:NSMakeRange(0, a.length) options:0 usingBlock:^(NSDictionary *d, NSRange r, BOOL *stop) {
            [out appendFormat:@" ; '%@'", [a.string substringWithRange:r]];
            for (NSString *k in [d.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
                id v = [d objectForKey:k];
                if ([v isKindOfClass:[NSMorphology class]]) {
                    v = [NSString stringWithFormat:@"morphology %ld %ld", (long)[v number], (long)[v partOfSpeech]];
                }
                [out appendFormat:@" %@=%@", k, v];
            }
        }];
    }
    line([NSString stringWithFormat:@"%03d", count++], [[out stringByReplacingOccurrencesOfString:@"\r" withString:@"\\r"] stringByReplacingOccurrencesOfString:@"\n" withString:@"\\n"]);
}

static void markdown(void) {
    @autoreleasepool {
        NSArray *c = @[@"", @"plain", @"a *b* **c** ***d*** ~~e~~ `f` g", @"[link](rel/x \"T\") and <https://a.example> www.b.example ![img alt](i.png \"t\")",
          @"# H1\n\n## H2 *x*\n\npara one\ncontinued\n\npara two  \nhard\\\nbreak", @"- a\n- b\n  - c\n\n3. d\n4) e", @"> q\n> > r\n\n---\n\n```swift x\nlet a = 1\n```\n\n    ind\n",
          @"|h1|h2|h3|\n|:--|:-:|--:|\n|a|*b*|c|\n|d||f|\n", @"a <br> <b>x</b>\n\n<div>\nblock\n</div>\n", @"- [ ] task\n- [x] done\n\n- loose\n\n- list", @"line  \nnext\nsoft &amp; \\* ent",
          @"^[text](rainbow: 'extreme', n: 2)", @"^[they](inflect: true) ^[x](languageIdentifier: 'fr')", @"^[a](", @"[unclosed](", @"term[^1]\n\n[^1]: foot\n", @"1. one\n\n   more\n\n2. two", @"**bold _both_** *a **b** c*", @"![](e.png)x", @"[**b** c](u)"];
        for (NSString *s in c) { dump(s, 0, NO, NO); }
        for (NSString *s in @[c[2], c[4], c[5], c[6], c[7], c[8], c[10]]) { dump(s, 1, NO, NO); dump(s, 2, NO, NO); }
        dump(c[11], 0, YES, NO); dump(c[12], 0, YES, NO); dump(c[13], 0, YES, NO); dump(c[12], 2, YES, NO);
        dump(c[4], 0, NO, YES); dump(c[5], 0, NO, YES); dump(c[7], 0, NO, YES); dump(c[2], 2, NO, YES); dump(@"é *ü👋* z\n\n- **y**", 0, NO, YES);
        for (NSString *s in @[@"[**b** c](u)", @"*a [b](u) d*", @"**[b](u)**", @"[`c` d *e*](u)", @"~~[x](u) `y`~~", @"![*a* b](i.png)", @"[![i](i.png)](u)", @"<a@b.example> c@d.example http://e.example/x.", @"a~b~ ~c~", @"Setext\n===\n\n0. z\n1. y", @"- > q\n\n      code\n- \n- x", @"```  \nx\n```\n\n```\n```", @"*a\nb* <em>c *d*</em>", @"[e]()", @"[a\nb](<u v>)", @"|a|\n|-|\n\n|`x`|y|\n|-|-|", @"  lead  \n\n\ntrail  ", @"a\n\n\nb", @"^[a *b*](inflect: true)", @"^[x](morphology: {number: 'one', partOfSpeech: 'noun'}, inflectionRule: 'automatic')", @"^[x](alternateDescription: 'alt', link: 'u', inlinePresentationIntent: 2, imageURL: 'i')", @"^[x](unknown: {a: [1, 'b', null, true]})", @"^[x](a: 1, a: 2)", @"^[x](nope)", @"^[x]()"]) {
            dump(s, 0, NO, NO);
        }
        for (NSString *s in @[@"  lead  *a*\nsoft\n\n\ntrail  ", @"# a\n- b", @"a  \nb\\\nc", @"^[x](a: 1)"]) { dump(s, 1, NO, NO); dump(s, 2, NO, NO); }
        dump(@"^[x](morphology: {number: 'one', partOfSpeech: 'noun'}, inflectionRule: 'automatic')", 0, YES, NO);
        dump(@"^[x](alternateDescription: 'alt', link: 'u', inlinePresentationIntent: 2)", 0, YES, NO);
        dump(@"^[x](unknown: {a: [1, 'b', null, true]}, z: 1.5)", 0, YES, NO);
        dump(@"^[x](nope) ^[y](a: 1,)", 0, YES, NO);
        dump(@"a &nbsp; [l](u)\n<!-- c -->\n", 0, NO, YES);
        dump(@"```\nx\ny\n```\n<div>\n\n> a\nb\n\n[l *m*](u) ![n](i)", 0, NO, YES);
        for (NSString *s in @[@"* a\n+ b", @"- \n", @"```\n```", @"<!-- c -->", @"> - a\n\n> b", @"| a | b |\n|--|--|\n| `c` | [d](e) |\n\ntail", @"# [h](u) *i*", @"- ```\n  k\n  ```\n- <div>", @"![i](a%20b.png) [u](é.html)", @"x\\\ny", @"a\r\nb\r\n\r\nc", @"1\\. not"]) {
            dump(s, 0, NO, NO);
        }
        dump(@"^[x](imageURL: 'i', link: 'l') ^[y](presentationIntent: 1)", 0, YES, NO);
        dump(@"^[x](nope) tail", 0, YES, NO);
        NSAttributedStringMarkdownParsingOptions *o = [NSAttributedStringMarkdownParsingOptions new];
        line(@"defaults", [NSString stringWithFormat:@"%d %ld %ld %@ %d", o.allowsExtendedAttributes, (long)o.interpretedSyntax, (long)o.failurePolicy, o.languageCode, o.appliesSourcePositionAttributes]);
        o.languageCode = @"de";
        S("language", md(@"x *y*", o));
        o.languageCode = nil;
        o.allowsExtendedAttributes = YES;
        o.failurePolicy = NSAttributedStringMarkdownParsingFailureReturnPartiallyParsedIfPossible;
        S("partial", [md(@"a ^[x](nope) tail\n\nnext", o) componentsSeparatedByString:@"{"].firstObject);
        unsigned char bad[] = {'a', 0xff, 'b'};
        NSError *e = nil;
        NSAttributedString *a = [[[NSAttributedString alloc] initWithMarkdown:[NSData dataWithBytes:bad length:3] options:nil baseURL:nil error:&e] autorelease];
        line(@"badUTF8", [NSString stringWithFormat:@"%@ %@ %ld", a, e.domain, (long)e.code]);
        S("noBase", md(@"[l](x y) [m](rel)\n# h", nil));
    }
}

@interface PearWatcher : NSObject
@end
@implementation PearWatcher
- (void)observeValueForKeyPath:(NSString *)k ofObject:(id)o change:(NSDictionary *)c context:(void *)x {}
@end
@interface PearWatched : NSObject
@property int v;
@end
@implementation PearWatched
@end
@interface PearOwnInfo : NSObject {
    void *info;
}
@property int v;
@end
@implementation PearOwnInfo
- (void *)observationInfo { return info; }
- (void)setObservationInfo:(void *)i { info = i; }
@end
@interface NSFormatter (PearParity)
- (long long)_cacheGenerationCount;
@end

// what is written to stderr while an observed object goes away
static NSString *endObserved(id o, NSString *key) {
    PearWatcher *w = [[PearWatcher new] autorelease];
    [o addObserver:w forKeyPath:key options:0 context:0];
    char path[] = "/tmp/pear-fnd-kvo.XXXXXX";
    int file = mkstemp(path), saved = dup(2);
    dup2(file, 2);
    NSString *raised = @"";
    @try { [o release]; } @catch (NSException *e) { raised = e.name; }
    dup2(saved, 2);
    close(saved);
    close(file);
    NSString *written = [NSString stringWithContentsOfFile:[NSString stringWithUTF8String:path] encoding:NSUTF8StringEncoding error:NULL];
    unlink(path);
    return [NSString stringWithFormat:@"%@ warned %d", raised, [written rangeOfString:@"deallocated"].length != 0];
}

static void leftovers(void) {
    @autoreleasepool {
        NSString *lproj = [NSTemporaryDirectory() stringByAppendingPathComponent:@"pear-fnd-sd.bundle/Contents/Resources/en.lproj"];
        [[NSFileManager defaultManager] createDirectoryAtPath:lproj withIntermediateDirectories:YES attributes:nil error:NULL];
        NSDictionary *count = @{@"NSStringFormatSpecTypeKey" : @"NSStringPluralRuleType", @"NSStringFormatValueTypeKey" : @"d", @"zero" : @"nothing for %2$@", @"one" : @"%2$@, %1$d new item", @"other" : @"%2$@, %1$d new items"};
        NSDictionary *files = @{@"NSStringFormatSpecTypeKey" : @"NSStringPluralRuleType", @"NSStringFormatValueTypeKey" : @"ld", @"one" : @"%ld file", @"other" : @"%ld files"};
        [@{@"n" : @{@"NSStringLocalizedFormatKey" : @"%#@COUNT@", @"COUNT" : count},
           @"two" : @{@"NSStringLocalizedFormatKey" : @"%@: %#@files@ in %#@files@", @"files" : files},
           @"device" : @{@"NSStringDeviceSpecificRuleType" : @{@"mac" : @"on a Mac", @"other" : @"elsewhere"}}}
            writeToFile:[lproj stringByAppendingPathComponent:@"T.stringsdict"] atomically:YES];
        NSBundle *table = [NSBundle bundleWithPath:[lproj stringByAppendingPathComponent:@"../../.."].stringByStandardizingPath];
        NSString *entry = [table localizedStringForKey:@"n" value:nil table:@"T"];
        S("pluralFormat", entry);
        for (int n = 0; n < 3; n++) {
            line([NSString stringWithFormat:@"plural%d", n], [NSString localizedStringWithFormat:entry, n, @"a"]);
        }
        S("pluralCopy", [NSString stringWithFormat:[[entry copy] autorelease], 5, @"b"]);
        S("pluralTwo", ([NSString localizedStringWithFormat:[table localizedStringForKey:@"two" value:nil table:@"T"], @"x", 1L, 7L]));
        S("device", [table localizedStringForKey:@"device" value:nil table:@"T"]);
        id kinds[] = {@{@"a" : @1}, @{@"a" : @1, @"b" : @2}, @[ @1 ], @[ @1, @2 ], [NSSet setWithObjects:@1, @2, nil]};
        Class mutable[] = {[NSMutableDictionary class], [NSMutableDictionary class], [NSMutableArray class], [NSMutableArray class], [NSMutableSet class]};
        for (int i = 0; i < 5; i++) {
            line([NSString stringWithFormat:@"kind%d", i], [NSString stringWithFormat:@"%d %d", [kinds[i] isKindOfClass:mutable[i]], [[[kinds[i] mutableCopy] autorelease] isKindOfClass:mutable[i]]]);
        }
        NSByteCountFormatter *bytes = [[NSByteCountFormatter new] autorelease];
        for (int i = 0; i < 2; i++) {
            NSData *data = [NSKeyedArchiver archivedDataWithRootObject:bytes requiringSecureCoding:NO error:NULL];
            NSByteCountFormatter *back = [NSKeyedUnarchiver unarchiveObjectWithData:data];
            line([NSString stringWithFormat:@"byteArchive%d", i], [NSString stringWithFormat:@"%@ %lu %ld %d%d%d%d%d%d %ld", [back stringFromByteCount:1234567],
                (unsigned long)back.allowedUnits, (long)back.countStyle, back.allowsNonnumericFormatting, back.includesUnit, back.includesCount,
                back.includesActualByteCount, back.isAdaptive, back.zeroPadsFractionDigits, (long)back.formattingContext]);
            bytes.allowedUnits = 4;
            bytes.countStyle = 2;
            bytes.allowsNonnumericFormatting = NO;
            bytes.includesActualByteCount = YES;
            bytes.zeroPadsFractionDigits = YES;
            bytes.adaptive = NO;
            bytes.formattingContext = 4;
        }
        S("observedEnd", endObserved([PearWatched new], @"v"));
        S("observedDefaults", endObserved([[NSUserDefaults alloc] initWithSuiteName:@"pear.fnd.kvo"], @"k"));
        S("observedOwnInfo", endObserved([PearOwnInfo new], @"v"));
        for (NSString *name in [NSArray arrayWithObjects:@"NSNumberFormatter", @"NSDateFormatter", @"NSByteCountFormatter", @"NSFormatter", nil]) {
            id f = [[NSClassFromString(name) new] autorelease];
            long long a = [f _cacheGenerationCount];
            if ([name isEqualToString:@"NSNumberFormatter"]) {
                [f setMaximumFractionDigits:2];
            } else if ([name isEqualToString:@"NSDateFormatter"]) {
                [f setDateStyle:2];
            }
            line(name, [NSString stringWithFormat:@"%d %d %d", a > 0, a == -1, [f _cacheGenerationCount] != a]);
        }
        for (NSUInteger directory = 100; directory <= 101; directory++) {
            for (NSUInteger domain = 1; domain <= 8; domain <<= 1) {
                NSURL *u = [[NSFileManager defaultManager] URLForDirectory:directory inDomain:domain appropriateForURL:nil create:NO error:NULL];
                line([NSString stringWithFormat:@"directory%lu.%lu", (unsigned long)directory, (unsigned long)domain], u.path);
            }
        }
    }
}

// --- the log handler of programs that show their own console, constants programs import -----------------
extern void _NSSetLogCStringFunction(void (*)(const char *, unsigned, BOOL));
static void logHandler(const char *message, unsigned length, BOOL withSyslogBanner) {
    line(@"nslog", [NSString stringWithFormat:@"[%s] %u %d", message, length, withSyslogBanner]);
}
static void logging(void) {
    _NSSetLogCStringFunction(logHandler);
    NSLog(@"hi %d %@", 5, @"é\n");
    NSLog(@"x");
    _NSSetLogCStringFunction(NULL);
    S("added", NSMetadataQueryUpdateAddedItemsKey);
    S("changed", NSMetadataQueryUpdateChangedItemsKey);
    S("removed", NSMetadataQueryUpdateRemovedItemsKey);
    S("sandbox", NSItemProviderOptionsIssueSandboxExtensionKey);
}

// --- methods by use (measure: selectors programs send to classes they import) ------------------------
static void methodsByUse(void) {
    // NSString's pre-10.9 escapes
    S("removeEscapes", [@"a%20b%C3%A9%2F%zz" stringByRemovingPercentEncoding]);
    S("removePercentEscapes", [(id)@"a%20b%C3%A9%2F" stringByRemovingPercentEscapes]);
    S("removePercentEscapesBad", [(id)@"a%zz" stringByRemovingPercentEscapes]);
    S("addPercentEscapes", [(id)@"a b%é#[]?&=/:<>\"{}|\\^`~" stringByAddingPercentEscapes]);
    // sort descriptors and index paths
    id d = [(id)[NSSortDescriptor alloc] initWithKey:@"length"];
    S("sortKey", ([NSString stringWithFormat:@"%@ %d %@", [d key], [d ascending], NSStringFromSelector([d selector])]));
    id ip = [(id)[NSIndexPath class] performSelector:@selector(indexPath)];
    I("indexPathLength", [ip length]);
    // pointer array
    NSPointerArray *pa = [NSPointerArray strongObjectsPointerArray];
    [pa addPointer:@"a"]; [pa addPointer:NULL]; [pa addPointer:@"c"];
    NSMutableArray *seen = [NSMutableArray array];
    for (id o in (id)pa) [seen addObject:o ?: @"nil"];
    S("pointerEnumeration", join(seen));
    NSPointerArray *many = [NSPointerArray strongObjectsPointerArray];
    for (int i = 0; i < 100; i++) [many addPointer:@(i)];
    long sum = 0;
    for (id o in (id)many) sum += [o integerValue];
    I("pointerSum", sum);
    // map and hash tables
    NSMapTable *mt = [NSMapTable strongToStrongObjectsMapTable];
    [mt setObject:@1 forKey:@"k"];
    S("mapKeys", join([(id)mt allKeys]));
    S("mapValues", join([(id)mt allValues]));
    NSMapTable *copy = [(id)mt mutableCopy];
    [copy setObject:@2 forKey:@"l"];
    I("mapCopy", mt.count * 10 + copy.count);
    [(id)copy removeAllItems];
    I("mapRemoveAll", copy.count);
    NSHashTable *ht = [NSHashTable hashTableWithOptions:NSPointerFunctionsStrongMemory];
    [ht addObject:@"x"]; [ht addObject:@"y"];
    NSHashTable *hc = [(id)ht mutableCopy];
    [(id)hc removeItem:@"x"];
    I("hashCopy", ht.count * 10 + hc.count);
    [(id)hc removeAllItems];
    I("hashRemoveAll", hc.count);
    S("redactedNumber", [(id)@42 redactedDescription]);
    S("redactedDouble", [(id)@1.5 redactedDescription]);
    S("redactedError", [(id)[NSError errorWithDomain:@"d" code:3 userInfo:@{NSLocalizedDescriptionKey: @"secret", @"k": @"v", NSUnderlyingErrorKey: [NSError errorWithDomain:@"u" code:4 userInfo:nil]}] redactedDescription]);
    I("translated", [(id)[NSProcessInfo processInfo] isTranslated]);
    NSProcessInfo *pi = [NSProcessInfo processInfo];
    NSArray *arguments = pi.arguments;
    [(id)pi setArguments:@[@"one", @"two"]];
    S("setArguments", join(pi.arguments));
    [(id)pi setArguments:arguments];
    NSScanner *sc = [NSScanner scannerWithString:@"12 34"];
    [sc setCaseSensitive:YES];
    int v = 0;
    [sc scanInt:&v];
    NSScanner *sc2 = [[sc copy] autorelease];
    [sc2 scanInt:&v];
    S("scannerCopy", ([NSString stringWithFormat:@"%@ %lu %lu %d %d", sc2.string, (unsigned long)sc.scanLocation, (unsigned long)sc2.scanLocation, sc2.caseSensitive, v]));
    I("currentOperationOutside", [NSOperationQueue currentQueue] != nil && [(id)[NSOperation class] performSelector:@selector(currentOperation)] == nil);
    __block int inside = 0;
    NSBlockOperation *op = [[[NSBlockOperation alloc] init] autorelease];
    [op addExecutionBlock:^{ inside = [(id)[NSOperation class] performSelector:@selector(currentOperation)] == op; }];
    NSOperationQueue *q = [[[NSOperationQueue alloc] init] autorelease];
    [q addOperation:op];
    [q waitUntilAllOperationsAreFinished];
    I("currentOperationInside", inside);
    NSBlockOperation *never = [NSBlockOperation blockOperationWithBlock:^{}];
    NSDate *waited = [NSDate date];
    [(id)never waitUntilFinishedOrTimeout:0.2];
    I("waitedTimeout", -waited.timeIntervalSinceNow >= 0.19);
    I("waitTimeout", [(id)never respondsToSelector:@selector(waitUntilFinishedOrTimeout:)]);
    NSBackgroundActivityScheduler *bg = [[[NSBackgroundActivityScheduler alloc] initWithIdentifier:@"org.pearos.parity"] autorelease];
    D("delayDefault", [[(id)bg valueForKey:@"delay"] doubleValue]);
    [(id)bg setValue:@7.5 forKey:@"delay"];
    D("delay", [[(id)bg valueForKey:@"delay"] doubleValue]);
    I("preregistered", [(id)bg isPreregistered]);
    [(id)bg setPreregistered:YES];
    I("preregisteredSet", [(id)bg isPreregistered]);
    NSUserActivity *ua = [[[NSUserActivity alloc] initWithActivityType:@"org.pearos.a"] autorelease];
    S("contentType", [(id)ua contentType]);
    [(id)ua setContentType:@"public.text"];
    S("contentTypeSet", [(id)ua contentType]);
    S("contentAttributeSet", [(id)ua contentAttributeSet]);
    // bundles, threads, file handles
    S("versionNumber", [[[NSBundle bundleForClass:[NSString class]] valueForKey:@"versionNumber"] description]);
    S("archNumber", [[[NSBundle mainBundle] valueForKey:@"_preferredExecutableArchitecture"] description]);
    I("threadRunLoop", [(id)[NSThread currentThread] runLoop] == [NSRunLoop currentRunLoop]);
    NSFileHandle *fh = [(id)[NSFileHandle alloc] initWithFileDescriptor:dup(1)];
    I("handle", fh.fileDescriptor > 2);
    [fh closeFile];
    // XML
    NSXMLElement *el = [NSXMLElement elementWithName:@"a" stringValue:@"b"];
    S("xmlData", [[[NSString alloc] initWithData:[(id)el XMLData] encoding:NSUTF8StringEncoding] autorelease]);
    // listeners and connections
    NSXPCListener *l = [NSXPCListener anonymousListener];
    S("serviceName", [(id)l serviceName]);
    I("interfaceVersion", [(id)[NSXPCInterface interfaceWithProtocol:@protocol(NSCopying)] version]);
    NSXPCListener *named = [(id)[NSXPCListener alloc] initWithServiceName:@"org.pearos.parity.service"];
    S("initWithServiceName", [(id)named serviceName]);
    NSXPCConnection *c = [(id)[NSXPCConnection alloc] initWithEndpoint:l.endpoint];
    I("initWithEndpoint", c != nil && c.serviceName == nil);
    [c invalidate];
    [(id)[NSXPCConnection class] beginTransaction];
    [(id)[NSXPCConnection class] endTransaction];
    I("transaction", 1);
    // coding of what item providers and friends can be asked
    I("itemProviderSecure", [[NSItemProvider class] conformsToProtocol:@protocol(NSSecureCoding)] * 10 + [[NSItemProvider class] conformsToProtocol:@protocol(NSCoding)]);
    I("fileWrapperSecure", [[NSFileWrapper class] conformsToProtocol:@protocol(NSSecureCoding)]);
    I("textResultSecure", [[NSTextCheckingResult class] conformsToProtocol:@protocol(NSSecureCoding)]);
    I("descriptorSecure", [[NSAppleEventDescriptor class] conformsToProtocol:@protocol(NSSecureCoding)]);
    I("extensionItemSecure", [[NSExtensionItem class] conformsToProtocol:@protocol(NSSecureCoding)]);
    I("personFormatterSecure", [(id)[NSPersonNameComponentsFormatter class] respondsToSelector:@selector(supportsSecureCoding)] && [(id)[NSPersonNameComponentsFormatter class] supportsSecureCoding]);
    NSItemProvider *ip2 = [[[NSItemProvider alloc] init] autorelease];
    [(id)ip2 setUserInfo:@{@"a": @1}];
    S("providerUserInfo", [[(id)ip2 userInfo] description]);
    S("stringTypes", join([(id)@"s" writableTypeIdentifiersForItemProvider]));
}

int main(int argc, char **argv) {
    static const struct { const char *name; void (*run)(void); } sections[] = {
        {"strings", strings}, {"paths", paths}, {"numbers", numbers}, {"collections", collections}, {"errors", errors},
        {"attributed", attributed}, {"notifications", notifications}, {"kvc", kvc}, {"dates", dates},
        {"formatters", formatters}, {"predicates", predicates}, {"serialization", serialization}, {"files", files}, {"extensions", extensions}, {"connections", connections}, {"delegates", delegates}, {"keyevents", keyevents}, {"orthographies", orthographies}, {"textresults", textresults}, {"editing", editing}, {"timers", timers}, {"attributedPrivate", attributedPrivate},
        {"urls", urls}, {"formatted", formatted}, {"defaults", defaults}, {"concurrency", concurrency}, {"misc", misc},
        {"categories", categories}, {"finderSymbols", finderSymbols}, {"orthography", orthography}, {"xpccoder", xpccoder}, {"documents", documents}, {"searchPaths", searchPaths}, {"observed", observed}, {"markdown", markdown}, {"leftovers", leftovers}, {"methodsByUse", methodsByUse}, {"logging", logging},
    };
    for (unsigned i = 0; i < sizeof sections / sizeof *sections; i++) {
        if (argc < 2) {
            puts(sections[i].name);
        } else if (!strcmp(argv[1], sections[i].name)) {
            section = sections[i].name;
            @autoreleasepool {
                origin();
                sections[i].run();
                line(@"done", @"yes");
            }
        }
    }
    return 0;
}
