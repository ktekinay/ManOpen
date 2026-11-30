//
//  MOBackgroundCommand.m
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/30/26.
//

#import "MOBackgroundCommand.h"
#import "MOCommandEnvironment.h"
#include <signal.h>

const NSInteger MOBackgroundCommandMaxConcurrent = 4;

static NSOperationQueue *CommandQueue(void)
{
    static NSOperationQueue *queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        queue = [[NSOperationQueue alloc] init];
        queue.name = @"org.clindberg.ManOpen.commands";
        queue.maxConcurrentOperationCount = MOBackgroundCommandMaxConcurrent;
        queue.qualityOfService = NSQualityOfServiceUserInitiated;
    });
    return queue;
}

@implementation MOBackgroundCommand
{
    NSTask *_task; // while it runs; guarded by @synchronized(self)
    BOOL _cancelled;
}

+ (instancetype)runCommand:(NSString *)command
          extraEnvironment:(NSDictionary<NSString *, NSString *> *)extraEnvironment
                   process:(id (^)(NSData *))process
                completion:(void (^)(id))completion
{
    MOBackgroundCommand *run = [[self alloc] init];
    NSDictionary *environment = MOCommandEnvironment([NSProcessInfo processInfo].environment, extraEnvironment);

    [CommandQueue() addOperationWithBlock:^{
        if (run.cancelled)
            return;
        NSData *output = [run outputOfCommand:command environment:environment];
        id result = run.cancelled ? nil : process(output);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!run.cancelled)
                completion(result);
        });
    }];
    return run;
}

- (NSData *)outputOfCommand:(NSString *)command environment:(NSDictionary *)environment
{
    NSTask *task = [[NSTask alloc] init];
    NSPipe *pipe = [NSPipe pipe];

    task.executableURL = [NSURL fileURLWithPath:@"/bin/sh"];
    task.arguments = @[ @"-c", command ];
    task.environment = environment;
    task.standardOutput = pipe;
    task.standardError = [NSFileHandle fileHandleWithNullDevice];

    @synchronized(self)
    {
        if (_cancelled || ![task launchAndReturnError:NULL])
            return [NSData data];
        _task = task;
    }

    NSData *output = [pipe.fileHandleForReading readDataToEndOfFileAndReturnError:NULL] ?: [NSData data];
    [task waitUntilExit];

    @synchronized(self)
    {
        _task = nil;
    }
    return output;
}

- (BOOL)isCancelled
{
    @synchronized(self)
    {
        return _cancelled;
    }
}

- (void)cancel
{
    @synchronized(self)
    {
        _cancelled = YES;
        // NSTask starts the shell in a process group of its own; stop every process in it.
        if (_task != nil && _task.running)
            kill(-_task.processIdentifier, SIGTERM);
    }
}

@end
