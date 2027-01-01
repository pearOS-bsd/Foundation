/* NSUserDefaults.m -- Foundation's part of NSUserDefaults.
 * Copyright (c) pearOS contributors.  BSD-2-Clause.
 *
 * As on macOS the class itself and its storage belong to CoreFoundation (the client of cfprefsd); Foundation adds
 * these methods as a category over CoreFoundation's preferences calls.  Behaviour compared with Apple's by
 * tests/parity (defaults section).  It replaces upstream's NSUserDefaults.m, which needs the instance variables of
 * darling-corefoundation's class.
 */
#import <Foundation/Foundation.h>
#include <CoreFoundation/CoreFoundation.h>

extern void _CFXPreferencesRegisterDefaultValues(CFDictionaryRef values);
extern void _CFXPreferencesReplaceValuesInNamedVolatileSource(CFStringRef name, CFDictionaryRef values);
extern CFDictionaryRef _CFXPreferencesCopyDictionaryForNamedVolatileSource(CFStringRef name);
extern void _CFXPreferencesRemoveNamedVolatileSource(CFStringRef name);
extern CFArrayRef _CFXPreferencesCopyVolatileSourceNames(void);
extern CFDictionaryRef _CFXPreferencesCopyDictionaryForSourceWithBundleID(CFStringRef application);
extern void _CFXPreferencesReplaceValuesInSourceWithBundleID(CFStringRef application, CFDictionaryRef values,
                                                             CFStringRef user, CFStringRef host);
extern CFDictionaryRef _CFPrefsCopyAppDictionary(CFStringRef application);

@interface NSUserDefaults (PearCoreFoundation)
- (void)_setIdentifier:(CFStringRef)identifier;
- (CFStringRef)_identifier;
@end

NSString *const NSGlobalDomain = @"NSGlobalDomain";
NSString *const NSArgumentDomain = @"NSArgumentDomain";
NSString *const NSRegistrationDomain = @"NSRegistrationDomain";
NSNotificationName const NSUserDefaultsSizeLimitExceededNotification = @"NSUserDefaultsSizeLimitExceededNotification";
NSNotificationName const NSUbiquitousUserDefaultsNoCloudAccountNotification = @"NSUbiquitousUserDefaultsNoCloudAccountNotification";
NSNotificationName const NSUbiquitousUserDefaultsDidChangeAccountsNotification = @"NSUbiquitousUserDefaultsDidChangeAccountsNotification";
NSNotificationName const NSUbiquitousUserDefaultsCompletedInitialSyncNotification = @"NSUbiquitousUserDefaultsCompletedInitialSyncNotification";
NSNotificationName const NSUserDefaultsDidChangeNotification = @"NSUserDefaultsDidChangeNotification";

static NSUserDefaults *standard;
static NSObject *standardLock;

@implementation NSUserDefaults (PearFoundation)

+ (void)load {
    standardLock = [NSObject new];
}

+ (NSUserDefaults *)standardUserDefaults {
    @synchronized(standardLock) {
        if (!standard) standard = [[NSUserDefaults alloc] initWithSuiteName:nil];
        return standard;
    }
}

// Finder puts its own subclass here
+ (void)setStandardUserDefaults:(NSUserDefaults *)defaults {
    @synchronized(standardLock) {
        [defaults retain];
        [standard release];
        standard = defaults;
    }
}

+ (void)resetStandardUserDefaults {
    @synchronized(standardLock) {
        [standard synchronize];
        [standard release];
        standard = nil;
    }
}

- (instancetype)init {
    return [self initWithSuiteName:nil];
}

- (instancetype)initWithSuiteName:(NSString *)suitename {
    // the application's own identifier and the global domain are no suite names
    if ([suitename isEqualToString:NSGlobalDomain] || (suitename && [suitename isEqualToString:[[NSBundle mainBundle] bundleIdentifier]])) {
        NSLog(@"Using your own bundle identifier or NSGlobalDomain as a suite name does not make sense and will not work.");
        [self release];
        return nil;
    }
    [self _setIdentifier:(CFStringRef)suitename];
    return self;
}

// the old initializer: preferences of a user's home, which only the current user can read here
- (instancetype)initWithUser:(NSString *)username {
    if (![username isEqualToString:NSUserName()]) {
        [self release];
        return nil;
    }
    return [self initWithSuiteName:nil];
}

- (id)objectForKey:(NSString *)defaultName {
    if (!defaultName) return nil;
    return [(id)CFPreferencesCopyAppValue((CFStringRef)defaultName, [self _identifier]) autorelease];
}

- (void)setObject:(id)value forKey:(NSString *)defaultName {
    if (!defaultName) {
        [NSException raise:NSInvalidArgumentException format:@"*** -[%@ setObject:forKey:]: Attempt to set a value with a nil key", [self class]];
    }
    if (value && !CFPropertyListIsValid((CFPropertyListRef)value, kCFPropertyListBinaryFormat_v1_0)) {
        [NSException raise:NSInvalidArgumentException format:@"Attempt to insert non-property list object %@ for key %@", value, defaultName];
    }
    CFPreferencesSetAppValue((CFStringRef)defaultName, (CFPropertyListRef)value, [self _identifier]);
    [[NSNotificationCenter defaultCenter] postNotificationName:NSUserDefaultsDidChangeNotification object:self];
}

- (void)removeObjectForKey:(NSString *)defaultName {
    [self setObject:nil forKey:defaultName];
}

- (NSString *)stringForKey:(NSString *)defaultName {
    id value = [self objectForKey:defaultName];
    if ([value isKindOfClass:[NSString class]]) return value;
    if ([value isKindOfClass:[NSNumber class]]) return [value stringValue];
    return nil;
}

- (NSArray *)arrayForKey:(NSString *)defaultName {
    id value = [self objectForKey:defaultName];
    return [value isKindOfClass:[NSArray class]] ? value : nil;
}

- (NSDictionary *)dictionaryForKey:(NSString *)defaultName {
    id value = [self objectForKey:defaultName];
    return [value isKindOfClass:[NSDictionary class]] ? value : nil;
}

- (NSData *)dataForKey:(NSString *)defaultName {
    id value = [self objectForKey:defaultName];
    return [value isKindOfClass:[NSData class]] ? value : nil;
}

- (NSArray *)stringArrayForKey:(NSString *)defaultName {
    NSArray *value = [self arrayForKey:defaultName];
    for (id item in value) {
        if (![item isKindOfClass:[NSString class]]) return nil;
    }
    return value;
}

- (NSInteger)integerForKey:(NSString *)defaultName {
    id value = [self objectForKey:defaultName];
    if ([value isKindOfClass:[NSNumber class]] || [value isKindOfClass:[NSString class]]) return [value integerValue];
    return 0;
}

- (float)floatForKey:(NSString *)defaultName {
    id value = [self objectForKey:defaultName];
    if ([value isKindOfClass:[NSNumber class]] || [value isKindOfClass:[NSString class]]) return [value floatValue];
    return 0;
}

- (double)doubleForKey:(NSString *)defaultName {
    id value = [self objectForKey:defaultName];
    if ([value isKindOfClass:[NSNumber class]] || [value isKindOfClass:[NSString class]]) return [value doubleValue];
    return 0;
}

- (BOOL)boolForKey:(NSString *)defaultName {
    id value = [self objectForKey:defaultName];
    if ([value isKindOfClass:[NSNumber class]] || [value isKindOfClass:[NSString class]]) return [value boolValue];
    return NO;
}

- (NSURL *)URLForKey:(NSString *)defaultName {
    id value = [self objectForKey:defaultName];
    if ([value isKindOfClass:[NSString class]]) return [NSURL fileURLWithPath:[value stringByExpandingTildeInPath]];
    if ([value isKindOfClass:[NSData class]]) {
        id url = [NSKeyedUnarchiver unarchiveObjectWithData:value];
        return [url isKindOfClass:[NSURL class]] ? url : nil;
    }
    return nil;
}

- (void)setInteger:(NSInteger)value forKey:(NSString *)defaultName {
    [self setObject:[NSNumber numberWithInteger:value] forKey:defaultName];
}

- (void)setFloat:(float)value forKey:(NSString *)defaultName {
    [self setObject:[NSNumber numberWithFloat:value] forKey:defaultName];
}

- (void)setDouble:(double)value forKey:(NSString *)defaultName {
    [self setObject:[NSNumber numberWithDouble:value] forKey:defaultName];
}

- (void)setBool:(BOOL)value forKey:(NSString *)defaultName {
    [self setObject:[NSNumber numberWithBool:value] forKey:defaultName];
}

- (void)setURL:(NSURL *)url forKey:(NSString *)defaultName {
    if (!url) {
        [self removeObjectForKey:defaultName];
    } else if ([url isFileURL]) {
        [self setObject:[[url path] stringByAbbreviatingWithTildeInPath] forKey:defaultName];
    } else {
        [self setObject:[NSKeyedArchiver archivedDataWithRootObject:url] forKey:defaultName];
    }
}

- (void)registerDefaults:(NSDictionary *)registrationDictionary {
    _CFXPreferencesRegisterDefaultValues((CFDictionaryRef)registrationDictionary);
}

- (BOOL)synchronize {
    return CFPreferencesAppSynchronize([self _identifier]);
}

- (NSDictionary *)dictionaryRepresentation {
    NSDictionary *d = [(id)_CFPrefsCopyAppDictionary([self _identifier]) autorelease];
    return d ? d : [NSDictionary dictionary];
}

- (void)addSuiteNamed:(NSString *)suiteName {
    CFPreferencesAddSuitePreferencesToApp([self _identifier], (CFStringRef)suiteName);
}

- (void)removeSuiteNamed:(NSString *)suiteName {
    CFPreferencesRemoveSuitePreferencesFromApp([self _identifier], (CFStringRef)suiteName);
}

- (BOOL)objectIsForcedForKey:(NSString *)key {
    return CFPreferencesAppValueIsForced((CFStringRef)key, [self _identifier]);
}

- (BOOL)objectIsForcedForKey:(NSString *)key inDomain:(NSString *)domain {
    return CFPreferencesAppValueIsForced((CFStringRef)key, (CFStringRef)domain);
}

- (NSArray *)volatileDomainNames {
    NSArray *names = [(id)_CFXPreferencesCopyVolatileSourceNames() autorelease];
    return names ? names : [NSArray array];
}

- (NSDictionary *)volatileDomainForName:(NSString *)domainName {
    NSDictionary *d = [(id)_CFXPreferencesCopyDictionaryForNamedVolatileSource((CFStringRef)domainName) autorelease];
    return d ? d : [NSDictionary dictionary];
}

- (void)setVolatileDomain:(NSDictionary *)domain forName:(NSString *)domainName {
    // macOS 26.7.2 replaces a domain that is there already (Finder sets NSArgumentDomain again)
    _CFXPreferencesReplaceValuesInNamedVolatileSource((CFStringRef)domainName, (CFDictionaryRef)domain);
}

- (void)removeVolatileDomainForName:(NSString *)domainName {
    _CFXPreferencesRemoveNamedVolatileSource((CFStringRef)domainName);
}

- (NSDictionary *)persistentDomainForName:(NSString *)domainName {
    return [(id)_CFXPreferencesCopyDictionaryForSourceWithBundleID((CFStringRef)domainName) autorelease];
}

- (void)setPersistentDomain:(NSDictionary *)domain forName:(NSString *)domainName {
    _CFXPreferencesReplaceValuesInSourceWithBundleID((CFStringRef)domainName, (CFDictionaryRef)domain,
                                                     kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    [[NSNotificationCenter defaultCenter] postNotificationName:NSUserDefaultsDidChangeNotification object:self];
}

- (void)removePersistentDomainForName:(NSString *)domainName {
    [self setPersistentDomain:nil forName:domainName];
}

// key-value coding on a defaults object reads and writes its keys
- (id)valueForKey:(NSString *)key {
    return [self objectForKey:key];
}

- (void)setValue:(id)value forKey:(NSString *)key {
    [self setObject:value forKey:key];
}

@end
