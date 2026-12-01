//
//  MOBackgroundCommand.m
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/30/26.
//

#import "MOBackgroundCommand.h"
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
    NSMutableArray<NSTask *> *_tasks; // those started; guarded by @synchronized(self)
    BOOL _cancelled;
}

+ (instancetype)runPipeline:(MOPipeline *)pipeline
                    process:(id (^)(NSData *))process
                 completion:(void (^)(id))completion
{
    return [self runWork:^id(MOBackgroundCommand *run) {
        NSData *output = [run outputOfPipeline:pipeline];
        return run.cancelled ? nil : process(output);
    } completion:completion];
}

+ (instancetype)runWork:(id (^)(MOBackgroundCommand *))work completion:(void (^)(id))completion
{
    MOBackgroundCommand *run = [[self alloc] init];

    [CommandQueue() addOperationWithBlock:^{
        if (run.cancelled)
            return;
        id result = work(run);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!run.cancelled)
                completion(result);
        });
    }];
    return run;
}

- (MOCommandResult *)resultOfPipeline:(MOPipeline *)pipeline
{
    if (self.cancelled)
        return [MOCommandResult emptyResult];

    MOCommandResult *result = MORunPipeline(pipeline, 0, ^BOOL(NSTask *task) {
        @synchronized(self)
        {
            if (self->_cancelled)
                return NO;
            if (self->_tasks == nil)
                self->_tasks = [NSMutableArray array];
            [self->_tasks addObject:task];
            return YES;
        }
    });

    @synchronized(self)
    {
        [_tasks removeAllObjects];
        if (_cancelled)
            return [MOCommandResult emptyResult];
    }
    return result;
}

- (NSData *)outputOfPipeline:(MOPipeline *)pipeline
{
    return [self resultOfPipeline:pipeline].output;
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
        // Each program has a process group of its own; stop every process in each.
        for (NSTask *task in _tasks)
            if (task.running)
                kill(-task.processIdentifier, SIGTERM);
    }
}

@end
