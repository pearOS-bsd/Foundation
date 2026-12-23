/* NSData.m -- see NSData.h.  Copyright (c) pearOS contributors. BSD-2-Clause. */
#import "NSData.h"
#import <objc/runtime.h>
#include <string.h>
#include <stdlib.h>
#include <stdio.h>
#include <errno.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/stat.h>

extern CFHashCode CFHashBytes(uint8_t *bytes, CFIndex length);

static NSError *pfCocoaError(int err, NSString *path, BOOL write) {
    NSInteger code;
    if (write) code = err == ENOENT ? NSFileNoSuchFileError : (err == EACCES || err == EPERM) ? NSFileWriteNoPermissionError :
                      err == ENOSPC ? NSFileWriteOutOfSpaceError : err == EROFS ? NSFileWriteVolumeReadOnlyError : err == EEXIST ? NSFileWriteFileExistsError : NSFileWriteUnknownError;
    else code = err == ENOENT ? NSFileReadNoSuchFileError : (err == EACCES || err == EPERM) ? NSFileReadNoPermissionError : NSFileReadUnknownError;
    NSMutableDictionary *ui = [NSMutableDictionary dictionary];
    if (path) ui[NSFilePathErrorKey] = path;
    ui[NSUnderlyingErrorKey] = [NSError errorWithDomain:NSPOSIXErrorDomain code:err userInfo:nil];
    return [NSError errorWithDomain:NSCocoaErrorDomain code:code userInfo:ui];
}

/* zeroOk: an empty range is accepted wherever it is (measured for subdataWithRange: and getBytes:range:) */
static void pfRange2(NSString *sel, NSRange r, NSUInteger len, Class c, BOOL zeroOk, BOOL locationText) {
    if (zeroOk && r.length == 0) return;
    if (locationText && r.length == 0 && r.location > len)
        [NSException raise:NSRangeException format:@"*** -[%s %@]: location %lu exceeds data length %lu", class_getName(c), sel, (unsigned long)r.location, (unsigned long)len];
    if (r.location > len || r.length > len - r.location)
        [NSException raise:NSRangeException format:@"*** -[%s %@]: range {%lu, %lu} exceeds data length %lu",
         class_getName(c), sel, (unsigned long)r.location, (unsigned long)r.length, (unsigned long)len];
}
/* mutating calls: a location behind the end is the error with its own text */
static void pfLocation(NSString *sel, NSRange r, NSUInteger len, Class c) {
    if (r.location > len && r.length > 0) [NSException raise:NSRangeException format:@"*** -[%s %@]: location %lu exceeds data length %lu", class_getName(c), sel, (unsigned long)r.location, (unsigned long)len];
}
static void pfRange(NSString *sel, NSRange r, NSUInteger len, Class c) { pfRange2(sel, r, len, c, NO, NO); }

static const char b64tab[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

@implementation NSData
+ (instancetype)data { return [[self alloc] init]; }
+ (instancetype)dataWithBytes:(const void *)b length:(NSUInteger)n { return [[self alloc] initWithBytes:b length:n]; }
+ (instancetype)dataWithBytesNoCopy:(void *)b length:(NSUInteger)n { return [[self alloc] initWithBytesNoCopy:b length:n]; }
+ (instancetype)dataWithBytesNoCopy:(void *)b length:(NSUInteger)n freeWhenDone:(BOOL)f { return [[self alloc] initWithBytesNoCopy:b length:n freeWhenDone:f]; }
+ (instancetype)dataWithContentsOfFile:(NSString *)p { return [[self alloc] initWithContentsOfFile:p]; }
+ (instancetype)dataWithContentsOfFile:(NSString *)p options:(NSDataReadingOptions)o error:(NSError **)e { return [[self alloc] initWithContentsOfFile:p options:o error:e]; }
+ (instancetype)dataWithContentsOfURL:(NSURL *)u { return [[self alloc] initWithContentsOfURL:u]; }
+ (instancetype)dataWithContentsOfURL:(NSURL *)u options:(NSDataReadingOptions)o error:(NSError **)e { return [[self alloc] initWithContentsOfURL:u options:o error:e]; }
+ (instancetype)dataWithData:(NSData *)d { return [[self alloc] initWithData:d]; }

- (instancetype)init { return [self initWithBytes:NULL length:0]; }
- (instancetype)initWithBytes:(const void *)b length:(NSUInteger)n {
    self = [super init];
    if (!self) return nil;
    _bytes = malloc(n ? n : 1); _capacity = n; _length = n; _free = YES;
    if (n && b) memcpy(_bytes, b, n); else if (n) memset(_bytes, 0, n);
    return self;
}
- (instancetype)initWithBytesNoCopy:(void *)b length:(NSUInteger)n { return [self initWithBytesNoCopy:b length:n freeWhenDone:YES]; }
- (instancetype)initWithBytesNoCopy:(void *)b length:(NSUInteger)n freeWhenDone:(BOOL)f {
    self = [super init];
    if (!self) return nil;
    _bytes = b; _length = n; _capacity = n; _free = f;
    if (!b) { _bytes = malloc(1); _free = YES; _length = _capacity = 0; }
    return self;
}
- (instancetype)initWithContentsOfFile:(NSString *)p { return [self initWithContentsOfFile:p options:0 error:NULL]; }
- (instancetype)initWithContentsOfFile:(NSString *)path options:(NSDataReadingOptions)o error:(NSError **)err {
    const char *cp = path.length ? path.fileSystemRepresentation : NULL;   /* the empty path makes fileSystemRepresentation raise */
    int fd = cp ? open(cp, O_RDONLY) : -1;
    int e = cp ? errno : ENOENT;
    struct stat st;
    if (fd >= 0 && fstat(fd, &st) == 0 && S_ISDIR(st.st_mode)) { close(fd); fd = -1; e = EISDIR; }
    if (fd < 0) {
        if (err) *err = path.length ? pfCocoaError(e, path, NO) : [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileReadInvalidFileNameError userInfo:nil];   /* the empty name: 258, nothing in userInfo (measured) */
        return nil;
    }
    NSUInteger cap = 4096, n = 0; uint8_t *buf = malloc(cap);
    for (;;) {
        if (n == cap) { cap *= 2; buf = realloc(buf, cap); }
        ssize_t r = read(fd, buf + n, cap - n);
        if (r < 0) { e = errno; close(fd); free(buf); if (err) *err = pfCocoaError(e, path, NO); return nil; }
        if (r == 0) break;
        n += (NSUInteger)r;
    }
    close(fd);
    return [self initWithBytesNoCopy:buf length:n freeWhenDone:YES];
}
- (instancetype)initWithContentsOfURL:(NSURL *)u { return [self initWithContentsOfURL:u options:0 error:NULL]; }
- (instancetype)initWithContentsOfURL:(NSURL *)u options:(NSDataReadingOptions)o error:(NSError **)err {
    if (u.isFileURL) return [self initWithContentsOfFile:u.path options:o error:err];
    NSData *d = [NSData dataWithContentsOfURL:u options:o error:err];   /* network URLs: the system's loader */
    if (!d) return nil;
    return [self initWithBytes:d.bytes length:d.length];
}
- (instancetype)initWithData:(NSData *)d { return [self initWithBytes:d.bytes length:d.length]; }
- (void)dealloc { if (_free) free(_bytes); }

- (NSUInteger)length { return _length; }
- (const void *)bytes { return _bytes; }
- (void)getBytes:(void *)buf length:(NSUInteger)n { memcpy(buf, _bytes, n < _length ? n : _length); }
- (void)getBytes:(void *)buf range:(NSRange)r { pfRange2(@"getBytes:range:", r, _length, object_getClass(self), YES, NO); memcpy(buf, _bytes + r.location, r.length); }
- (BOOL)isEqualToData:(NSData *)o {
    if (o == self) return YES;
    if (!o || o.length != _length) return NO;
    return _length == 0 || memcmp(_bytes, o.bytes, _length) == 0;
}
- (BOOL)isEqual:(id)o { return o == self || ([o isKindOfClass:[NSData class]] && [self isEqualToData:o]); }
- (NSUInteger)hash { return CFHashBytes(_bytes, (CFIndex)(_length < 80 ? _length : 80)); }
- (NSData *)subdataWithRange:(NSRange)r {
    pfRange2(@"subdataWithRange:", r, _length, object_getClass(self), YES, NO);
    return [[NSData alloc] initWithBytes:_bytes + r.location length:r.length];
}
- (id)copyWithZone:(NSZone *)z { return _mutable ? [[NSData alloc] initWithBytes:_bytes length:_length] : self; }
- (id)mutableCopyWithZone:(NSZone *)z { return [[NSMutableData alloc] initWithBytes:_bytes length:_length]; }

- (NSString *)description {
    /* as measured: up to 24 bytes all in one run; longer: the first 16 and the last 8 bytes in groups of four, each group followed by a space */
    NSMutableString *s = [NSMutableString stringWithFormat:@"{length = %lu, bytes = 0x", (unsigned long)_length];
    NSUInteger n = _length;
    if (n > 24) {
        for (NSUInteger i = 0; i < 16; i++) [s appendFormat:@"%02x%s", _bytes[i], (i & 3) == 3 ? " " : ""];
        [s appendString:@"... "];
        for (NSUInteger i = n - 8; i < n; i++) [s appendFormat:@"%02x%s", _bytes[i], ((i - (n - 8)) & 3) == 3 ? " " : ""];
    } else {
        for (NSUInteger i = 0; i < n; i++) [s appendFormat:@"%02x", _bytes[i]];
    }
    [s appendString:@"}"];
    return s;
}

- (BOOL)writeToFile:(NSString *)p atomically:(BOOL)a { return [self writeToFile:p options:a ? NSDataWritingAtomic : 0 error:NULL]; }
- (BOOL)writeToFile:(NSString *)path options:(NSDataWritingOptions)o error:(NSError **)err {
    const char *cp = path.length ? path.fileSystemRepresentation : NULL;
    if (!cp) { if (err) *err = pfCocoaError(ENOENT, path, YES); return NO; }
    BOOL atomic = (o & NSDataWritingAtomic) != 0, noOver = (o & NSDataWritingWithoutOverwriting) != 0;
    char tmp[PATH_MAX + 32];
    const char *target = cp;
    int fd;
    if (atomic) {
        snprintf(tmp, sizeof tmp, "%s.XXXXXXXX", cp);
        fd = mkstemp(tmp); target = tmp;
        if (fd >= 0) { mode_t m = umask(0); umask(m); fchmod(fd, 0666 & ~m); }
    } else fd = open(cp, O_WRONLY | O_CREAT | (noOver ? O_EXCL : O_TRUNC), 0666);
    if (fd < 0) { if (err) *err = pfCocoaError(errno, path, YES); return NO; }
    NSUInteger done = 0; int e = 0;
    while (done < _length) {
        ssize_t w = write(fd, _bytes + done, _length - done);
        if (w < 0) { e = errno; break; }
        done += (NSUInteger)w;
    }
    close(fd);
    if (!e && atomic) {
        if (noOver && access(cp, F_OK) == 0) e = EEXIST;
        else if (rename(tmp, cp) != 0) e = errno;
    }
    if (e) { if (atomic) unlink(target); if (err) *err = pfCocoaError(e, path, YES); return NO; }
    return YES;
}

- (NSRange)rangeOfData:(NSData *)find options:(NSDataSearchOptions)mask range:(NSRange)r {
    if (!find) [NSException raise:NSInvalidArgumentException format:@"*** -[%s rangeOfData:options:range:]: nil data argument", class_getName(object_getClass(self))];
    pfRange2(@"rangeOfData:options:range:", r, _length, object_getClass(self), NO, YES);
    NSUInteger fl = find.length;
    if (fl == 0 || fl > r.length) return NSMakeRange(NSNotFound, 0);
    const uint8_t *fp = find.bytes, *base = _bytes + r.location;
    NSUInteger last = r.length - fl;
    BOOL back = (mask & NSDataSearchBackwards) != 0, anch = (mask & NSDataSearchAnchored) != 0;
    if (anch) {
        NSUInteger at = back ? last : 0;
        return memcmp(base + at, fp, fl) == 0 ? NSMakeRange(r.location + at, fl) : NSMakeRange(NSNotFound, 0);
    }
    if (back) { for (NSUInteger i = last + 1; i-- > 0;) if (memcmp(base + i, fp, fl) == 0) return NSMakeRange(r.location + i, fl); }
    else { for (NSUInteger i = 0; i <= last; i++) if (memcmp(base + i, fp, fl) == 0) return NSMakeRange(r.location + i, fl); }
    return NSMakeRange(NSNotFound, 0);
}
- (void)enumerateByteRangesUsingBlock:(void (NS_NOESCAPE ^)(const void *, NSRange, BOOL *))block {
    BOOL stop = NO; block(_bytes, NSMakeRange(0, _length), &stop);
}

- (NSString *)base64EncodedStringWithOptions:(NSDataBase64EncodingOptions)o {
    return [[NSString alloc] initWithData:[self base64EncodedDataWithOptions:o] encoding:NSASCIIStringEncoding];
}
- (NSData *)base64EncodedDataWithOptions:(NSDataBase64EncodingOptions)o {
    /* both line lengths together: no wrapping (measured) */
    BOOL l64 = (o & NSDataBase64Encoding64CharacterLineLength) != 0, l76 = (o & NSDataBase64Encoding76CharacterLineLength) != 0;
    NSUInteger line = (l64 && l76) ? 0 : l64 ? 64 : l76 ? 76 : 0;
    const char *eol = "\r\n"; NSUInteger eolLen = 2;
    BOOL cr = (o & NSDataBase64EncodingEndLineWithCarriageReturn) != 0, lf = (o & NSDataBase64EncodingEndLineWithLineFeed) != 0;
    if (cr && !lf) { eol = "\r"; eolLen = 1; } else if (lf && !cr) { eol = "\n"; eolLen = 1; }
    NSUInteger groups = (_length + 2) / 3, chars = groups * 4;
    NSMutableData *out = [[NSMutableData alloc] initWithCapacity:chars + (line ? chars / line * eolLen : 0) + 1];
    NSUInteger col = 0;
    for (NSUInteger i = 0; i < _length; i += 3) {
        uint32_t v = (uint32_t)_bytes[i] << 16 | (i + 1 < _length ? (uint32_t)_bytes[i + 1] << 8 : 0) | (i + 2 < _length ? _bytes[i + 2] : 0);
        char q[4] = { b64tab[v >> 18 & 63], b64tab[v >> 12 & 63], i + 1 < _length ? b64tab[v >> 6 & 63] : '=', i + 2 < _length ? b64tab[v & 63] : '=' };
        for (int k = 0; k < 4; k++) {
            if (line && col == line) { [out appendBytes:eol length:eolLen]; col = 0; }
            [out appendBytes:&q[k] length:1]; col++;
        }
    }
    return out;
}
- (instancetype)initWithBase64EncodedString:(NSString *)s options:(NSDataBase64DecodingOptions)o {
    NSData *a = [s dataUsingEncoding:NSASCIIStringEncoding];
    if (!a) return nil;
    return [self initWithBase64EncodedData:a options:o];
}
- (instancetype)initWithBase64EncodedData:(NSData *)d options:(NSDataBase64DecodingOptions)o {
    const uint8_t *p = d.bytes; NSUInteger n = d.length;
    BOOL ignore = (o & NSDataBase64DecodingIgnoreUnknownCharacters) != 0;
    uint8_t *out = malloc(n / 4 * 3 + 3); NSUInteger on = 0;
    uint32_t acc = 0; int cnt = 0, pad = 0;
    for (NSUInteger i = 0; i < n; i++) {
        int c = p[i], v;
        if (c >= 'A' && c <= 'Z') v = c - 'A'; else if (c >= 'a' && c <= 'z') v = c - 'a' + 26;
        else if (c >= '0' && c <= '9') v = c - '0' + 52; else if (c == '+') v = 62; else if (c == '/') v = 63;
        else if (c == '=') { pad++; continue; }
        else { if (ignore) continue; free(out); return nil; }
        if (pad) { if (ignore) continue; free(out); return nil; }   /* data after padding */
        acc = acc << 6 | (uint32_t)v;
        if (++cnt == 4) { out[on++] = acc >> 16; out[on++] = acc >> 8; out[on++] = acc; acc = 0; cnt = 0; }
    }
    if (cnt == 1 || (pad && !ignore && cnt + pad != 4)) { free(out); return nil; }
    if (cnt == 2) { out[on++] = acc >> 4; }
    else if (cnt == 3) { out[on++] = acc >> 10; out[on++] = acc >> 2; }
    return [self initWithBytesNoCopy:out length:on freeWhenDone:YES];
}

+ (BOOL)supportsSecureCoding { return YES; }
- (void)encodeWithCoder:(NSCoder *)c {
    if ([c allowsKeyedCoding]) [c encodeBytes:_bytes length:_length forKey:@"NS.data"];
    else [c encodeBytes:_bytes length:_length];
}
- (instancetype)initWithCoder:(NSCoder *)c {
    NSUInteger n = 0; const uint8_t *p = NULL;
    if ([c allowsKeyedCoding]) p = [c decodeBytesForKey:@"NS.data" returnedLength:&n];
    else p = [c decodeBytesWithReturnedLength:&n];
    return [self initWithBytes:p length:p ? n : 0];
}
@end

@implementation NSMutableData
+ (instancetype)dataWithCapacity:(NSUInteger)n { return [[self alloc] initWithCapacity:n]; }
+ (instancetype)dataWithLength:(NSUInteger)n { return [[self alloc] initWithLength:n]; }
- (instancetype)initWithBytes:(const void *)b length:(NSUInteger)n { self = [super initWithBytes:b length:n]; if (self) _mutable = YES; return self; }
- (instancetype)initWithBytesNoCopy:(void *)b length:(NSUInteger)n freeWhenDone:(BOOL)f {
    self = [super initWithBytes:b length:n];   /* a mutable object always owns its bytes */
    if (self) { _mutable = YES; if (f) free(b); }
    return self;
}
- (instancetype)initWithCapacity:(NSUInteger)cap {
    self = [super initWithBytes:NULL length:0];
    if (self) { _mutable = YES; free(_bytes); _bytes = malloc(cap ? cap : 1); _capacity = cap; }
    return self;
}
- (instancetype)initWithLength:(NSUInteger)n { self = [super initWithBytes:NULL length:n]; if (self) _mutable = YES; return self; }
- (void *)mutableBytes { return _bytes; }
- (void)pfReserve:(NSUInteger)n {
    if (n <= _capacity) return;
    NSUInteger c = _capacity * 2 > n ? _capacity * 2 : n;
    _bytes = realloc(_bytes, c ? c : 1); _capacity = c;
}
- (void)setLength:(NSUInteger)n {
    if (n > _length) { [self pfReserve:n]; memset(_bytes + _length, 0, n - _length); }
    _length = n;
}
- (void)increaseLengthBy:(NSUInteger)n { [self setLength:_length + n]; }
- (void)appendBytes:(const void *)b length:(NSUInteger)n {
    if (!n) return;
    NSUInteger old = _length; [self pfReserve:old + n]; if (b) memmove(_bytes + old, b, n); else memset(_bytes + old, 0, n); _length = old + n;
}
- (void)appendData:(NSData *)o { [self appendBytes:o.bytes length:o.length]; }
- (void)replaceBytesInRange:(NSRange)r withBytes:(const void *)b {
    if (r.length == 0) return;          /* an empty range is accepted wherever it is */
    pfLocation(@"replaceBytesInRange:withBytes:", r, _length, object_getClass(self));
    if (r.length > NSUIntegerMax - r.location) return;
    if (r.location + r.length > _length) [self setLength:r.location + r.length];   /* a range that runs past the end extends the data */
    if (r.length) memmove(_bytes + r.location, b, r.length);
}
- (void)replaceBytesInRange:(NSRange)r withBytes:(const void *)b length:(NSUInteger)n {
    if (r.length == 0 && r.location > _length)
        [NSException raise:NSRangeException format:@"*** -[%s replaceBytesInRange:withBytes:length:]: location %lu exceeds data length %lu", class_getName(object_getClass(self)), (unsigned long)r.location, (unsigned long)_length];
    pfRange(@"replaceBytesInRange:withBytes:length:", r, _length, object_getClass(self));
    uint8_t *copy = NULL;
    if (n && b) { copy = malloc(n); memcpy(copy, b, n); }
    NSUInteger tail = _length - r.location - r.length, newLen = _length - r.length + n;
    if (n > r.length) [self pfReserve:newLen];
    memmove(_bytes + r.location + n, _bytes + r.location + r.length, tail);
    if (n) { if (copy) memcpy(_bytes + r.location, copy, n); else memset(_bytes + r.location, 0, n); }
    _length = newLen; free(copy);
}
- (void)resetBytesInRange:(NSRange)r {
    if (r.length == 0) return;
    pfLocation(@"resetBytesInRange:", r, _length, object_getClass(self));
    if (r.length > NSUIntegerMax - r.location) return;
    if (r.location + r.length > _length) [self setLength:r.location + r.length];
    memset(_bytes + r.location, 0, r.length);
}
- (void)setData:(NSData *)d {
    NSUInteger n = d.length; uint8_t *copy = malloc(n ? n : 1); if (n) memcpy(copy, d.bytes, n);
    _length = 0; [self pfReserve:n]; if (n) memcpy(_bytes, copy, n); _length = n; free(copy);
}
- (id)copyWithZone:(NSZone *)z { return [[NSData alloc] initWithBytes:_bytes length:_length]; }
@end
