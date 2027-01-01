//
//  NSOrthography.m
//  Foundation
//
//  Copyright (c) 2014 Apportable. All rights reserved.
//

#import <Foundation/NSOrthography.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSCoder.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSSet.h>
#import <Foundation/NSString.h>
#import "NSObjectInternal.h"

// pearOS: the flags are 32 bits, as on macOS; ours/port/src/PearTextServices.m reads and makes them
typedef uint32_t NSOrthographyFlags;
extern NSString *NSOrthographyDominantScriptForFlags(uint32_t flags);
extern NSString *NSOrthographyDominantLanguageForFlags(uint32_t flags);
extern uint32_t NSOrthographyFlagsForDominantScriptAndLanguageMap(NSString *script, NSDictionary *map);

@interface NSComplexOrthography : NSOrthography
{
    NSString *_dominantScript;
    NSDictionary *_languageMap;
    NSOrthographyFlags _orthographyFlags;
}

+ (void)initialize;
- (id)initWithDominantScript:(NSString *)script languageMap:(NSDictionary *)map;
- (NSOrthographyFlags)orthographyFlags;
- (NSDictionary *)languageMap;
- (NSString *)dominantScript;
- (void)dealloc;

@end

@implementation NSOrthography

+ (void)initialize
{

}

+ (BOOL)supportsSecureCoding
{
    return YES;
}

+ (id)allocWithZone:(NSZone *)zone
{
    if (self == [NSOrthography class])
    {
        return [NSComplexOrthography allocWithZone:zone];
    }
    else
    {
        return [super allocWithZone:zone];
    }
}

+ (id)orthographyWithDominantScript:(NSString *)script languageMap:(NSDictionary *)map
{
    return [[[self alloc] initWithDominantScript:script languageMap:map] autorelease];
}

- (id)initWithDominantScript:(NSString *)script languageMap:(NSDictionary *)map
{
    NSRequestConcreteImplementation();
    [self release];
    return nil;
}

- (NSArray *)allLanguages
{
    NSArray *scripts = [self allScripts];
    NSMutableArray *langs = [[NSMutableArray alloc] initWithCapacity:[scripts count]];
    for (NSString *script in scripts)
    {
        NSArray *scriptLangs = [self languagesForScript:script];
        for (NSString *language in scriptLangs)
        {
            if (![langs containsObject:language])
            {
                [langs addObject:language];
            }
        }
    }
    return langs;
}

- (NSArray *)allScripts
{
    if (![self dominantScript])
        return [NSArray array];
    NSArray *scripts = [[self languageMap] allKeys];
    NSMutableArray *all = [[NSMutableArray alloc] initWithArray:scripts];
    NSString *dominant = [self dominantScript];
    // ensure dominant is the first script (even for subclassers)
    [all removeObject:dominant];
    [all insertObject:dominant atIndex:0];
    return [all autorelease];
}

- (NSString *)dominantLanguage
{
    return [self dominantLanguageForScript:[self dominantScript]];
}

- (NSString *)dominantLanguageForScript:(NSString *)script
{
    NSString *dominant = nil;
    NSArray *languages = [self languagesForScript:script];
    if ([languages count] > 0)
    {
        dominant = [languages objectAtIndex:0];
    }
    return dominant;
}

- (NSArray *)languagesForScript:(NSString *)script
{
    return [[self languageMap] objectForKey:script];
}

- (NSOrthographyFlags)orthographyFlags
{
    // TODO: this is incorrect... (what is it used for?)
    return 0;
}

- (NSDictionary *)languageMap
{
    NSRequestConcreteImplementation();
    return nil;
}

- (NSString *)dominantScript
{
    NSRequestConcreteImplementation();
    return nil;
}

- (BOOL)isEqual:(id)other
{
    if (self == other)
    {
        return YES;
    }
    if (![other isKindOfClass:[NSOrthography class]])
    {
        return NO;
    }
    if (![[self dominantScript] isEqualToString:[other dominantScript]])
    {
        return NO;
    }
    if (![[self languageMap] isEqual:[other languageMap]])
    {
        return NO;
    }
    return YES;
}

- (NSUInteger)hash
{
    NSUInteger flags = [self orthographyFlags];
    return flags ? flags : [[self dominantScript] hash] ^ [[self languageMap] hash];
}

- (NSString *)description
{
    NSString *script = [self dominantScript];
    NSArray *languages = [self languagesForScript:script];
    NSString *language = [self dominantLanguage];
    if ([languages count] == 2)
        language = [NSString stringWithFormat:@"%@ and %@", language, [languages objectAtIndex:1]];
    else if ([languages count] > 2)
        language = [NSString stringWithFormat:@"%@ and %lu other languages", language, (unsigned long)[languages count] - 1];
    NSUInteger all = [[self allScripts] count], others = all ? all - 1 : 0;
    NSString *rest = others == 0 ? @""
        : others == 1 ? [NSString stringWithFormat:@", plus %@", [[self allScripts] objectAtIndex:1]]
                      : [NSString stringWithFormat:@", plus %lu other scripts", (unsigned long)others];
    return [NSString stringWithFormat:@"<%@: %p>{%@->%@%@}", [self class], self, script, language, rest];
}

- (id)copyWithZone:(NSZone *)zone
{
    return [self retain];
}

- (void)encodeWithCoder:(NSCoder *)coder
{
    NSRequestConcreteImplementation();
}

- (id)initWithCoder:(NSCoder *)coder
{
    NSRequestConcreteImplementation();
    [self release];
    return nil;
}

@end

@interface NSSimpleOrthography : NSOrthography
{
    NSOrthographyFlags _orthographyFlags;
}

+ (void)initialize;
+ (id)orthographyWithFlags:(NSOrthographyFlags)flags;
- (id)initWithDominantScript:(NSString *)script languageMap:(NSDictionary *)map;
- (id)initWithFlags:(NSOrthographyFlags)flags;
- (NSArray *)allLanguages;
- (NSArray *)allScripts;
- (NSString *)dominantLanguage;
- (NSString *)dominantLanguageForScript:(NSString *)script;
- (NSArray *)languagesForScript:(NSString *)script;
- (NSOrthographyFlags)orthographyFlags;
- (NSDictionary *)languageMap;
- (NSString *)dominantScript;
- (id)initWithCoder:(NSCoder *)coder;
- (void)encodeWithCoder:(NSCoder *)coder;
- (Class)classForCoder;

@end


// pearOS: an orthography that is only its flags: one language for each of Latn, Cyrl, Arab and Deva, and one more
// script with its usual language
static const struct { uint32_t script, mask; } simpleFields[] = {
    {6, 0xffu}, {8, 0x1fu << 8}, {11, 0x1fu << 13}, {12, 0xfu << 18},
};

@implementation NSSimpleOrthography

+ (BOOL)supportsSecureCoding
{
    return YES;
}

+ (id)orthographyWithFlags:(NSOrthographyFlags)flags
{
    return [[[self alloc] initWithFlags:flags] autorelease];
}

- (id)initWithFlags:(NSOrthographyFlags)flags
{
    if (flags == 0)
    {
        [self release];
        [NSException raise:NSInvalidArgumentException format:@"Invalid orthographyFlags=0 in -[NSSimpleOrthography initWithFlags:]"];
    }
    if ((self = [super init]))
        _orthographyFlags = flags;
    return self;
}

- (NSOrthographyFlags)orthographyFlags
{
    return _orthographyFlags;
}

- (NSString *)dominantScript
{
    return NSOrthographyDominantScriptForFlags(_orthographyFlags);
}

// the scripts of the flags, the dominant one first
- (NSArray *)pearScriptsAndLanguages:(NSMutableDictionary *)map
{
    uint32_t flags = _orthographyFlags, dominant = flags >> 27, other = (flags >> 22) & 0x1f;
    NSMutableArray *order = [NSMutableArray array];
    BOOL tabled = NO;
    for (int i = 0; i < 4; i++)
    {
        uint32_t script = simpleFields[i].script, field = flags & simpleFields[i].mask;
        tabled |= script == dominant;
        if (!field)
            continue;
        uint32_t one = script << 27 | field;
        NSString *name = NSOrthographyDominantScriptForFlags(one);
        NSString *language = NSOrthographyDominantLanguageForFlags(one);
        [map setObject:[NSArray arrayWithObject:language ? language : @"und"] forKey:name];
        [order insertObject:name atIndex:script == dominant ? 0 : [order count]];
    }
    uint32_t more[2] = { tabled ? 0 : dominant, other };
    for (int i = 0; i < 2; i++)
    {
        if (!more[i])
            continue;
        NSString *name = NSOrthographyDominantScriptForFlags(more[i] << 27);
        NSString *language = NSOrthographyDominantLanguageForFlags(more[i] << 27);
        if (!name || !language)
            continue;
        [map setObject:[NSArray arrayWithObject:language] forKey:name];
        [order insertObject:name atIndex:i == 0 ? 0 : [order count]];
    }
    return order;
}

- (NSDictionary *)languageMap
{
    NSMutableDictionary *map = [NSMutableDictionary dictionary];
    [self pearScriptsAndLanguages:map];
    return map;
}

- (NSArray *)allScripts
{
    return [self pearScriptsAndLanguages:[NSMutableDictionary dictionary]];
}

- (Class)classForCoder
{
    return [NSSimpleOrthography class];
}

- (void)encodeWithCoder:(NSCoder *)coder
{
    [coder encodeInt64:_orthographyFlags forKey:@"NSOrthographyFlags"];
}

- (id)initWithCoder:(NSCoder *)coder
{
    uint32_t flags = (uint32_t)[coder decodeInt64ForKey:@"NSOrthographyFlags"];
    if (!flags)
    {
        [self release];
        return nil;
    }
    return [self initWithFlags:flags];
}

@end

@implementation NSComplexOrthography

+ (BOOL)supportsSecureCoding
{
    return YES;
}

- (id)initWithDominantScript:(NSString *)script languageMap:(NSDictionary *)map
{
    self = [super init];
    if (self)
    {
        _dominantScript = [script copy];
        _languageMap = [map copy];
        _orthographyFlags = NSOrthographyFlagsForDominantScriptAndLanguageMap(script, map);
    }
    return self;
}

- (void)dealloc
{
    [_dominantScript release];
    [_languageMap release];
    [super dealloc];
}

- (NSString *)dominantScript
{
    return _dominantScript;
}

- (NSDictionary *)languageMap
{
    return _languageMap;
}

- (NSOrthographyFlags)orthographyFlags
{
    return _orthographyFlags;
}

- (Class)classForCoder
{
    return [NSOrthography class];
}

- (void)encodeWithCoder:(NSCoder *)coder
{
    [coder encodeObject:_dominantScript forKey:@"NSDominantScript"];
    [coder encodeObject:_languageMap forKey:@"NSLanguageMap"];
}

- (id)initWithCoder:(NSCoder *)coder
{
    NSString *script = nil;
    NSDictionary *map = nil;
    if ([coder allowsKeyedCoding])
    {
        script = [coder decodeObjectOfClass:[NSString class] forKey:@"NSDominantScript"];
        map = [coder decodeObjectOfClasses:[NSSet setWithObjects:[NSDictionary class], [NSArray class], [NSString class], nil] forKey:@"NSLanguageMap"];
    }
    // Archived property-list values are not checked against the classes passed to
    // -decodeObjectOfClass(es):forKey:, so their types are checked here.
    BOOL valid = [script isKindOfClass:[NSString class]] && [map isKindOfClass:[NSDictionary class]];
    if (valid)
    {
        for (id key in map)
        {
            id languages = [map objectForKey:key];
            if (![key isKindOfClass:[NSString class]] || ![languages isKindOfClass:[NSArray class]])
            {
                valid = NO;
                break;
            }
            for (id language in languages)
            {
                if (![language isKindOfClass:[NSString class]])
                {
                    valid = NO;
                    break;
                }
            }
        }
    }
    if (!valid)
    {
        [self release];
        return nil;
    }
    return [self initWithDominantScript:script languageMap:map];
}

@end
