
#import <Cocoa/Cocoa.h>
#import "MOPreferenceUpdates.h"

@interface ManDocument : NSDocument

- (instancetype)initWithName:(NSString *)name section:(NSString *)section manPath:(NSString *)manPath title:(NSString *)title;

@property(nonatomic,retain) NSString *shortTitle;
@property(nonatomic,retain) NSURL *xManPageURL;
@property(nonatomic,retain) NSMutableArray<NSString *> *sections;
@property(nonatomic,retain) NSMutableArray<NSValue *> *sectionRanges;
@property(nonatomic,retain) NSMutableDictionary<NSString *, NSString *> *restoreData;

/* Generates the page from `command` (before the cat2rtf filter) in the background (Plans 6.4). */
- (void)loadCommand:(NSString *)command;

/* Shows the generated page, once it's ready and the window is loaded. Harmless otherwise. */
- (void)showData;

/* Where the page came from, which decides what a preference change does to it (Plans 1a.9). */
@property(nonatomic, readonly) MOManPageSource pageSource;
/* Applies the current font and colors from Preferences to the page in place, keeping the scroll position. */
- (void)applyCurrentStyle;
/* Generates the page again (for bold, italics or the formatter), keeping the scroll position and selection once it's ready. */
- (void)reloadContent;

@end
