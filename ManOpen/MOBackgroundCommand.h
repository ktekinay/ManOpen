//
//  MOBackgroundCommand.h
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/30/26.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/* The most commands that run at once; more wait their turn (Plans 6.4, A6). */
extern const NSInteger MOBackgroundCommandMaxConcurrent;

/*
 * A shell command run off the main thread (Plans 6.4, finding P1), so ManOpen
 * keeps responding while man, apropos or a formatter runs.
 *
 * The command runs with /bin/sh -c in MOCommandEnvironment(ManOpen's own
 * environment, `extraEnvironment`), with its errors discarded, as ManOpen
 * has always run its commands. `process`
 * then turns its output into a result, still off the main thread; it must not
 * touch the UI. `completion` gets that result on the main thread, once.
 *
 * -cancel stops the command and every process it started (a pipeline runs in
 * its own process group) and guarantees `completion` is never called, as long
 * as it's called on the main thread, where completion runs.
 */
@interface MOBackgroundCommand : NSObject

+ (instancetype)runCommand:(NSString *)command
          extraEnvironment:(nullable NSDictionary<NSString *, NSString *> *)extraEnvironment
                   process:(id _Nullable (^)(NSData *output))process
                completion:(void (^)(id _Nullable result))completion;

/*
 * The general form (Plans 6.5): `work` runs off the main thread and may run
 * several commands, one after another, with -outputOfCommand:extraEnvironment:.
 * -cancel stops the one running, and any later one returns empty output at once.
 */
+ (instancetype)runWork:(id _Nullable (^)(MOBackgroundCommand *run))work
             completion:(void (^)(id _Nullable result))completion;

/* For `work` only: runs `command` as described above and returns its output; empty once cancelled. */
- (NSData *)outputOfCommand:(NSString *)command
           extraEnvironment:(nullable NSDictionary<NSString *, NSString *> *)extraEnvironment;

- (void)cancel;
@property(readonly, getter=isCancelled) BOOL cancelled;

@end

NS_ASSUME_NONNULL_END
