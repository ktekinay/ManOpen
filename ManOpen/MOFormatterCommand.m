//
//  MOFormatterCommand.m
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/30/26.
//

#import "MOFormatterCommand.h"
#import "MOManPageArguments.h"

NSString * const MOFormatterCommandKey = @"NroffCommand";
NSString * const MODefaultFormatterCommand = @"/usr/bin/mandoc '%@'";

void MOMigrateFormatterCommand(NSUserDefaults *defaults)
{
    NSString *stored = [defaults stringForKey:MOFormatterCommandKey];
    NSString *trimmed = [stored stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

    if ([trimmed isEqualToString:@"nroff -mandoc '%@'"])
        [defaults removeObjectForKey:MOFormatterCommandKey];
}

NSString *MOFormatterCommandForFile(NSString *format, NSString *path, BOOL isGzip)
{
    NSString *quotedPath = MOShellQuoted(path);
    NSRange placeholder = [format rangeOfString:@"'%@'"];
    if (placeholder.location == NSNotFound)
        placeholder = [format rangeOfString:@"%@"];
    if (placeholder.location == NSNotFound)
        return format;

    if (isGzip)
    {
        NSString *formatter = [format stringByReplacingCharactersInRange:placeholder withString:@""];
        return [NSString stringWithFormat:@"/usr/bin/gzip -dc %@ | %@", quotedPath, formatter];
    }
    return [format stringByReplacingCharactersInRange:placeholder withString:quotedPath];
}
