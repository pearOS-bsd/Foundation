/* NSIndexSet.m -- see NSIndexSet.h.  Copyright (c) pearOS contributors. BSD-2-Clause. */
#import "NSIndexSet.h"
#include <stdlib.h>
#include <string.h>

static inline NSUInteger rEnd(NSRange r) { return r.location + r.length; }

/* index of the first stored range whose end is > value (n if none) */
static NSUInteger pfFirstEndingAfter(const NSRange *r, NSUInteger n, NSUInteger value) {
    NSUInteger lo = 0, hi = n;
    while (lo < hi) {
        NSUInteger mid = lo + (hi - lo) / 2;
        if (rEnd(r[mid]) > value) hi = mid; else lo = mid + 1;
    }
    return lo;
}

static void pfReserve(NSIndexSet *s, NSUInteger need) {
    if (need <= s->_cap) return;
    NSUInteger cap = s->_cap ? s->_cap * 2 : 4;
    while (cap < need) cap *= 2;
    s->_r = realloc(s->_r, cap * sizeof(NSRange));
    s->_cap = cap;
}

/* Apple: the highest index is NSNotFound - 1; a range ending beyond NSNotFound raises
 * (the sum is the wrapped one, as in Apple's check). */
static void pfCheckRange(NSRange r, NSString *where) {
    if (rEnd(r) > NSNotFound)
        [NSException raise:NSRangeException format:@"*** %@: Range {%lu, %lu} exceeds maximum index value of NSNotFound - 1",
         where, (unsigned long)r.location, (unsigned long)r.length];
}

/* Enumeration ranges are validated by the public methods (messages as Apple's; the
 * fields are printed as signed numbers). */
static void pfCheckEnumRange(NSIndexSet *self, NSRange r, NSString *sel) {
    if (r.length == 0) return;
    if (r.location >= NSNotFound || r.length >= NSNotFound)
        [NSException raise:NSRangeException format:@"*** -[%@ %@]: a range field {%ld, %ld} is NSNotFound or beyond bounds (%ld)",
         NSStringFromClass([self class]), sel, (long)r.location, (long)r.length, (long)NSIntegerMax];
    if (r.length > 0 && r.location + r.length - 1 > NSNotFound - 1)
        [NSException raise:NSRangeException format:@"*** -[%@ %@]: last range index (%ld) beyond bounds (%ld)",
         NSStringFromClass([self class]), sel, (long)(r.location + r.length - 1), (long)(NSNotFound - 1)];
}

/* ---- primitive edits (used by the mutable class and by the initialisers) ---- */
static void pfAddRange(NSIndexSet *s, NSRange add) {
    if (add.length == 0) return;
    NSUInteger lo = add.location, hi = rEnd(add);
    /* first stored range that touches or follows: end >= lo */
    NSUInteger i = pfFirstEndingAfter(s->_r, s->_n, lo > 0 ? lo - 1 : 0);
    if (lo == 0) i = 0;
    NSUInteger j = i;
    while (j < s->_n && s->_r[j].location <= hi) {
        if (s->_r[j].location < lo) lo = s->_r[j].location;
        if (rEnd(s->_r[j]) > hi) hi = rEnd(s->_r[j]);
        j++;
    }
    NSUInteger removed = j - i;
    if (removed == 0) {
        pfReserve(s, s->_n + 1);
        memmove(&s->_r[i + 1], &s->_r[i], (s->_n - i) * sizeof(NSRange));
        s->_n++;
    } else if (removed > 1) {
        memmove(&s->_r[i + 1], &s->_r[j], (s->_n - j) * sizeof(NSRange));
        s->_n -= removed - 1;
    }
    s->_r[i] = NSMakeRange(lo, hi - lo);
}

static void pfRemoveRange(NSIndexSet *s, NSRange rem) {
    if (rem.length == 0) return;
    NSUInteger lo = rem.location, hi = rEnd(rem);
    NSUInteger i = pfFirstEndingAfter(s->_r, s->_n, lo);
    while (i < s->_n && s->_r[i].location < hi) {
        NSRange cur = s->_r[i];
        BOOL left = cur.location < lo, right = rEnd(cur) > hi;
        if (left && right) {
            pfReserve(s, s->_n + 1);
            memmove(&s->_r[i + 2], &s->_r[i + 1], (s->_n - i - 1) * sizeof(NSRange));
            s->_r[i] = NSMakeRange(cur.location, lo - cur.location);
            s->_r[i + 1] = NSMakeRange(hi, rEnd(cur) - hi);
            s->_n++;
            return;
        } else if (left) {
            s->_r[i] = NSMakeRange(cur.location, lo - cur.location);
            i++;
        } else if (right) {
            s->_r[i] = NSMakeRange(hi, rEnd(cur) - hi);
            return;
        } else {
            memmove(&s->_r[i], &s->_r[i + 1], (s->_n - i - 1) * sizeof(NSRange));
            s->_n--;
        }
    }
}

@implementation NSIndexSet

+ (instancetype)indexSet { return [[self alloc] init]; }
+ (instancetype)indexSetWithIndex:(NSUInteger)value { return [[self alloc] initWithIndex:value]; }
+ (instancetype)indexSetWithIndexesInRange:(NSRange)range {
    pfCheckRange(range, @"+[NSIndexSet indexSetWithIndexesInRange:]");
    return [[self alloc] initWithIndexesInRange:range];
}

- (instancetype)init { return [self initWithIndexesInRange:NSMakeRange(0, 0)]; }

- (instancetype)initWithIndexesInRange:(NSRange)range {
    pfCheckRange(range, @"-[_NSPlaceholderIndexSet initWithIndexesInRange:]");
    self = [super init];
    if (self) pfAddRange(self, range);
    return self;
}

- (instancetype)initWithIndexSet:(NSIndexSet *)set {
    self = [super init];
    if (self && set) {
        pfReserve(self, set->_n);
        memcpy(_r, set->_r, set->_n * sizeof(NSRange));
        _n = set->_n;
    }
    return self;
}

- (instancetype)initWithIndex:(NSUInteger)value { return [self initWithIndexesInRange:NSMakeRange(value, 1)]; }

- (void)dealloc { free(_r); }

/* ---- queries ---- */
- (NSUInteger)count { NSUInteger c = 0; for (NSUInteger i = 0; i < _n; i++) c += _r[i].length; return c; }
- (NSUInteger)firstIndex { return _n ? _r[0].location : NSNotFound; }
- (NSUInteger)lastIndex { return _n ? rEnd(_r[_n - 1]) - 1 : NSNotFound; }

- (BOOL)isEqualToIndexSet:(NSIndexSet *)o {
    if (o == self) return YES;
    if (o == nil || _n != o->_n) return NO;
    return memcmp(_r, o->_r, _n * sizeof(NSRange)) == 0;
}
- (BOOL)isEqual:(id)o { return [o isKindOfClass:[NSIndexSet class]] && [self isEqualToIndexSet:o]; }
- (NSUInteger)hash { NSUInteger h = _n; for (NSUInteger i = 0; i < _n; i++) h = h * 31 + _r[i].location * 17 + _r[i].length; return h; }

- (NSUInteger)indexGreaterThanOrEqualToIndex:(NSUInteger)v {
    NSUInteger i = pfFirstEndingAfter(_r, _n, v);
    if (i == _n) return NSNotFound;
    return _r[i].location > v ? _r[i].location : v;
}
- (NSUInteger)indexGreaterThanIndex:(NSUInteger)v { return v == NSUIntegerMax ? NSNotFound : [self indexGreaterThanOrEqualToIndex:v + 1]; }
- (NSUInteger)indexLessThanOrEqualToIndex:(NSUInteger)v {
    NSUInteger i = pfFirstEndingAfter(_r, _n, v);   /* first range ending after v */
    if (i < _n && _r[i].location <= v) return v;
    return i == 0 ? NSNotFound : rEnd(_r[i - 1]) - 1;
}
- (NSUInteger)indexLessThanIndex:(NSUInteger)v { return v == 0 ? NSNotFound : [self indexLessThanOrEqualToIndex:v - 1]; }

- (BOOL)containsIndex:(NSUInteger)v {
    NSUInteger i = pfFirstEndingAfter(_r, _n, v);
    return i < _n && _r[i].location <= v;
}
- (NSUInteger)countOfIndexesInRange:(NSRange)range {
    NSUInteger c = 0, hi = rEnd(range);
    for (NSUInteger i = pfFirstEndingAfter(_r, _n, range.location); i < _n && _r[i].location < hi; i++) {
        NSUInteger a = _r[i].location > range.location ? _r[i].location : range.location;
        NSUInteger b = rEnd(_r[i]) < hi ? rEnd(_r[i]) : hi;
        if (b > a) c += b - a;
    }
    return c;
}
- (BOOL)containsIndexesInRange:(NSRange)range {
    if (range.length == 0) return NO;
    NSUInteger i = pfFirstEndingAfter(_r, _n, range.location);
    return i < _n && _r[i].location <= range.location && rEnd(_r[i]) >= rEnd(range);
}
- (BOOL)containsIndexes:(NSIndexSet *)o {
    for (NSUInteger i = 0; i < o->_n; i++) if (![self containsIndexesInRange:o->_r[i]]) return NO;
    return YES;
}
- (BOOL)intersectsIndexesInRange:(NSRange)range {
    if (range.length == 0) return NO;
    NSUInteger i = pfFirstEndingAfter(_r, _n, range.location);
    return i < _n && _r[i].location < rEnd(range);
}

- (NSUInteger)getIndexes:(NSUInteger *)buf maxCount:(NSUInteger)max inIndexRange:(NSRangePointer)range {
    NSUInteger lo = range ? range->location : 0, hi = range ? rEnd(*range) : NSUIntegerMax;
    NSUInteger got = 0, last = lo;
    BOOL any = NO;
    for (NSUInteger i = pfFirstEndingAfter(_r, _n, lo); i < _n && got < max; i++) {
        if (_r[i].location >= hi) break;
        NSUInteger a = _r[i].location > lo ? _r[i].location : lo;
        NSUInteger b = rEnd(_r[i]) < hi ? rEnd(_r[i]) : hi;
        for (NSUInteger v = a; v < b && got < max; v++) { buf[got++] = v; last = v; any = YES; }
    }
    if (range && any) { range->location = last + 1; range->length = hi - last - 1; }
    return got;
}

/* ---- enumeration ---- */
- (void)_pfEnumRangesInRange:(NSRange)range options:(NSEnumerationOptions)opts usingBlock:(void (NS_NOESCAPE ^)(NSRange, BOOL *))block {
    NSUInteger hi = rEnd(range);
    NSMutableData *snap = [NSMutableData dataWithBytes:_r length:_n * sizeof(NSRange)];
    const NSRange *r = snap.bytes; NSUInteger n = _n;
    BOOL stop = NO;
    if (opts & NSEnumerationReverse) {
        for (NSUInteger i = n; i-- > 0 && !stop;) {
            NSUInteger a = r[i].location > range.location ? r[i].location : range.location;
            NSUInteger b = rEnd(r[i]) < hi ? rEnd(r[i]) : hi;
            if (b > a) block(NSMakeRange(a, b - a), &stop);
        }
    } else {
        for (NSUInteger i = pfFirstEndingAfter(r, n, range.location); i < n && r[i].location < hi && !stop; i++) {
            NSUInteger a = r[i].location > range.location ? r[i].location : range.location;
            NSUInteger b = rEnd(r[i]) < hi ? rEnd(r[i]) : hi;
            if (b > a) block(NSMakeRange(a, b - a), &stop);
        }
    }
}
- (void)enumerateRangesInRange:(NSRange)range options:(NSEnumerationOptions)opts usingBlock:(void (NS_NOESCAPE ^)(NSRange, BOOL *))block {
    [self _pfEnumRangesInRange:range options:opts usingBlock:block];
}
- (void)enumerateRangesWithOptions:(NSEnumerationOptions)opts usingBlock:(void (NS_NOESCAPE ^)(NSRange, BOOL *))block {
    [self _pfEnumRangesInRange:NSMakeRange(0, NSUIntegerMax) options:opts usingBlock:block];
}
- (void)enumerateRangesUsingBlock:(void (NS_NOESCAPE ^)(NSRange, BOOL *))block {
    [self _pfEnumRangesInRange:NSMakeRange(0, NSUIntegerMax) options:0 usingBlock:block];
}
- (void)_pfEnumIndexesInRange:(NSRange)range options:(NSEnumerationOptions)opts usingBlock:(void (NS_NOESCAPE ^)(NSUInteger, BOOL *))block {
    __block BOOL stop = NO;
    [self _pfEnumRangesInRange:range options:opts usingBlock:^(NSRange r, BOOL *st) {
        if (opts & NSEnumerationReverse) { for (NSUInteger v = rEnd(r); v-- > r.location && !stop;) block(v, &stop); }
        else { for (NSUInteger v = r.location; v < rEnd(r) && !stop; v++) block(v, &stop); }
        if (stop) *st = YES;
    }];
}
- (void)enumerateIndexesInRange:(NSRange)range options:(NSEnumerationOptions)opts usingBlock:(void (NS_NOESCAPE ^)(NSUInteger, BOOL *))block {
    pfCheckEnumRange(self, range, @"enumerateIndexesInRange:options:usingBlock:");
    [self _pfEnumIndexesInRange:range options:opts usingBlock:block];
}
- (void)enumerateIndexesWithOptions:(NSEnumerationOptions)opts usingBlock:(void (NS_NOESCAPE ^)(NSUInteger, BOOL *))block {
    [self _pfEnumIndexesInRange:NSMakeRange(0, NSUIntegerMax) options:opts usingBlock:block];
}
- (void)enumerateIndexesUsingBlock:(void (NS_NOESCAPE ^)(NSUInteger, BOOL *))block {
    [self _pfEnumIndexesInRange:NSMakeRange(0, NSUIntegerMax) options:0 usingBlock:block];
}

- (NSUInteger)_pfIndexInRange:(NSRange)range options:(NSEnumerationOptions)opts passingTest:(BOOL (NS_NOESCAPE ^)(NSUInteger, BOOL *))pred {
    __block NSUInteger found = NSNotFound;
    [self _pfEnumIndexesInRange:range options:opts usingBlock:^(NSUInteger i, BOOL *stop) {
        if (pred(i, stop)) { found = i; *stop = YES; }
    }];
    return found;
}
- (NSUInteger)indexInRange:(NSRange)range options:(NSEnumerationOptions)opts passingTest:(BOOL (NS_NOESCAPE ^)(NSUInteger, BOOL *))pred {
    pfCheckEnumRange(self, range, @"indexInRange:options:passingTest:");
    return [self _pfIndexInRange:range options:opts passingTest:pred];
}
- (NSUInteger)indexWithOptions:(NSEnumerationOptions)opts passingTest:(BOOL (NS_NOESCAPE ^)(NSUInteger, BOOL *))pred {
    return [self _pfIndexInRange:NSMakeRange(0, NSUIntegerMax) options:opts passingTest:pred];
}
- (NSUInteger)indexPassingTest:(BOOL (NS_NOESCAPE ^)(NSUInteger, BOOL *))pred {
    return [self _pfIndexInRange:NSMakeRange(0, NSUIntegerMax) options:0 passingTest:pred];
}
- (NSIndexSet *)_pfIndexesInRange:(NSRange)range options:(NSEnumerationOptions)opts passingTest:(BOOL (NS_NOESCAPE ^)(NSUInteger, BOOL *))pred {
    NSMutableIndexSet *out = [[NSMutableIndexSet alloc] init];
    [self _pfEnumIndexesInRange:range options:opts usingBlock:^(NSUInteger i, BOOL *stop) {
        if (pred(i, stop)) pfAddRange(out, NSMakeRange(i, 1));
    }];
    return out;
}
- (NSIndexSet *)indexesInRange:(NSRange)range options:(NSEnumerationOptions)opts passingTest:(BOOL (NS_NOESCAPE ^)(NSUInteger, BOOL *))pred {
    pfCheckEnumRange(self, range, @"indexesInRange:options:passingTest:");
    return [self _pfIndexesInRange:range options:opts passingTest:pred];
}
- (NSIndexSet *)indexesWithOptions:(NSEnumerationOptions)opts passingTest:(BOOL (NS_NOESCAPE ^)(NSUInteger, BOOL *))pred {
    return [self _pfIndexesInRange:NSMakeRange(0, NSUIntegerMax) options:opts passingTest:pred];
}
- (NSIndexSet *)indexesPassingTest:(BOOL (NS_NOESCAPE ^)(NSUInteger, BOOL *))pred {
    return [self _pfIndexesInRange:NSMakeRange(0, NSUIntegerMax) options:0 passingTest:pred];
}

/* ---- copying, coding, description ---- */
- (id)copyWithZone:(NSZone *)z { return self; }
- (id)mutableCopyWithZone:(NSZone *)z {
    NSMutableIndexSet *m = [[NSMutableIndexSet alloc] initWithIndexSet:self];
    return m;
}
/* Archive format (observed): NSRangeCount; one range as NSLocation + NSLength; more than one
 * as NSRangeData, an NSMutableData of LEB128 (7 bits per byte, low first) location, length pairs. */
+ (BOOL)supportsSecureCoding { return YES; }
- (void)encodeWithCoder:(NSCoder *)c {
    [c encodeInteger:(NSInteger)_n forKey:@"NSRangeCount"];
    if (_n == 1) {
        [c encodeInteger:(NSInteger)_r[0].location forKey:@"NSLocation"];
        [c encodeInteger:(NSInteger)_r[0].length forKey:@"NSLength"];
    } else if (_n > 1) {
        NSMutableData *d = [NSMutableData data];
        for (NSUInteger i = 0; i < _n; i++) {
            NSUInteger v[2] = {_r[i].location, _r[i].length};
            for (int k = 0; k < 2; k++) {
                NSUInteger x = v[k];
                do { unsigned char b = x & 0x7f; x >>= 7; if (x) b |= 0x80; [d appendBytes:&b length:1]; } while (x);
            }
        }
        [c encodeObject:d forKey:@"NSRangeData"];
    }
}
- (instancetype)initWithCoder:(NSCoder *)c {
    self = [super init];
    if (!self) return nil;
    NSInteger n = [c decodeIntegerForKey:@"NSRangeCount"];
    if (n == 1) {
        pfAddRange(self, NSMakeRange((NSUInteger)[c decodeIntegerForKey:@"NSLocation"], (NSUInteger)[c decodeIntegerForKey:@"NSLength"]));
    } else if (n > 1) {
        NSData *d = [c decodeObjectOfClass:[NSData class] forKey:@"NSRangeData"];
        const unsigned char *p = d.bytes; NSUInteger len = d.length, pos = 0;
        for (NSInteger i = 0; i < n && pos < len; i++) {
            NSUInteger v[2] = {0, 0};
            for (int k = 0; k < 2; k++) {
                int shift = 0;
                while (pos < len) { unsigned char b = p[pos++]; v[k] |= (NSUInteger)(b & 0x7f) << shift; shift += 7; if (!(b & 0x80)) break; }
            }
            pfAddRange(self, NSMakeRange(v[0], v[1]));
        }
    }
    return self;
}
- (NSString *)description {
    if (_n == 0) return [NSString stringWithFormat:@"<%@: %p>(no indexes)", NSStringFromClass([self class]), self];
    NSMutableString *s = [NSMutableString string];
    for (NSUInteger i = 0; i < _n; i++) {
        if (i) [s appendString:@" "];
        if (_r[i].length == 1) [s appendFormat:@"%lu", (unsigned long)_r[i].location];
        else [s appendFormat:@"%lu-%lu", (unsigned long)_r[i].location, (unsigned long)(rEnd(_r[i]) - 1)];
    }
    return [NSString stringWithFormat:@"<%@: %p>[number of indexes: %lu (in %lu ranges), indexes: (%@)]",
            NSStringFromClass([self class]), self, (unsigned long)[self count], (unsigned long)_n, s];
}
@end

@implementation NSMutableIndexSet
- (id)copyWithZone:(NSZone *)z { return [[NSIndexSet alloc] initWithIndexSet:self]; }
- (void)addIndexes:(NSIndexSet *)o { NSMutableData *d = [NSMutableData dataWithBytes:o->_r length:o->_n * sizeof(NSRange)]; const NSRange *r = d.bytes; for (NSUInteger i = 0; i < o->_n; i++) pfAddRange(self, r[i]); }
- (void)removeIndexes:(NSIndexSet *)o { NSMutableData *d = [NSMutableData dataWithBytes:o->_r length:o->_n * sizeof(NSRange)]; const NSRange *r = d.bytes; for (NSUInteger i = 0; i < o->_n; i++) pfRemoveRange(self, r[i]); }
- (void)removeAllIndexes { _n = 0; }
- (void)addIndex:(NSUInteger)v { [self addIndexesInRange:NSMakeRange(v, 1)]; }
- (void)removeIndex:(NSUInteger)v { pfRemoveRange(self, NSMakeRange(v, 1)); }
- (void)addIndexesInRange:(NSRange)r { pfCheckRange(r, @"-[NSMutableIndexSet addIndexesInRange:]"); pfAddRange(self, r); }
- (void)removeIndexesInRange:(NSRange)r { pfRemoveRange(self, r); }
- (void)shiftIndexesStartingAtIndex:(NSUInteger)index by:(NSInteger)delta {
    if (delta == 0) return;
    NSMutableData *d = [NSMutableData dataWithBytes:_r length:_n * sizeof(NSRange)];
    const NSRange *r = d.bytes; NSUInteger n = _n;
    /* Apple checks "last index + delta" against NSNotFound - 1 wherever the start index is,
     * except for an empty set or a start index that is itself >= NSNotFound (nothing happens) */
    NSUInteger last = n ? rEnd(r[n - 1]) - 1 : 0;
    if (delta > 0 && n > 0 && index < NSNotFound && (NSUInteger)delta > NSNotFound - 1 - last)
        [NSException raise:NSRangeException format:@"*** -[NSMutableIndexSet _incrementBy:startingAtIndex:]: Incrementing by %ld would push last index beyond maximum index value of NSNotFound - 1", (long)delta];
    NSMutableIndexSet *rest = [[NSMutableIndexSet alloc] init];   /* the part that moves */
    for (NSUInteger i = 0; i < n; i++) {
        NSRange cur = r[i];
        if (rEnd(cur) <= index) continue;
        NSUInteger a = cur.location < index ? index : cur.location;
        pfAddRange(rest, NSMakeRange(a, rEnd(cur) - a));
    }
    if (n == 0) return;
    pfRemoveRange(self, NSMakeRange(index, NSUIntegerMax - index));
    if (delta < 0) {   /* moving down overwrites [index + delta, index) */
        NSUInteger dd = (NSUInteger)(-(delta + 1)) + 1;   /* |delta| without overflow */
        NSUInteger lo = index >= dd ? index - dd : 0;
        pfRemoveRange(self, NSMakeRange(lo, index - lo));
    }
    for (NSUInteger i = 0; i < rest->_n; i++) {
        NSRange cur = rest->_r[i];
        if (delta > 0) pfAddRange(self, NSMakeRange(cur.location + (NSUInteger)delta, cur.length));
        else {
            NSUInteger dd = (NSUInteger)(-(delta + 1)) + 1;
            if (rEnd(cur) <= dd) continue;
            NSUInteger lo = cur.location >= dd ? cur.location - dd : 0;
            pfAddRange(self, NSMakeRange(lo, rEnd(cur) - dd - lo));
        }
    }
}
@end
