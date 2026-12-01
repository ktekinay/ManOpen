//
//  MOPipeline.m
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 12/1/26.
//

#import "MOPipeline.h"
#import "MOCommandEnvironment.h"
#import <os/log.h>
#include <signal.h>

@interface MOPipeline ()
@property(nonatomic, readwrite, copy) NSArray<NSArray<NSString *> *> *stages;
@property(nonatomic, readwrite, copy) NSString *directory;
@property(nonatomic, readwrite, copy) NSDictionary<NSString *, NSString *> *extraEnvironment;
@end

@implementation MOPipeline

+ (instancetype)pipelineWithStages:(NSArray<NSArray<NSString *> *> *)stages
{
    return [self pipelineWithStages:stages inDirectory:nil extraEnvironment:nil];
}

+ (instancetype)pipelineWithStages:(NSArray<NSArray<NSString *> *> *)stages
                       inDirectory:(NSString *)directory
                  extraEnvironment:(NSDictionary<NSString *, NSString *> *)extraEnvironment
{
    MOPipeline *pipeline = [[self alloc] init];
    pipeline.stages = stages;
    pipeline.directory = directory;
    pipeline.extraEnvironment = extraEnvironment;
    return pipeline;
}

- (MOPipeline *)pipelineByAppendingStages:(NSArray<NSArray<NSString *> *> *)stages
{
    return [MOPipeline pipelineWithStages:[self.stages arrayByAddingObjectsFromArray:stages]
                              inDirectory:self.directory extraEnvironment:self.extraEnvironment];
}

- (BOOL)isEqual:(id)object
{
    if (![object isKindOfClass:[MOPipeline class]])
        return NO;
    MOPipeline *other = object;
    return [self.stages isEqual:other.stages] &&
           (self.directory == other.directory || [self.directory isEqual:other.directory]) &&
           (self.extraEnvironment == other.extraEnvironment || [self.extraEnvironment isEqual:other.extraEnvironment]);
}

- (NSUInteger)hash
{
    return self.stages.hash;
}

- (NSString *)description
{
    NSMutableArray<NSString *> *stages = [NSMutableArray array];
    for (NSArray<NSString *> *stage in self.stages)
        [stages addObject:[stage componentsJoinedByString:@" "]];
    NSString *text = [stages componentsJoinedByString:@" | "];
    return (self.directory != nil) ? [NSString stringWithFormat:@"(in %@) %@", self.directory, text] : text;
}

@end

@interface MOCommandResult ()
@property(nonatomic, readwrite) NSData *output;
@property(nonatomic, readwrite, copy) NSString *errors;
@end

@implementation MOCommandResult

+ (instancetype)emptyResult
{
    MOCommandResult *result = [[self alloc] init];
    result.output = [NSData data];
    result.errors = @"";
    return result;
}

@end

static os_log_t CommandLog(void)
{
    static os_log_t log;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ log = os_log_create("org.clindberg.ManOpen", "commands"); });
    return log;
}

/* Stops `task` and anything it started. */
static void Stop(NSTask *task)
{
    if (task.running)
        kill(-task.processIdentifier, SIGTERM);
}

MOCommandResult *MORunPipeline(MOPipeline *pipeline, NSUInteger maxLength, BOOL (^didStart)(NSTask *task))
{
    NSDictionary<NSString *, NSString *> *environment =
        MOCommandEnvironment([NSProcessInfo processInfo].environment, pipeline.extraEnvironment);
    NSMutableArray<NSTask *> *tasks = [NSMutableArray array];
    NSMutableArray<NSMutableData *> *errorOutputs = [NSMutableArray array];
    NSMutableString *launchErrors = [NSMutableString string];
    dispatch_group_t readingErrors = dispatch_group_create();
    id input = [NSFileHandle fileHandleWithNullDevice];
    NSPipe *output = nil;
    BOOL stopped = NO;

    for (NSArray<NSString *> *stage in pipeline.stages)
    {
        NSTask *task = [[NSTask alloc] init];
        NSPipe *errorPipe = [NSPipe pipe];
        output = [NSPipe pipe];
        task.executableURL = [NSURL fileURLWithPath:stage.firstObject];
        task.arguments = [stage subarrayWithRange:NSMakeRange(1, stage.count - 1)];
        task.environment = environment;
        if (pipeline.directory != nil)
            task.currentDirectoryURL = [NSURL fileURLWithPath:pipeline.directory isDirectory:YES];
        task.standardInput = input;
        task.standardOutput = output;
        task.standardError = errorPipe;

        NSError *error = nil;
        if (![task launchAndReturnError:&error])
        {
            [launchErrors appendFormat:@"%@: %@\n", stage.firstObject, error.localizedDescription];
            stopped = YES;
            break;
        }
        [tasks addObject:task];

        // Read errors as they come, so a program writing many never waits on a full pipe.
        NSMutableData *errors = [NSMutableData data];
        [errorOutputs addObject:errors];
        NSFileHandle *errorHandle = errorPipe.fileHandleForReading;
        dispatch_group_async(readingErrors, dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            NSData *data = [errorHandle readDataToEndOfFileAndReturnError:NULL];
            if (data != nil)
                [errors appendData:data];
        });

        if (didStart != nil && !didStart(task))
        {
            stopped = YES;
            break;
        }
        input = output;
    }

    NSData *data = [NSData data];
    if (!stopped && output != nil)
    {
        NSFileHandle *reading = output.fileHandleForReading;
        if (maxLength > 0)
        {
            data = [reading readDataUpToLength:maxLength error:NULL] ?: [NSData data];
            for (NSTask *task in tasks)
                Stop(task);
        }
        else
            data = [reading readDataToEndOfFileAndReturnError:NULL] ?: [NSData data];
    }
    else
    {
        for (NSTask *task in tasks)
            Stop(task);
    }
    // Nothing more is read; a program still writing gets SIGPIPE instead of waiting.
    [output.fileHandleForReading closeFile];

    for (NSTask *task in tasks)
        [task waitUntilExit];
    dispatch_group_wait(readingErrors, DISPATCH_TIME_FOREVER);

    MOCommandResult *result = [[MOCommandResult alloc] init];
    NSMutableString *errors = [launchErrors mutableCopy];
    for (NSData *errorOutput in errorOutputs)
        [errors appendString:MOStringFromCommandOutput(errorOutput) ?: @""];
    result.errors = [errors stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    result.output = stopped ? [NSData data] : data;

    if (result.errors.length > 0 && !(stopped && launchErrors.length == 0))
        os_log(CommandLog(), "%{public}@: %{public}@", pipeline.description, result.errors);
    return result;
}
