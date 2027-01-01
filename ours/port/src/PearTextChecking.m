// pearOS: NSTextCheckingKeyEvent, the private record of a key press that AppKit's spell checker keeps and sends to its
// server. Archive keys, description, equality and hash are those of macOS 26.7.2.
#import <Foundation/Foundation.h>
#include <math.h>

@interface NSTextCheckingKeyEvent : NSObject <NSSecureCoding, NSCopying> {
    NSInteger _layoutType;
    NSUInteger _keyboardType;
    NSString *_identifier;
    NSString *_primaryLanguage;
    NSUInteger _flags;
    NSTimeInterval _time;
    NSString *_keys;
    NSString *_ukeys;
}
@end

static BOOL same(NSString *a, NSString *b) {
    return a == b || [a isEqualToString:b];
}

@implementation NSTextCheckingKeyEvent

- (instancetype)initWithKeyboardLayoutType:(NSInteger)layoutType
                              keyboardType:(NSUInteger)keyboardType
                                identifier:(NSString *)identifier
                           primaryLanguage:(NSString *)language
                                     flags:(NSUInteger)flags
                                 timestamp:(NSTimeInterval)timestamp
                                characters:(NSString *)characters
               charactersIgnoringModifiers:(NSString *)unmodified {
    if ((self = [super init])) {
        _layoutType = layoutType;
        _keyboardType = keyboardType;
        _identifier = [identifier copy];
        _primaryLanguage = [language copy];
        _flags = flags;
        _time = timestamp;
        _keys = [characters copy];
        _ukeys = [unmodified copy];
    }
    return self;
}

- (void)dealloc {
    [_identifier release];
    [_primaryLanguage release];
    [_keys release];
    [_ukeys release];
    [super dealloc];
}

- (NSInteger)keyboardLayoutType { return _layoutType; }
- (NSUInteger)keyboardType { return _keyboardType; }
- (NSString *)keyboardLayoutIdentifier { return _identifier; }
- (NSString *)primaryLanguage { return _primaryLanguage; }
- (NSUInteger)flags { return _flags; }
- (NSTimeInterval)timestamp { return _time; }
- (NSString *)characters { return _keys; }
- (NSString *)charactersIgnoringModifiers { return _ukeys; }

- (id)copyWithZone:(NSZone *)zone {
    return [self retain];
}

- (NSString *)description {
    NSString *type = _layoutType == 0 ? @"ANSI" : _layoutType == 1 ? @"ISO" : _layoutType == 2 ? @"JIS" : @"?";
    return [NSString stringWithFormat:@"keyboard %@/%@/%@/%lu flags 0x%lx time %g <%@> <%@>", _identifier,
                                      _primaryLanguage, type, (unsigned long)_keyboardType, (unsigned long)_flags,
                                      _time, _keys, _ukeys];
}

// the keyboard type and the characters without modifiers do not count
- (NSUInteger)hash {
    double part = _time / 100000.0;
    return _identifier.hash ^ _primaryLanguage.hash ^ _keys.hash ^ (NSUInteger)((part - floor(part)) * 1000000000.0)
        ^ (NSUInteger)_layoutType ^ _flags;
}

- (BOOL)isEqual:(id)object {
    if (object == self) return YES;
    if (![object isKindOfClass:[NSTextCheckingKeyEvent class]]) return NO;
    NSTextCheckingKeyEvent *other = object;
    return same(_identifier, other->_identifier) && same(_primaryLanguage, other->_primaryLanguage)
        && same(_keys, other->_keys) && same(_ukeys, other->_ukeys) && _layoutType == other->_layoutType
        && _flags == other->_flags && _time == other->_time;
}

+ (BOOL)supportsSecureCoding {
    return YES;
}

- (void)encodeWithCoder:(NSCoder *)coder {
    [coder encodeInteger:_layoutType forKey:@"NSKeyboardLayoutType"];
    [coder encodeInteger:_keyboardType forKey:@"NSKeyboardType"];
    [coder encodeObject:_identifier forKey:@"NSKeyboardLayoutIdentifier"];
    [coder encodeObject:_primaryLanguage forKey:@"NSPrimaryLanguage"];
    [coder encodeInteger:_flags forKey:@"NSFlags"];
    [coder encodeDouble:_time forKey:@"NSTimestamp"];
    [coder encodeObject:_keys forKey:@"NSCharacters"];
    [coder encodeObject:_ukeys forKey:@"NSCharactersIgnoringModifiers"];
}

- (instancetype)initWithCoder:(NSCoder *)coder {
    return [self initWithKeyboardLayoutType:[coder decodeIntegerForKey:@"NSKeyboardLayoutType"]
                               keyboardType:[coder decodeIntegerForKey:@"NSKeyboardType"]
                                 identifier:[coder decodeObjectOfClass:[NSString class] forKey:@"NSKeyboardLayoutIdentifier"]
                            primaryLanguage:[coder decodeObjectOfClass:[NSString class] forKey:@"NSPrimaryLanguage"]
                                      flags:[coder decodeIntegerForKey:@"NSFlags"]
                                  timestamp:[coder decodeDoubleForKey:@"NSTimestamp"]
                                 characters:[coder decodeObjectOfClass:[NSString class] forKey:@"NSCharacters"]
                charactersIgnoringModifiers:[coder decodeObjectOfClass:[NSString class]
                                                                forKey:@"NSCharactersIgnoringModifiers"]];
}

@end
