// SPDX-License-Identifier: BSD-2-Clause
// Functions AppKit's text services take from Foundation: the orthography flags and OSAGetSource.  The flag layout
// was read from macOS 26.7.2's Foundation (Zword); the script names, default and per-script languages and the
// script of each character were observed by calling Apple's functions with every input.
#import <Foundation/Foundation.h>
#include <dlfcn.h>

// script index (bits 27-31 of the flags) to ISO 15924 name
static NSString *const pearScripts[] = {
    nil, @"Zyyy", @"Jpan", @"Kore", @"Hans", @"Hant", @"Latn", @"Grek", @"Cyrl", @"Armn", @"Hebr", @"Arab", @"Deva",
    @"Beng", @"Guru", @"Gujr", @"Orya", @"Taml", @"Telu", @"Knda", @"Mlym", @"Sinh", @"Thai", @"Laoo", @"Tibt",
    @"Mymr", @"Geor", @"Ethi", @"Cher", @"Cans", @"Khmr", @"Mong",
};
// the language of a script with no language of its own in the flags
static NSString *const pearDefaultLanguages[] = {
    nil, nil, @"ja", @"ko", @"zh-Hans", @"zh-Hant", nil, @"el", nil, @"hy", @"he", nil, nil, @"bn", @"pa-Guru",
    @"gu", @"or", @"ta", @"te", @"kn", @"ml", @"si", @"th", @"lo", @"bo", @"my", @"ka", @"am", @"chr", @"iu-Cans",
    @"km", @"mn-Mong",
};
static NSString *const pearLatinLanguages[] = {
    @"en", @"fr", @"de", @"it", @"es", @"pt", @"nl", @"da", @"sv", @"nb", @"nn", @"af", @"is", @"fo", @"fy", @"lb",
    @"ca", @"eo", @"gl", @"ht", @"la", @"nap", @"oc", @"rm", @"scn", @"wa", @"br", @"cy", @"ga", @"gd", @"gv",
    @"kw", @"sq", @"bs", @"hr", @"cs", @"hu", @"pl", @"ro", @"sr-Latn", @"sk", @"sl", @"fi", @"et", @"lv", @"lt",
    @"se", @"eu", @"mt", @"tr", @"az-Latn", @"ba-Latn", @"ce-Latn", @"kk-Latn", @"ky-Latn", @"ku-Latn", @"tg-Latn",
    @"tt-Latn", @"tk-Latn", @"ug-Latn", @"uz-Latn", @"mn-Latn", @"bi", @"ceb", @"fj", @"haw", @"hil", @"hmn", @"id",
    @"ilo", @"jv", @"mad", @"mi", @"ms-Latn", @"su-Latn", @"fil", @"tet", @"tpi", @"to", @"vi", @"za-Latn", @"aa",
    @"ak", @"bm", @"ee", @"ff", @"ha-Latn", @"ig", @"kg", @"ki", @"kr-Latn", @"lg", @"ln", @"lu", @"mg", @"mos",
    @"nr", @"nso", @"ny", @"om", @"rn", @"rw", @"sn", @"so-Latn", @"st", @"ss", @"sw", @"tn", @"ts", @"tzm-Latn",
    @"wo", @"xh", @"yo", @"zu", @"ay", @"cr-Latn", @"gn", @"iu-Latn", @"kl", @"nv", @"oj-Latn", @"qu",
};
static NSString *const pearCyrillicLanguages[] = {
    @"ru", @"uk", @"bg", @"be", @"bs-Cyrl", @"mk", @"sr-Cyrl", @"az-Cyrl", @"ba-Cyrl", @"ce-Cyrl", @"kk",
    @"ky-Cyrl", @"ku-Cyrl", @"tg-Cyrl", @"tt-Cyrl", @"tk-Cyrl", @"ug-Cyrl", @"uz-Cyrl", @"cv-Cyrl", @"mn-Cyrl",
};
static NSString *const pearArabicLanguages[] = {
    @"ar", @"fa", @"ur", @"pa-Arab", @"ps", @"sd-Arab", @"ks-Arab", @"bal-Arab", @"brh-Arab", @"doi-Arab",
    @"skr-Arab", @"ms-Arab", @"az-Arab", @"ba-Arab", @"ce-Arab", @"kk-Arab", @"ky-Arab", @"ku-Arab", @"tg-Arab",
    @"tt-Arab", @"tk-Arab", @"ug-Arab", @"uz-Arab", @"ha-Arab", @"kr-Arab", @"so-Arab", @"tzm-Arab", @"ars-Arab",
};
static NSString *const pearDevanagariLanguages[] = {
    @"hi", @"mr", @"sa", @"sd-Deva", @"ks-Deva", @"ne-Deva", @"bh-Deva", @"brx-Deva", @"doi-Deva", @"kok-Deva",
    @"mag-Deva", @"mai-Deva", @"raj-Deva", @"skr-Deva",
};

// runs of UTF-16 code units with one script index
static const struct { unichar last; uint8_t script; } pearScriptRanges[] = {
    {0x0026, 1}, {0x0027, 0}, {0x002b, 1}, {0x002e, 0}, {0x0040, 1}, {0x005a, 6}, {0x0060, 1}, {0x007a, 6},
    {0x00ac, 1}, {0x00ad, 0}, {0x00bf, 1}, {0x00d6, 6}, {0x00d7, 1}, {0x00f6, 6}, {0x00f7, 1}, {0x02af, 6},
    {0x036f, 0}, {0x03ff, 7}, {0x052f, 8}, {0x058f, 9}, {0x05ff, 10}, {0x06ff, 11}, {0x08ff, 1}, {0x0963, 12},
    {0x0965, 0}, {0x097f, 12}, {0x09ff, 13}, {0x0a7f, 14}, {0x0aff, 15}, {0x0b7f, 16}, {0x0bff, 17}, {0x0c7f, 18},
    {0x0cff, 19}, {0x0d7f, 20}, {0x0dff, 21}, {0x0e7f, 22}, {0x0eff, 23}, {0x0fff, 24}, {0x109f, 25}, {0x10ff, 26},
    {0x11ff, 3}, {0x139f, 27}, {0x13ff, 28}, {0x167f, 29}, {0x177f, 1}, {0x17ff, 30}, {0x18af, 31}, {0x1cff, 1},
    {0x1d25, 6}, {0x1d2a, 7}, {0x1d2b, 8}, {0x1d6a, 0}, {0x1d9a, 6}, {0x1dff, 0}, {0x1eff, 6}, {0x1fff, 7},
    {0x200b, 1}, {0x2011, 0}, {0x2018, 1}, {0x2019, 0}, {0x2029, 1}, {0x202e, 0}, {0x205f, 1}, {0x209f, 0},
    {0x20cf, 1}, {0x20ff, 0}, {0x2c5f, 1}, {0x2c7f, 6}, {0x2e7f, 1}, {0x312f, 2}, {0x318f, 3}, {0x9fff, 2},
    {0xa6ff, 1}, {0xa71f, 0}, {0xa7ff, 6}, {0xa95f, 1}, {0xa97f, 3}, {0xabff, 1}, {0xd7ff, 3}, {0xf8ff, 1},
    {0xfaff, 2}, {0xfb06, 6}, {0xfb12, 1}, {0xfb17, 9}, {0xfb1c, 1}, {0xfb4f, 10}, {0xfdff, 11}, {0xfe0f, 0},
    {0xfe6f, 2}, {0xfefe, 11}, {0xfeff, 0}, {0xff9f, 2}, {0xffdf, 3}, {0xfffb, 2}, {0xffff, 1},
};

// The index of a language in the flags: two for the first of each table.  The numbers outside add a base per script.
enum { pearLatinBase = 4, pearCyrillicBase = 0x7e, pearArabicBase = 0x9e, pearDevanagariBase = 0xbe };

#define PEAR_COUNT(a) (sizeof a / sizeof a[0])

NSUInteger NSOrthographyFlagsForScriptAndOrthographyIndexes(NSUInteger script, NSUInteger latin, NSUInteger cyrillic,
                                                            NSUInteger arabic, NSUInteger devanagari, NSUInteger other)
{
    if (script - 1 >= 31 || other > 31 || other == 11 || other == 12 || other == 8 || other == script || other == 6 ||
        (script == 6 && latin == 0) || (script == 8 && cyrillic == 0) || (script == 11 && arabic == 0) ||
        (script == 12 && devanagari == 0))
        return 0;
    NSUInteger values[4] = {latin, cyrillic, arabic, devanagari};
    static const NSUInteger base[4] = {pearLatinBase, pearCyrillicBase, pearArabicBase, pearDevanagariBase};
    static const NSUInteger last[4] = {0x7f, 0x93, 0xbb, 0xcd};
    for (int i = 0; i < 4; i++) {
        if (values[i] < 2)
            continue;
        if (values[i] < base[i] + 2 || values[i] > last[i])
            return 0;
        values[i] -= base[i];
    }
    return (uint32_t)(values[0] + (values[1] << 8) + (values[2] << 13) + (values[3] << 18) + (other << 22) + (script << 27));
}

void NSOrthographyGetScriptAndOrthographyIndexesForFlags(uint32_t flags, NSUInteger *script, NSUInteger *latin,
                                                         NSUInteger *cyrillic, NSUInteger *arabic,
                                                         NSUInteger *devanagari, NSUInteger *other)
{
    if (script)
        *script = flags >> 27;
    if (other)
        *other = (flags >> 22) & 0x1f;
    NSUInteger v = flags & 0xff;
    if (latin) {
        NSUInteger x = v < 0x7c ? v : 1;
        *latin = x < 2 ? x : x + pearLatinBase;
    }
    if (cyrillic) {
        v = (flags >> 8) & 0x1f;
        v = v < 0x16 ? v : 1;
        *cyrillic = v < 2 ? v : v + pearCyrillicBase;
    }
    if (arabic) {
        v = (flags >> 13) & 0x1f;
        v = v < 0x1e ? v : 1;
        *arabic = v < 2 ? v : v + pearArabicBase;
    }
    if (devanagari) {
        v = (flags >> 18) & 0xf;
        *devanagari = v < 2 ? v : v + pearDevanagariBase;
    }
}

NSString *NSOrthographyDominantScriptForFlags(uint32_t flags)
{
    return pearScripts[flags >> 27];
}

NSString *NSOrthographyDominantLanguageForFlags(uint32_t flags)
{
    NSUInteger script = flags >> 27, value;
    NSString *const *table;
    NSUInteger count;
    switch (script) {
    case 0: return nil;
    case 1: return @"und";
    case 6: value = flags & 0xff; table = pearLatinLanguages; count = PEAR_COUNT(pearLatinLanguages); break;
    case 8: value = (flags >> 8) & 0x1f; table = pearCyrillicLanguages; count = PEAR_COUNT(pearCyrillicLanguages); break;
    case 11: value = (flags >> 13) & 0x1f; table = pearArabicLanguages; count = PEAR_COUNT(pearArabicLanguages); break;
    case 12: value = (flags >> 18) & 0xf; table = pearDevanagariLanguages; count = PEAR_COUNT(pearDevanagariLanguages); break;
    default: return pearDefaultLanguages[script];
    }
    if (value == 1)
        return @"und";
    return value >= 2 && value - 2 < count ? table[value - 2] : nil;
}

static NSUInteger pearLanguageIndex(NSString *language, NSString *const *table, NSUInteger count, NSUInteger base)
{
    if ([language isEqual:@"und"])
        return 1;
    for (NSUInteger i = 0; i < count; i++)
        if ([table[i] isEqual:language])
            return i + 2 + base;
    return NSNotFound;
}

static NSUInteger pearScriptNamed(NSString *name)
{
    for (NSUInteger i = 1; i < 32; i++)
        if ([pearScripts[i] isEqual:name])
            return i;
    return NSNotFound;
}

uint32_t NSOrthographyFlagsForDominantScriptAndLanguageMap(NSString *script, NSDictionary *map)
{
    NSUInteger dominant = pearScriptNamed(script);
    if (dominant - 1 >= 31)
        return 0;
    NSString *names[4] = {@"Latn", @"Cyrl", @"Arab", @"Deva"};
    NSArray *lists[4];
    for (int i = 0; i < 4; i++) {
        lists[i] = [map objectForKey:names[i]];
        if (lists[i] && [lists[i] count] != 1)
            return 0;
    }
    NSArray *own = [map objectForKey:script];
    if (own && [own count] != 1)
        return 0;
    if (own && dominant != 6 && dominant != 8 && dominant != 11 && dominant != 12 &&
        ![[own objectAtIndex:0] isEqual:pearDefaultLanguages[dominant]])
        return 0;
    NSString *extra = nil;
    for (NSString *key in map) {
        if ([key isEqual:script] || [key isEqual:names[0]] || [key isEqual:names[1]] || [key isEqual:names[2]] ||
            [key isEqual:names[3]])
            continue;
        if (extra)
            return 0;
        extra = key;
    }
    NSUInteger other = 0;
    if (extra) {
        NSArray *list = [map objectForKey:extra];
        other = pearScriptNamed(extra);
        if ([list count] != 1 || other == NSNotFound || ![[list objectAtIndex:0] isEqual:pearDefaultLanguages[other]])
            return 0;
    }
    static const NSUInteger scripts[4] = {6, 8, 11, 12};
    static const NSUInteger base[4] = {pearLatinBase, pearCyrillicBase, pearArabicBase, pearDevanagariBase};
    NSString *const *tables[4] = {pearLatinLanguages, pearCyrillicLanguages, pearArabicLanguages, pearDevanagariLanguages};
    NSUInteger counts[4] = {PEAR_COUNT(pearLatinLanguages), PEAR_COUNT(pearCyrillicLanguages),
                            PEAR_COUNT(pearArabicLanguages), PEAR_COUNT(pearDevanagariLanguages)};
    NSUInteger index[4];
    for (int i = 0; i < 4; i++)
        index[i] = lists[i] ? pearLanguageIndex([lists[i] objectAtIndex:0], tables[i], counts[i], base[i])
                            : dominant == scripts[i];
    return (uint32_t)NSOrthographyFlagsForScriptAndOrthographyIndexes(dominant, index[0], index[1], index[2], index[3], other);
}

NSUInteger NSOrthographyScriptIndexForCharacters(const unichar *characters, NSUInteger length, NSUInteger *counts)
{
    NSUInteger dominant = 0;
    for (NSUInteger i = 0; i < length; i++) {
        unichar c = characters[i];
        NSUInteger script;
        if (c >= 0xd800 && c <= 0xdbff && i + 1 < length && (characters[i + 1] & 0xfc00) == 0xdc00) {
            // supplementary planes: the ideographs of plane 2 count as Japanese, everything else as common
            script = ((((uint32_t)c << 10) + 0xfc00) & 0x1f0000) == 0x20000 ? 2 : 1;
            i++;
        } else {
            NSUInteger low = 0, high = PEAR_COUNT(pearScriptRanges) - 1;
            while (low < high) {
                NSUInteger middle = (low + high) / 2;
                if (c <= pearScriptRanges[middle].last)
                    high = middle;
                else
                    low = middle + 1;
            }
            script = pearScriptRanges[low].script;
        }
        if (counts)
            counts[script]++;
        if (script)
            dominant = !dominant || dominant == script ? script : 1;
    }
    return dominant ? dominant : 1;
}

// OpenScripting's function, linked when first asked for, as macOS does
int32_t _NS_OSAGetSource(void *component, uint32_t script, uint32_t type, void *result)
{
    static int32_t (*function)(void *, uint32_t, uint32_t, void *);
    if (!function) {
        void *library = dlopen("/System/Library/Frameworks/Carbon.framework/Versions/A/Frameworks/"
                               "OpenScripting.framework/Versions/A/OpenScripting", RTLD_LAZY);
        function = library ? dlsym(library, "OSAGetSource") : NULL;
    }
    return function ? function(component, script, type, result) : -1750; // errOSASystemError
}
