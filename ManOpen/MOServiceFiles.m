//
//  MOServiceFiles.m
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/30/26.
//

#import "MOServiceFiles.h"

NSArray<NSURL *> *MOFileURLsFromServiceText(NSString *text)
{
    NSMutableArray<NSURL *> *urls = [NSMutableArray array];

    if (![text isKindOfClass:[NSString class]])
        return urls;
    for (NSString *line in [text componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]])
    {
        NSString *path = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        NSURL *url = nil;

        if ([path.lowercaseString hasPrefix:@"file:"])
        {
            url = [NSURL URLWithString:path];
            if (!url.isFileURL || url.path.length == 0)
                url = nil;
        }
        else
        {
            path = path.stringByExpandingTildeInPath;
            if (path.isAbsolutePath)
                url = [NSURL fileURLWithPath:path];
        }
        if (url != nil)
            [urls addObject:url.URLByStandardizingPath];
    }
    return urls;
}
