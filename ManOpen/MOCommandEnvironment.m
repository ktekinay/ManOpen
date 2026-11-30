//
//  MOCommandEnvironment.m
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/13/26.
//

#import "MOCommandEnvironment.h"

NSString * const MOCommandCharacterLocale = @"en_US.UTF-8"; // in every macOS release

static BOOL IsSet(NSString *value)
{
    return value.length > 0;
}

static BOOL IsUTF8Locale(NSString *locale)
{
    NSString *lower = locale.lowercaseString;
    return [lower hasSuffix:@".utf-8"] || [lower hasSuffix:@".utf8"] || [lower isEqualToString:@"utf-8"];
}

/* Makes the locale's character encoding UTF-8, changing nothing else. */
static void UseUTF8(NSMutableDictionary<NSString *, NSString *> *environment)
{
    NSString *all = environment[@"LC_ALL"];
    NSString *effective = IsSet(all) ? all : IsSet(environment[@"LC_CTYPE"]) ? environment[@"LC_CTYPE"] : environment[@"LANG"];
    if (IsUTF8Locale(effective))
        return;

    if (IsSet(all))
    {
        // LC_ALL overrides every category, LC_CTYPE included. Its value as LANG, with no
        // other LC_ variables, gives each category the same value except the encoding.
        for (NSString *name in environment.allKeys)
            if ([name hasPrefix:@"LC_"])
                [environment removeObjectForKey:name];
        environment[@"LANG"] = all;
    }
    environment[@"LC_CTYPE"] = MOCommandCharacterLocale;
}

NSDictionary<NSString *, NSString *> *MOCommandEnvironment(NSDictionary<NSString *, NSString *> *inherited,
                                                           NSDictionary<NSString *, NSString *> *extra)
{
    NSMutableDictionary<NSString *, NSString *> *environment =
        (inherited != nil) ? [inherited mutableCopy] : [NSMutableDictionary dictionary];

    environment[@"MANPAGER"] = @"cat";
    environment[@"PAGER"] = @"cat";
    environment[@"WHATISPAGER"] = @"cat";
    [environment removeObjectForKey:@"MANCOLOR"];
    UseUTF8(environment);

    if (extra != nil)
        [environment addEntriesFromDictionary:extra];

    return [environment copy];
}

NSString *MOStringFromCommandOutput(NSData *output)
{
    if (output == nil)
        return nil;
    return [[NSString alloc] initWithData:output encoding:NSUTF8StringEncoding]
        ?: [[NSString alloc] initWithData:output encoding:NSISOLatin1StringEncoding];
}
