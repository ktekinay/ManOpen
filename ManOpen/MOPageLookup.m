//
//  MOPageLookup.m
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/30/26.
//

#import "MOPageLookup.h"
#import "MOManPageArguments.h"
#import "MOManPath.h"
#import "MOBackgroundCommand.h"

@interface MOFoundPage ()
@property(nonatomic, readwrite, copy) NSString *name;
@property(nonatomic, readwrite, copy, nullable) NSString *file;
@end

@implementation MOFoundPage
@end

static MOFoundPage *Found(NSString *name, NSString *file)
{
    MOFoundPage *page = [[MOFoundPage alloc] init];
    page.name = name;
    page.file = file;
    return page;
}

NSString *MOManPageTitle(NSString *name, NSString *section)
{
    return (section.length > 0) ? [NSString stringWithFormat:@"%@(%@)", name, section] : name;
}

NSString *MOManFileForName(NSString *name, NSString *section, NSString *manPath, MOCommandRunner run)
{
    NSString *arguments = MOManPageArguments(name, section); // single arguments, and only a possible page (Plans 6.0)
    if (arguments == nil)
        return nil;

    NSMutableString *command = [NSMutableString stringWithString:@"/usr/bin/man"];
    if (manPath.length > 0)
        [command appendFormat:@" -M %@", MOShellQuoted(manPath)];
    [command appendFormat:@" -w%@", arguments];

    NSData *output = run(command, nil);
    const char *bytes = output.bytes;
    const char *newline = memchr(bytes, '\n', output.length);
    NSUInteger length = (newline != NULL) ? (NSUInteger)(newline - bytes) : output.length;
    if (length == 0)
        return nil;

    NSFileManager *manager = [NSFileManager defaultManager];
    NSString *file = [manager stringWithFileSystemRepresentation:bytes length:length];
    // A preformatted page comes as "cat1/x.1 (source: man1/x.1)"; the source may be empty.
    NSRange source = [file rangeOfString:@" (source: " options:NSBackwardsSearch];
    if (source.location != NSNotFound && [file hasSuffix:@")"] && ![manager fileExistsAtPath:file])
        file = [file substringToIndex:source.location];
    return (file != nil && [manager fileExistsAtPath:file]) ? file : nil;
}

MOFoundPage *MOLookUpManPage(NSString *name, NSString *section, NSString *manPath, MOCommandRunner run)
{
    NSString *file = MOManFileForName(name, section, manPath, run);
    if (file != nil)
        return Found(name, file);

    // man's lookup is case-sensitive, but a page should open whatever its case.
    // Lowercase first, since nearly every page's name is.
    NSString *lowercase = name.lowercaseString;
    if (![lowercase isEqualToString:name] && (file = MOManFileForName(lowercase, section, manPath, run)) != nil)
        return Found(lowercase, file);

    if (!MOIsValidManPageName(name) || !MOIsValidManSection(section))
        return Found(name, nil); // nothing to look for

    // Then any installed spelling, in the directories man searches.
    NSDictionary *environment = (manPath.length > 0) ? @{ @"MANPATH": manPath } : nil;
    NSString *directories = [[NSString alloc] initWithData:run(@"/usr/bin/manpath", environment) encoding:NSUTF8StringEncoding];
    directories = [directories stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (directories.length == 0)
        directories = manPath ?: @"";
    NSString *installed = MOPageNameMatchingCase(name, section, [directories componentsSeparatedByString:@":"]);
    if (installed != nil)
        return Found(installed, MOManFileForName(installed, section, manPath, run));
    return Found(name, nil);
}

static BOOL IsPageDirectory(NSString *directory, BOOL *preformatted)
{
    NSString *last = directory.lastPathComponent;
    *preformatted = [last hasPrefix:@"cat"];
    return [last hasPrefix:@"man"] || *preformatted;
}

NSString *MOManPageDisplayCommand(NSString *file)
{
    // man1/ls.1, or one level deeper (man1/arm64/ls.1); the root is the directory above.
    NSString *directory = file.stringByDeletingLastPathComponent;
    BOOL preformatted = NO;
    if (!IsPageDirectory(directory, &preformatted))
    {
        NSString *parent = directory.stringByDeletingLastPathComponent;
        if (IsPageDirectory(parent, &preformatted))
            directory = parent;
    }
    NSString *root = directory.stringByDeletingLastPathComponent;

    NSString *extension = file.pathExtension;
    BOOL bzip = [extension isEqualToString:@"bz"] || [extension isEqualToString:@"bz2"];
    NSString *show = [NSString stringWithFormat:@"%@ %@", bzip ? @"/usr/bin/bzcat" : @"/usr/bin/zcat -f", MOShellQuoted(file)];

    if (preformatted)
        return show;
    return [NSString stringWithFormat:@"cd %@ && %@ | /usr/bin/mandoc", MOShellQuoted(root.length > 0 ? root : @"/"), show];
}

void MOOpenManPageNamed(NSString *name, NSString *section, NSString *manPath,
                        id (^openWindowTitled)(NSString *title),
                        void (^show)(id open),
                        void (^create)(MOFoundPage *found))
{
    id open = openWindowTitled(MOManPageTitle(name, section));
    if (open != nil)
    {
        show(open);
        return;
    }

    [MOBackgroundCommand runWork:^id(MOBackgroundCommand *run) {
        return MOLookUpManPage(name, section, manPath, ^NSData *(NSString *command, NSDictionary *extraEnvironment) {
            return [run outputOfCommand:command extraEnvironment:extraEnvironment];
        });
    } completion:^(MOFoundPage *found) {
        id open = openWindowTitled(MOManPageTitle(found.name, section));
        if (open != nil)
            show(open);
        else
            create(found);
    }];
}
