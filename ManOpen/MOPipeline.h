//
//  MOPipeline.h
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 12/1/26.
//
//  How ManOpen runs man, mandoc, apropos and its filters (Plans 6.1, findings
//  S2, Q3, Q4, S11): each program is started directly with its arguments, no
//  shell in between, so a page name, file name or search reaches it exactly as
//  given, whatever characters it has. The output of each program is piped into
//  the next, as a shell pipeline would.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/* Programs to run, each one's output piped into the next. */
@interface MOPipeline : NSObject

/* Each stage is a program's full path followed by its arguments. */
+ (instancetype)pipelineWithStages:(NSArray<NSArray<NSString *> *> *)stages;
+ (instancetype)pipelineWithStages:(NSArray<NSArray<NSString *> *> *)stages
                       inDirectory:(nullable NSString *)directory
                  extraEnvironment:(nullable NSDictionary<NSString *, NSString *> *)extraEnvironment;

@property(nonatomic, readonly, copy) NSArray<NSArray<NSString *> *> *stages;
/* Where the programs run (mandoc finds a page's .so includes from there); nil for anywhere. */
@property(nonatomic, readonly, copy, nullable) NSString *directory;
/* Added to MOCommandEnvironment, as MANPATH for apropos. */
@property(nonatomic, readonly, copy, nullable) NSDictionary<NSString *, NSString *> *extraEnvironment;

/* The same, with `stages` added at the end (the cat2rtf filter). */
- (MOPipeline *)pipelineByAppendingStages:(NSArray<NSArray<NSString *> *> *)stages;

@end

/* What a pipeline wrote. */
@interface MOCommandResult : NSObject
/* The last program's output. */
@property(nonatomic, readonly) NSData *output;
/*
 * What the programs wrote as errors, in pipeline order, and a line for a
 * program that couldn't be started; trimmed, empty if none.
 */
@property(nonatomic, readonly, copy) NSString *errors;
/* No output and no errors. */
+ (instancetype)emptyResult;
@end

/*
 * Runs `pipeline` in MOCommandEnvironment and waits for it; don't call it on
 * the main thread except for something quick. With `maxLength` above 0, it
 * stops once it has that much output. `didStart` is called with each process
 * as it starts, so a caller can stop it (each has a process group of its own);
 * returning NO stops the whole pipeline, and the result is empty. Errors are
 * also written to the system log (S11).
 */
MOCommandResult *MORunPipeline(MOPipeline *pipeline, NSUInteger maxLength,
                               BOOL (^ _Nullable didStart)(NSTask *task));

NS_ASSUME_NONNULL_END
