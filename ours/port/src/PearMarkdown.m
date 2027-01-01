// SPDX-License-Identifier: BSD-2-Clause
// Markdown parsing of NSAttributedString, over libcmark-gfm as macOS does it (Foundation links
// /usr/lib/libcmark-gfm.dylib).  The attributes, identities and positions are those observed on macOS 26.7.2.
// The class is the one upstream/darling-foundation's NSAttributedStringMarkdown.m looks up.
#import <Foundation/Foundation.h>
#include <ctype.h>
#include "cmark-gfm.h"
#include "cmark-gfm-core-extensions.h"

@interface _DarlingFoundationMarkdownParser : NSObject
@end

// attributes of the inline level that a node adds to what is inside it
enum { Emphasized = 1, Strong = 2, Code = 4, Strikethrough = 32, SoftBreak = 64, LineBreak = 128,
       InlineHTML = 256, BlockHTML = 512 };

typedef struct {
    NSMutableAttributedString *result;
    NSString *languageCode;
    NSURL *baseURL;
    BOOL extended, positions, inlineOnly, raw;
    NSInteger identity;
    NSError *error;
} Walk;

// NSAttributedString stops at a bad inline attribute; the Swift initializers go on without it
static BOOL stopped(Walk *w) {
    return w->error && !w->raw;
}

static NSString *string(const char *s) {
    return s ? [NSString stringWithUTF8String:s] : @"";
}

// what cmark leaves as it was written (spaces, letters beyond ASCII) is percent encoded, escapes stay
static NSURL *destination(NSString *target, NSURL *base) {
    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:
        @"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~:/?#[]@!$&'()*+,;=%"];
    NSString *encoded = [target stringByAddingPercentEncodingWithAllowedCharacters:allowed];
    return encoded.length ? [NSURL URLWithString:encoded relativeToURL:base] : nil;
}

static NSDictionary *sourcePosition(cmark_node *first, cmark_node *last) {
    NSAttributedStringMarkdownSourcePosition *p = [[[NSAttributedStringMarkdownSourcePosition alloc]
        initWithStartLine:cmark_node_get_start_line(first) startColumn:cmark_node_get_start_column(first)
                  endLine:cmark_node_get_end_line(last) endColumn:cmark_node_get_end_column(last)] autorelease];
    return [NSDictionary dictionaryWithObject:p forKey:@"NSMarkdownSourcePosition"];
}

static void emit(Walk *w, NSString *text, NSDictionary *attributes, NSUInteger inlineIntent) {
    if (!text.length) {
        return;
    }
    NSMutableDictionary *d = [NSMutableDictionary dictionaryWithDictionary:attributes];
    if (inlineIntent) {
        [d setObject:[NSNumber numberWithUnsignedInteger:inlineIntent] forKey:@"NSInlinePresentationIntent"];
    }
    if (w->languageCode) {
        [d setObject:w->languageCode forKey:@"NSLanguage"];
    }
    NSAttributedString *piece = [[NSAttributedString alloc] initWithString:text attributes:d];
    [w->result appendAttributedString:piece];
    [piece release];
}

// the plain text of a link or an image: what it contains, without its formatting and without the soft breaks
static void plainText(cmark_node *node, NSMutableString *text) {
    for (cmark_node *c = cmark_node_first_child(node); c; c = cmark_node_next(c)) {
        const char *literal = cmark_node_get_literal(c);
        if (cmark_node_first_child(c)) {
            plainText(c, text);
        } else if (cmark_node_get_type(c) == CMARK_NODE_LINEBREAK) {
            [text appendString:@"\n"];
        } else if (literal) {
            [text appendString:string(literal)];
        }
    }
}

// The JSON5 that inline attributes are written in (upstream's NSJSONSerialization reads only JSON): nil for what is
// not well formed.
typedef struct {
    const char *p;
} Text;

static void blank(Text *t) {
    while (*t->p && isspace((unsigned char)*t->p)) {
        t->p++;
    }
}

static NSString *quoted(Text *t) {
    char quote = *t->p++;
    NSMutableData *bytes = [NSMutableData data];
    while (*t->p && *t->p != quote) {
        char c = *t->p++;
        if (c == '\\' && *t->p) {
            c = *t->p++;
            const char *escapes = "n\nt\tr\rb\bf\f";
            for (int i = 0; escapes[i]; i += 2) {
                if (escapes[i] == c) {
                    c = escapes[i + 1];
                    break;
                }
            }
        }
        [bytes appendBytes:&c length:1];
    }
    if (*t->p != quote) {
        return nil;
    }
    t->p++;
    return [[[NSString alloc] initWithData:bytes encoding:NSUTF8StringEncoding] autorelease];
}

static NSString *word(Text *t) {
    const char *start = t->p;
    while (*t->p && (isalnum((unsigned char)*t->p) || strchr("_$.+-", *t->p))) {
        t->p++;
    }
    return t->p == start ? nil : [[[NSString alloc] initWithBytes:start length:t->p - start encoding:NSUTF8StringEncoding] autorelease];
}

static id value(Text *t, int depth);

// the members after an opening brace or bracket; keys is nil for an array
static id members(Text *t, int depth, char closing) {
    NSMutableArray *array = closing == ']' ? [NSMutableArray array] : nil;
    NSMutableDictionary *object = array ? nil : [NSMutableDictionary dictionary];
    for (;;) {
        blank(t);
        if (*t->p == closing) {
            t->p++;
            return array ? (id)array : (id)object;
        }
        NSString *key = nil;
        if (object) {
            key = *t->p == '"' || *t->p == '\'' ? quoted(t) : word(t);
            blank(t);
            if (!key || *t->p++ != ':') {
                return nil;
            }
        }
        id v = value(t, depth + 1);
        if (!v) {
            return nil;
        }
        if (array) {
            [array addObject:v];
        } else if (![object objectForKey:key]) {
            [object setObject:v forKey:key];
        }
        blank(t);
        if (*t->p == ',') {
            t->p++;
        } else if (*t->p != closing) {
            return nil;
        }
    }
}

static id value(Text *t, int depth) {
    blank(t);
    if (depth > 64) {
        return nil;
    }
    if (*t->p == '{' || *t->p == '[') {
        char closing = *t->p++ == '{' ? '}' : ']';
        return members(t, depth, closing);
    }
    if (*t->p == '"' || *t->p == '\'') {
        return quoted(t);
    }
    NSString *w = word(t);
    if (!w) {
        return nil;
    }
    if ([w isEqualToString:@"true"] || [w isEqualToString:@"false"]) {
        return [NSNumber numberWithBool:[w isEqualToString:@"true"]];
    }
    if ([w isEqualToString:@"null"]) {
        return [NSNull null];
    }
    const char *c = w.UTF8String;
    char *end = NULL;
    long long integer = strtoll(c, &end, strstr(c, "0x") ? 16 : 10);
    if (!*end) {
        return [NSNumber numberWithLongLong:integer];
    }
    double real = strtod(c, &end);
    return *end ? nil : [NSNumber numberWithDouble:real];
}

// ^[text](key: value, ...): the parenthesis is the inside of a JSON5 object
static NSDictionary *extendedAttributes(Walk *w, const char *source) {
    Text t = { [[NSString stringWithFormat:@"%s}", source ? source : ""] UTF8String] };
    NSDictionary *object = members(&t, 0, '}');
    blank(&t);
    if (!object || *t.p) {
        w->error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileReadCorruptFileError userInfo:nil];
        return nil;
    }
    // the Swift initializers decode the values by their attribute scope: they ask for them as written
    if (w->raw) {
        return [NSDictionary dictionaryWithObject:object forKey:@"PearRawMarkdownAttributes"];
    }
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    for (NSString *key in object) {
        id value = [object objectForKey:key];
        if ([key isEqualToString:@"link"] && [value isKindOfClass:[NSString class]]) {
            NSURL *url = [NSURL URLWithString:value];
            if (url) {
                [d setObject:url forKey:@"NSLink"];
            }
        } else if ([key isEqualToString:@"inflect"]) {
            [d setObject:value forKey:@"NSInflect"];
        } else if ([key isEqualToString:@"languageIdentifier"]) {
            [d setObject:value forKey:@"NSLanguage"];
        } else if ([key isEqualToString:@"morphology"] && [value isKindOfClass:[NSDictionary class]]) {
            NSMorphology *m = [[[NSMorphology alloc] init] autorelease];
            static NSString *const numbers[] = { @"one", @"zero", @"two", @"few", @"many" };
            static NSString *const parts[] = { @"determiner", @"pronoun", @"letter", @"adverb", @"particle", @"adjective",
                                               @"adposition", @"verb", @"noun", @"conjunction", @"numeral",
                                               @"interjection", @"preposition", @"abbreviation" };
            static NSString *const genders[] = { @"feminine", @"masculine", @"neuter" };
            for (NSUInteger i = 0; i < 5; i++) {
                if ([[value objectForKey:@"number"] isEqual:numbers[i]]) {
                    m.number = i + 1;
                }
            }
            for (NSUInteger i = 0; i < 14; i++) {
                if ([[value objectForKey:@"partOfSpeech"] isEqual:parts[i]]) {
                    m.partOfSpeech = i + 1;
                }
            }
            for (NSUInteger i = 0; i < 3; i++) {
                if ([[value objectForKey:@"grammaticalGender"] isEqual:genders[i]]) {
                    m.grammaticalGender = i + 1;
                }
            }
            [d setObject:m forKey:@"NSMorphology"];
        } else {
            [d setObject:value forKey:key];
        }
    }
    return d;
}

static void inlines(Walk *w, cmark_node *node, NSDictionary *block, NSUInteger intent) {
    for (cmark_node *c = cmark_node_first_child(node); c && !stopped(w); c = cmark_node_next(c)) {
        NSMutableDictionary *d = [NSMutableDictionary dictionaryWithDictionary:block];
        const char *type = cmark_node_get_type_string(c);
        NSUInteger inner = intent;
        if (w->positions && cmark_node_get_start_line(c)) {
            [d addEntriesFromDictionary:sourcePosition(c, c)];
        }
        switch (cmark_node_get_type(c)) {
        case CMARK_NODE_TEXT:
            emit(w, string(cmark_node_get_literal(c)), d, intent);
            break;
        case CMARK_NODE_SOFTBREAK:
            [d removeObjectForKey:@"NSMarkdownSourcePosition"];
            emit(w, @" ", d, intent | SoftBreak);
            break;
        case CMARK_NODE_LINEBREAK:
            [d removeObjectForKey:@"NSMarkdownSourcePosition"];
            emit(w, @"\n", d, intent | LineBreak);
            break;
        case CMARK_NODE_CODE:
            emit(w, string(cmark_node_get_literal(c)), d, intent | Code);
            break;
        case CMARK_NODE_HTML_INLINE:
            emit(w, string(cmark_node_get_literal(c)), d, intent | InlineHTML);
            break;
        case CMARK_NODE_EMPH:
            inlines(w, c, block, intent | Emphasized);
            break;
        case CMARK_NODE_STRONG:
            inlines(w, c, block, intent | Strong);
            break;
        case CMARK_NODE_LINK:
        case CMARK_NODE_IMAGE: {
            BOOL image = cmark_node_get_type(c) == CMARK_NODE_IMAGE;
            NSMutableString *text = [NSMutableString string];
            // its position: from the first to the last node directly inside that has one
            cmark_node *first = NULL, *last = NULL;
            for (cmark_node *n = cmark_node_first_child(c); n; n = cmark_node_next(n)) {
                if (cmark_node_get_start_line(n)) {
                    first = first ? first : n;
                    last = n;
                }
            }
            plainText(c, text);
            [d removeObjectForKey:@"NSMarkdownSourcePosition"];
            if (w->positions && first) {
                [d addEntriesFromDictionary:sourcePosition(first, last)];
            }
            NSString *target = string(cmark_node_get_url(c)), *title = string(cmark_node_get_title(c));
            NSURL *url = target.length ? destination(target, w->baseURL) : nil;
            if (url) {
                [d setObject:url forKey:image ? @"NSImageURL" : @"NSLink"];
            }
            if (title.length) {
                [d setObject:title forKey:@"NSAlternateDescription"];
            }
            if (image && !text.length) {
                [text appendString:@"\ufffc"];
            }
            emit(w, text, d, intent);
            break;
        }
        case CMARK_NODE_ATTRIBUTE: {
            NSMutableDictionary *with = [NSMutableDictionary dictionaryWithDictionary:block];
            if (w->extended) {
                NSDictionary *attributes = extendedAttributes(w, cmark_node_get_attributes(c));
                if (attributes) {
                    [with addEntriesFromDictionary:attributes];
                }
            }
            inlines(w, c, with, intent);
            break;
        }
        default:
            // the extension's node types are not constants
            if (type && !strcmp(type, "strikethrough")) {
                inner |= Strikethrough;
            }
            if (cmark_node_first_child(c)) {
                inlines(w, c, block, inner);
            } else {
                emit(w, string(cmark_node_get_literal(c)), d, inner);
            }
            break;
        }
    }
}

static void blocks(Walk *w, cmark_node *node, NSPresentationIntent *parent, NSString *delimiter);

// one block: its intent is made when it is entered, so identities count in document order
static void block(Walk *w, cmark_node *c, NSPresentationIntent *parent, NSString *delimiter, NSInteger ordinal, NSInteger column) {
    const char *type = cmark_node_get_type_string(c);
    NSPresentationIntent *intent = nil;
    NSString *text = nil;
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    if (delimiter) {
        [d setObject:delimiter forKey:@"NSListItemDelimiter"];
    }
    switch (cmark_node_get_type(c)) {
    case CMARK_NODE_HTML_BLOCK:
        if (w->positions) {
            [d addEntriesFromDictionary:sourcePosition(c, c)];
        }
        if (parent) {
            [d setObject:parent forKey:@"NSPresentationIntent"];
        }
        emit(w, string(cmark_node_get_literal(c)), d, BlockHTML);
        return;
    case CMARK_NODE_PARAGRAPH:
        intent = [NSPresentationIntent paragraphIntentWithIdentity:++w->identity nestedInsideIntent:parent];
        break;
    case CMARK_NODE_HEADING:
        intent = [NSPresentationIntent headerIntentWithIdentity:++w->identity level:cmark_node_get_heading_level(c) nestedInsideIntent:parent];
        break;
    case CMARK_NODE_CODE_BLOCK: {
        const char *info = cmark_node_get_fence_info(c);
        intent = [NSPresentationIntent codeBlockIntentWithIdentity:++w->identity
                                                      languageHint:info && *info ? string(info) : nil nestedInsideIntent:parent];
        text = string(cmark_node_get_literal(c));
        break;
    }
    case CMARK_NODE_THEMATIC_BREAK:
        intent = [NSPresentationIntent thematicBreakIntentWithIdentity:++w->identity nestedInsideIntent:parent];
        text = @"\u2e3b";
        break;
    case CMARK_NODE_BLOCK_QUOTE:
        blocks(w, c, [NSPresentationIntent blockQuoteIntentWithIdentity:++w->identity nestedInsideIntent:parent], delimiter);
        return;
    case CMARK_NODE_LIST:
        intent = cmark_node_get_list_type(c) == CMARK_ORDERED_LIST
            ? [NSPresentationIntent orderedListIntentWithIdentity:++w->identity nestedInsideIntent:parent]
            : [NSPresentationIntent unorderedListIntentWithIdentity:++w->identity nestedInsideIntent:parent];
        blocks(w, c, intent, delimiter);
        return;
    case CMARK_NODE_ITEM: {
        cmark_node *list = cmark_node_parent(c);
        cmark_list_marker_type marker = cmark_node_get_list_marker(list);
        NSString *mine = marker == CMARK_PLUS_LIST_MARKER ? @"+" : marker == CMARK_ASTERISK_LIST_MARKER ? @"*" : @"-";
        if (cmark_node_get_list_type(list) == CMARK_ORDERED_LIST) {
            mine = cmark_node_get_list_delim(list) == CMARK_PAREN_DELIM ? @")" : @".";
        }
        blocks(w, c, [NSPresentationIntent listItemIntentWithIdentity:++w->identity ordinal:ordinal nestedInsideIntent:parent], mine);
        return;
    }
    default:
        if (type && !strcmp(type, "table")) {
            int columns = cmark_gfm_extensions_get_table_columns(c);
            uint8_t *alignments = cmark_gfm_extensions_get_table_alignments(c);
            NSMutableArray *a = [NSMutableArray array];
            for (int i = 0; i < columns; i++) {
                [a addObject:[NSNumber numberWithInteger:alignments[i] == 'c' ? 1 : alignments[i] == 'r' ? 2 : 0]];
            }
            blocks(w, c, [NSPresentationIntent tableIntentWithIdentity:++w->identity columnCount:columns alignments:a nestedInsideIntent:parent], delimiter);
            return;
        }
        if (type && (!strcmp(type, "table_header") || !strcmp(type, "table_row"))) {
            intent = cmark_gfm_extensions_get_table_row_is_header(c)
                ? [NSPresentationIntent tableHeaderRowIntentWithIdentity:++w->identity nestedInsideIntent:parent]
                : [NSPresentationIntent tableRowIntentWithIdentity:++w->identity row:ordinal nestedInsideIntent:parent];
            blocks(w, c, intent, delimiter);
            return;
        }
        if (type && !strcmp(type, "table_cell")) {
            intent = [NSPresentationIntent tableCellIntentWithIdentity:++w->identity column:column nestedInsideIntent:parent];
            break;
        }
        blocks(w, c, parent, delimiter);
        return;
    }
    [d setObject:intent forKey:@"NSPresentationIntent"];
    if (text) {
        if (w->positions) {
            [d addEntriesFromDictionary:sourcePosition(c, c)];
        }
        emit(w, text, d, 0);
    } else {
        inlines(w, c, d, 0);
    }
}

static void blocks(Walk *w, cmark_node *node, NSPresentationIntent *parent, NSString *delimiter) {
    NSInteger ordinal = cmark_node_get_type(node) == CMARK_NODE_LIST && cmark_node_get_list_type(node) == CMARK_ORDERED_LIST
        ? cmark_node_get_list_start(node) : 1;
    NSInteger row = 0, column = 0;
    for (cmark_node *c = cmark_node_first_child(node); c && !stopped(w); c = cmark_node_next(c)) {
        const char *type = cmark_node_get_type_string(c);
        BOOL isRow = type && !strcmp(type, "table_row");
        block(w, c, parent, delimiter, isRow ? ++row : ordinal, column++);
        ordinal++;
    }
}

static cmark_node *parse(const char *bytes, size_t length, int options, BOOL tables) {
    cmark_parser *parser = cmark_parser_new(options);
    static const char *const names[] = { "strikethrough", "autolink", "table" };
    cmark_gfm_core_extensions_ensure_registered();
    for (int i = 0; i < (tables ? 3 : 2); i++) {
        cmark_syntax_extension *extension = cmark_find_syntax_extension(names[i]);
        if (extension) {
            cmark_parser_attach_syntax_extension(parser, extension);
        }
    }
    cmark_parser_feed(parser, bytes, length);
    cmark_node *document = cmark_parser_finish(parser);
    cmark_parser_free(parser);
    return document;
}

@implementation NSAttributedStringMarkdownSourcePosition (PearDescription)

- (NSString *)description {
    return [NSString stringWithFormat:@"<%@: %p>{startLine=%ld, startColumn=%ld, endLine=%ld, endColumn=%ld}",
        [self class], self, (long)self.startLine, (long)self.startColumn, (long)self.endLine, (long)self.endColumn];
}

@end

@implementation _DarlingFoundationMarkdownParser

+ (NSAttributedString *)parseData:(NSData *)data syntax:(NSInteger)syntax failurePolicy:(NSInteger)failurePolicy
                     languageCode:(NSString *)languageCode allowsExtendedAttributes:(NSInteger)allowsExtendedAttributes
  appliesSourcePositionAttributes:(NSInteger)appliesSourcePositionAttributes baseURL:(NSURL *)baseURL
                            error:(NSError **)error {
    NSString *source = [[[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] autorelease];
    if (!source) {
        if (error) {
            *error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileReadCorruptFileError userInfo:nil];
        }
        return nil;
    }
    // macOS returns nil without an error for nothing
    if (!data.length) {
        return nil;
    }
    Walk w = { [[[NSClassFromString(@"NSConcreteMutableAttributedString") alloc] init] autorelease], languageCode, baseURL,
               allowsExtendedAttributes != 0, appliesSourcePositionAttributes != 0, syntax != 0, allowsExtendedAttributes == 2, 0, nil };
    cmark_node *document = parse(data.bytes, data.length, w.inlineOnly ? CMARK_OPT_PRESERVE_WHITESPACE : CMARK_OPT_DEFAULT, !w.inlineOnly);
    if (w.inlineOnly) {
        // one paragraph without an intent
        for (cmark_node *c = cmark_node_first_child(document); c && !stopped(&w); c = cmark_node_next(c)) {
            inlines(&w, c, [NSDictionary dictionary], 0);
        }
    } else {
        blocks(&w, document, nil, nil);
    }
    cmark_node_free(document);
    if (w.error) {
        if (error) {
            *error = w.error;
        }
        return failurePolicy == 1 ? w.result : nil;
    }
    return w.result;
}

// for the Swift PresentationIntent: the factories are the public ones, by the kind's number
+ (NSPresentationIntent *)intentWithKind:(NSInteger)kind identity:(NSInteger)identity value:(NSInteger)value
                            languageHint:(NSString *)languageHint alignments:(NSArray *)alignments
                                  parent:(NSPresentationIntent *)parent {
    switch (kind) {
    case 1: return [NSPresentationIntent headerIntentWithIdentity:identity level:value nestedInsideIntent:parent];
    case 2: return [NSPresentationIntent orderedListIntentWithIdentity:identity nestedInsideIntent:parent];
    case 3: return [NSPresentationIntent unorderedListIntentWithIdentity:identity nestedInsideIntent:parent];
    case 4: return [NSPresentationIntent listItemIntentWithIdentity:identity ordinal:value nestedInsideIntent:parent];
    case 5: return [NSPresentationIntent codeBlockIntentWithIdentity:identity languageHint:languageHint nestedInsideIntent:parent];
    case 6: return [NSPresentationIntent blockQuoteIntentWithIdentity:identity nestedInsideIntent:parent];
    case 7: return [NSPresentationIntent thematicBreakIntentWithIdentity:identity nestedInsideIntent:parent];
    case 8: return [NSPresentationIntent tableIntentWithIdentity:identity columnCount:value alignments:alignments nestedInsideIntent:parent];
    case 9: return [NSPresentationIntent tableHeaderRowIntentWithIdentity:identity nestedInsideIntent:parent];
    case 10: return [NSPresentationIntent tableRowIntentWithIdentity:identity row:value nestedInsideIntent:parent];
    case 11: return [NSPresentationIntent tableCellIntentWithIdentity:identity column:value nestedInsideIntent:parent];
    default: return [NSPresentationIntent paragraphIntentWithIdentity:identity nestedInsideIntent:parent];
    }
}

// lines and columns are 1-based, columns count UTF-8 bytes, the end is inclusive
+ (NSRange)sourceRangeStartingAtLine:(NSInteger)startLine column:(NSInteger)startColumn
                        endingAtLine:(NSInteger)endLine column:(NSInteger)endColumn inString:(NSString *)source {
    const char *bytes = source.UTF8String;
    size_t length = strlen(bytes), start = (size_t)-1, end = (size_t)-1, line = 1, column = 1;
    for (size_t i = 0; i < length; i++) {
        if (line == (size_t)startLine && column == (size_t)startColumn) {
            start = i;
        }
        if (line == (size_t)endLine && column == (size_t)endColumn) {
            end = i + 1;
        }
        if (bytes[i] == '\n') {
            line++;
            column = 1;
        } else {
            column++;
        }
    }
    if (start == (size_t)-1 || end == (size_t)-1 || end < start) {
        return NSMakeRange(NSNotFound, 0);
    }
    while (end < length && (bytes[end] & 0xc0) == 0x80) {
        end++;
    }
    NSString *before = [[[NSString alloc] initWithBytes:bytes length:start encoding:NSUTF8StringEncoding] autorelease];
    NSString *inside = [[[NSString alloc] initWithBytes:bytes + start length:end - start encoding:NSUTF8StringEncoding] autorelease];
    return before && inside ? NSMakeRange(before.length, inside.length) : NSMakeRange(NSNotFound, 0);
}

@end
