//
//  MOOpenRequest.m
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 12/1/26.
//

#import "MOOpenRequest.h"
#include <sys/syslimits.h>

const NSUInteger MOOpenRequestMaxItems = 100;
const NSUInteger MOOpenRequestMaxMessageLength = 1024 * 1024;

static const NSUInteger MaxNameLength = 1024;
static const NSUInteger MaxManPathLength = 4096;

@interface MOOpenRequest ()
@property(nonatomic, readwrite, copy) NSArray<NSString *> *files;
@property(nonatomic, readwrite, copy) NSArray<NSDictionary<NSString *, NSString *> *> *namesAndSections;
@property(nonatomic, readwrite) BOOL apropos;
@property(nonatomic, readwrite, copy) NSString *manPath;
@end

static BOOL HasNUL(NSString *string)
{
    return [string rangeOfString:@"\0"].location != NSNotFound;
}

static BOOL IsUsableFile(id file)
{
    if (![file isKindOfClass:[NSString class]] || ![file hasPrefix:@"/"] || HasNUL(file))
        return NO;
    return strlen([file fileSystemRepresentation]) < PATH_MAX;
}

/* `list` if it's an array, else nothing. */
static NSArray *ArrayOrEmpty(id list)
{
    return [list isKindOfClass:[NSArray class]] ? list : @[];
}

@implementation MOOpenRequest

+ (instancetype)requestFromMessage:(NSData *)message
{
    if (![message isKindOfClass:[NSData class]] || message.length == 0 || message.length > MOOpenRequestMaxMessageLength)
        return nil;

    NSSet *classes = [NSSet setWithArray:@[ [NSDictionary class], [NSMutableDictionary class], [NSArray class],
                                            [NSMutableArray class], [NSNumber class], [NSString class] ]];
    id commands = [NSKeyedUnarchiver unarchivedObjectOfClasses:classes fromData:message error:NULL];
    if (![commands isKindOfClass:[NSDictionary class]])
        return nil;

    MOOpenRequest *request = [[self alloc] init];

    NSMutableArray<NSString *> *files = [NSMutableArray array];
    for (id file in ArrayOrEmpty(commands[@"Files"]))
        if (IsUsableFile(file) && files.count < MOOpenRequestMaxItems)
            [files addObject:file];
    request.files = files;

    NSMutableArray<NSDictionary<NSString *, NSString *> *> *names = [NSMutableArray array];
    for (id entry in ArrayOrEmpty(commands[@"NamesAndSections"]))
    {
        if (![entry isKindOfClass:[NSDictionary class]] || names.count >= MOOpenRequestMaxItems)
            continue;
        id name = entry[@"Name"];
        id section = entry[@"Section"];
        if (![name isKindOfClass:[NSString class]] || [name length] == 0 || [name length] > MaxNameLength)
            continue;
        if ([section isKindOfClass:[NSString class]])
            [names addObject:@{ @"Name": name, @"Section": section }];
        else
            [names addObject:@{ @"Name": name }];
    }
    request.namesAndSections = names;

    id apropos = commands[@"Apropos"];
    request.apropos = [apropos isKindOfClass:[NSNumber class]] && [apropos boolValue];

    id manPath = commands[@"ManPath"];
    if ([manPath isKindOfClass:[NSString class]] && [manPath length] <= MaxManPathLength && !HasNUL(manPath))
        request.manPath = manPath;

    return request;
}

@end
