//
//  MORenderedPage.h
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/30/26.
//

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

/*
 * A man page ready to show: its text and its section headings (Plans 6.4).
 * Built off the main thread from what cat2rtf wrote; the window then only
 * applies the user's font and puts the text in place.
 */
@interface MORenderedPage : NSObject

/*
 * The page from cat2rtf's output. RTF is parsed here, on any thread. Other
 * data (HTML, which only the main thread may parse) is kept in `htmlData`
 * for -resolveOnMainThread. Output with no letters, or none at all, is
 * "No manual entry.".
 */
+ (instancetype)pageFromOutput:(nullable NSData *)output;

/*
 * The same, and when the output makes no page, the `errors` the programs
 * wrote follow "No manual entry.", so a failing formatter says why (Plans
 * 6.1, S11). With a page, `errors` aren't shown.
 */
+ (instancetype)pageFromOutput:(nullable NSData *)output errors:(nullable NSString *)errors;

/* "No manual entry.", for a name that can't be a page (nothing ran). */
+ (instancetype)noManualEntry;

@property(nonatomic, readonly) NSTextStorage *text;
/* Each heading once, without its line break; a repeated one gets " [2]", " [3]"... (lesskey(1) has two). */
@property(nonatomic, readonly) NSArray<NSString *> *sections;
@property(nonatomic, readonly) NSArray<NSValue *> *sectionRanges;

/*
 * Gives the text `font`'s family and size and `textColor`, as
 * MOApplyManPageStyle does, on any thread (Plans 6.5, F5): only the few font
 * conversions are made on the main thread. Does nothing to HTML not yet parsed.
 */
- (void)applyFont:(NSFont *)font textColor:(NSColor *)textColor;
/* The font last applied with -applyFont:textColor:, or nil. */
@property(nonatomic, readonly, nullable) NSFont *styledFont;

/* Data that has to be parsed on the main thread, or nil. */
@property(nonatomic, readonly, nullable) NSData *htmlData;
/* Parses `htmlData`, if any. Main thread only. */
- (void)resolveOnMainThread;

@end

NS_ASSUME_NONNULL_END
