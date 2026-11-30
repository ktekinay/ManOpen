//
//  MOManPath.m
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/13/26.
//

#import "MOManPath.h"
#import "MOManPageArguments.h"

NSString *MOManPathFromDirectories(NSArray<NSString *> *directories)
{
    NSMutableArray<NSString *> *entries = [NSMutableArray array];

    for (id directory in directories)
    {
        if ([directory isKindOfClass:[NSString class]] && [directory length] > 0)
            [entries addObject:directory];
    }

    // The trailing empty entry tells man to append its default search path.
    // (Joining a lone empty entry would give "", which means "no path" to ManOpen.)
    if (entries.count == 0)
        return @":";

    return [[entries componentsJoinedByString:@":"] stringByAppendingString:@":"];
}

/* "ls.1.gz" → "ls"; "Tcl_Eval.3tcl" → "Tcl_Eval". */
static NSString *PageNameOfFile(NSString *file)
{
    if ([@[ @"gz", @"bz2", @"Z", @"xz" ] containsObject:file.pathExtension])
        file = file.stringByDeletingPathExtension;
    return file.pathExtension.length > 0 ? file.stringByDeletingPathExtension : nil;
}

NSString *MOPageNameMatchingCase(NSString *name, NSString *section, NSArray<NSString *> *directories)
{
    NSFileManager *manager = [NSFileManager defaultManager];
    NSString *sectionDirectory = (section.length > 0) ? [@"man" stringByAppendingString:[section substringToIndex:1].lowercaseString] : nil;

    if (name.length == 0)
        return nil;
    for (NSString *directory in directories)
    {
        if (directory.length == 0)
            continue;
        NSArray<NSString *> *subdirectories = [[manager contentsOfDirectoryAtPath:directory error:NULL] sortedArrayUsingSelector:@selector(compare:)];
        for (NSString *subdirectory in subdirectories)
        {
            if (sectionDirectory != nil ? ![subdirectory isEqualToString:sectionDirectory] : ![subdirectory hasPrefix:@"man"])
                continue;
            NSString *path = [directory stringByAppendingPathComponent:subdirectory];
            for (NSString *file in [[manager contentsOfDirectoryAtPath:path error:NULL] sortedArrayUsingSelector:@selector(compare:)])
            {
                NSString *pageName = PageNameOfFile(file);
                if (pageName != nil && [pageName caseInsensitiveCompare:name] == NSOrderedSame && MOIsValidManPageName(pageName))
                    return pageName;
            }
        }
    }
    return nil;
}
