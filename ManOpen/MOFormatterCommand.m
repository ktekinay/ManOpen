//
//  MOFormatterCommand.m
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/30/26.
//

#import "MOFormatterCommand.h"

NSString * const MOFormatterCommandKey = @"NroffCommand";
NSString * const MODefaultFormatterCommand = @"/usr/bin/mandoc '%@'";

void MOMigrateFormatterCommand(NSUserDefaults *defaults)
{
    NSString *stored = [defaults stringForKey:MOFormatterCommandKey];
    NSString *trimmed = [stored stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

    if ([trimmed isEqualToString:@"nroff -mandoc '%@'"])
        [defaults removeObjectForKey:MOFormatterCommandKey];
}

void MORestoreDefaultFormatter(NSUserDefaults *defaults)
{
    [defaults removeObjectForKey:MOFormatterCommandKey];
}

MOPipeline *MOFormatterPipelineForFile(NSString *format, NSString *path, BOOL isGzip)
{
    NSArray<NSString *> *decompress = @[ @"/usr/bin/gzip", @"-dc", path ];
    NSString *trimmed = [format stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

    if ([trimmed isEqualToString:MODefaultFormatterCommand])
    {
        if (isGzip)
            return [MOPipeline pipelineWithStages:@[ decompress, @[ @"/usr/bin/mandoc" ] ]];
        return [MOPipeline pipelineWithStages:@[ @[ @"/usr/bin/mandoc", path ] ]];
    }

    NSRange placeholder = NSMakeRange(NSNotFound, 0);
    for (NSString *form in @[ @"'%@'", @"\"%@\"", @"%@" ])
        if ((placeholder = [format rangeOfString:form]).location != NSNotFound)
            break;
    if (placeholder.location == NSNotFound)
        return [MOPipeline pipelineWithStages:@[ @[ @"/bin/sh", @"-c", format ] ]];

    if (isGzip)
    {
        NSString *formatter = [format stringByReplacingCharactersInRange:placeholder withString:@""];
        return [MOPipeline pipelineWithStages:@[ decompress, @[ @"/bin/sh", @"-c", formatter ] ]];
    }
    // $0 is the shell's name; the file is $1.
    NSString *script = [format stringByReplacingCharactersInRange:placeholder withString:@"\"$1\""];
    return [MOPipeline pipelineWithStages:@[ @[ @"/bin/sh", @"-c", script, @"sh", path ] ]];
}
