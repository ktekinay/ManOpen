
#import "ManDocument.h"
#import <AppKit/AppKit.h>
#import "ManDocumentController.h"
#import "PrefPanelController.h"
#import "NSData+Utils.h"
#import "ManWindowController.h"
#import "MORestorationState.h"
#import "MOManPagePrinting.h"
#import "MOManPageStyle.h"
#import "MOManPageArguments.h"
#import "MOFormatterCommand.h"
#import "MOBackgroundCommand.h"
#import "MORenderedPage.h"

@interface ManDocument ()
/* The command the page was generated from, before the cat2rtf filter. */
@property(nonatomic, copy) NSString *sourceCommand;
/* The page being generated off the main thread (Plans 6.4), until it's ready. */
@property(nonatomic, strong) MOBackgroundCommand *loading;
/* The page, generated but not shown yet: the window may not be loaded. */
@property(nonatomic, strong) MORenderedPage *readyPage;
/* Run once the next page is shown (a reload keeps the reader's place). */
@property(nonatomic, copy) void (^afterShowing)(void);
@end


@implementation ManDocument

/* Reading only starts generating the page, on the main thread; the work itself
   happens in the background (Plans 6.4, finding Q6). So no concurrent reading. */

- (void)_loadDocumentWithName:(NSString *)name
                      section:(NSString *)section
                      manPath:(NSString *)manPath
                        title:(NSString *)title
{
    ManDocumentController *docController = [ManDocumentController sharedDocumentController];
    NSMutableString *command = [docController manCommandWithManPath:manPath];
    
    [self setFileType:@"man"];
    [self setShortTitle:title];
    
    self.xManPageURL = MOManPageURL(name, section); // from the name: the title has the section in it too (B1)
    
    self.restoreData = [[NSMutableDictionary alloc] initWithObjectsAndKeys:
                   name,    MORestoreNameKey,
                   title,   MORestoreTitleKey,
                   section, MORestoreSectionKey,
                   nil];
    
    // The name and section reach man as single arguments, and only if they
    // could be a page's (Plans 6.0). Otherwise nothing runs: no manual entry.
    NSString *arguments = MOManPageArguments(name, section);
    if (arguments == nil)
    {
        self.sourceCommand = nil;
        [self.loading cancel];
        self.loading = nil;
        self.readyPage = [MORenderedPage noManualEntry];
        [self showData];
        return;
    }
    [command appendString:arguments];
    
    [self loadCommand:command];
}

- (instancetype)initWithName:(NSString *)name
	section:(NSString *)section
	manPath:(NSString *)manPath
	title:(NSString *)title
{
    self = [super init];
	if (self)
		[self _loadDocumentWithName:name section:section manPath:manPath title:title];
    return self;
}


- (void)makeWindowControllers
{
    ManWindowController *controller = [[ManWindowController alloc] initWithWindowNibName:@"ManPage"];
    
    [self addWindowController:controller];
}

/*
 * Standard NSDocument method.  We only want to override if we aren't
 * representing an actual file.
 */
- (NSString *)displayName
{
    return ([self fileURL] != nil)? [super displayName] : [self shortTitle];
}

/* Shows the page once it's generated and the window is loaded, whichever comes last. */
- (void)showData
{
	@autoreleasepool
	{
        ManWindowController *manWC = self.windowControllers.firstObject;
        MORenderedPage *page = self.readyPage;

		if (manWC.textView == nil || page == nil) return;
        self.readyPage = nil;

        [page resolveOnMainThread];
        NSTextStorage *storage = page.text;
        self.sections = [page.sections mutableCopy];
        self.sectionRanges = [page.sectionRanges mutableCopy];

        /* The user's font and colors. On the main thread: it uses NSFontManager. */
        @try
        {
            MOApplyManPageStyle(storage, [[NSUserDefaults standardUserDefaults] manFont], MOManPageTextColor());
        }
        @catch (NSException *localException)
        {
            NSLog(@"Exception during formatting: %@", localException);
        }

        [manWC.textView.layoutManager replaceTextStorage:storage];
        [manWC.textView.window invalidateCursorRectsForView:manWC.textView];
        manWC.textView.linkTextAttributes = MOManPageLinkAttributes(manWC.textView.linkTextAttributes, MOManPageLinkColor());
		[manWC.textView setBackgroundColor:MOManPageBackgroundColor()];
        [manWC.textView.window.toolbar validateVisibleItems];

        void (^afterShowing)(void) = self.afterShowing;
        self.afterShowing = nil;
        if (afterShowing != nil)
            afterShowing();
	}
}

- (NSString *)filterCommand
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    /* HTML parser in tiger got slow... RTF is faster, and is usable now that it supports hyperlinks */
    //    NSString *tool = @"cat2html";
    NSString *tool = @"cat2rtf";
    NSString *command = [[NSBundle mainBundle] pathForResource:tool ofType:nil];

    command = EscapePath(command, YES);
    command = [command stringByAppendingString:@" -lH"]; // generate links, mark headers
    if ([defaults boolForKey:@"UseItalics"])
        command = [command stringByAppendingString:@" -i"];
    if (![defaults boolForKey:@"UseBold"])
        command = [command stringByAppendingString:@" -g"];

    return command;
}

/*
 * Generates the page in the background (Plans 6.4): the window shows at once,
 * with "Loading…" until the page is ready. A load still running is replaced.
 */
- (void)loadCommand:(NSString *)command
{
    NSString *fullCommand = [NSString stringWithFormat:@"%@ | %@", command, [self filterCommand]];
    __weak ManDocument *weakSelf = self;

    self.sourceCommand = command;
    [self.loading cancel];
    self.readyPage = nil;
    self.loading = [MOBackgroundCommand runCommand:fullCommand extraEnvironment:nil process:^id(NSData *output) {
        return [MORenderedPage pageFromOutput:output];
    } completion:^(MORenderedPage *page) {
        ManDocument *document = weakSelf;
        document.loading = nil;
        document.readyPage = page;
        [document showData];
    }];
}

/* Stops generating a page nobody will see (Plans 6.4, A4). */
- (void)close
{
    [self.loading cancel];
    self.loading = nil;
    [super close];
}

- (void)loadManFile:(NSString *)filename isGzip:(BOOL)isGzip
{
    NSString *format = [[NSUserDefaults standardUserDefaults] stringForKey:MOFormatterCommandKey] ?: MODefaultFormatterCommand;

    [self loadCommand:MOFormatterCommandForFile(format, filename, isGzip)];
}

- (void)loadCatFile:(NSString *)filename isGzip:(BOOL)isGzip
{
    NSString *binary = isGzip? @"/usr/bin/gzip -dc" : @"/bin/cat";
    [self loadCommand:[NSString stringWithFormat:@"%@ '%@'", binary, EscapePath(filename, NO)]];
}

- (BOOL)readFromURL:(NSURL *)url ofType:(NSString *)type error:(NSError **)error
{
    if ([type isEqual:@"man"])
        [self loadManFile:[url path] isGzip:NO];
    else if ([type isEqual:@"mangz"])
        [self loadManFile:[url path] isGzip:YES];
    else if ([type isEqual:@"cat"])
        [self loadCatFile:[url path] isGzip:NO];
    else if ([type isEqual:@"catgz"])
        [self loadCatFile:[url path] isGzip:YES];
    else {
        NSDictionary *errorDetail = [NSDictionary dictionaryWithObject:@"Invalid document type" forKey:NSLocalizedDescriptionKey];
        if (error != NULL)
            *error = [NSError errorWithDomain:@"ManOpen" code:0 userInfo:errorDetail];
        return NO;
    }

    // strip extension twice in case it is a e.g. "1.gz" filename
    [self setShortTitle:[[[[url path] lastPathComponent] stringByDeletingPathExtension] stringByDeletingPathExtension]];
    self.xManPageURL = url;
    
    self.restoreData = [[NSMutableDictionary alloc] initWithObjectsAndKeys:
                   url,    MORestoreFileURLKey,
                   type,   MORestoreFileTypeKey,
                   nil];

    // The page is being generated; whatever comes out (or "No manual entry.") is shown.
    return YES;
}

#pragma mark - Following preference changes (Plans 1a.9)

- (MOManPageSource)pageSource
{
    NSString *type = self.restoreData[MORestoreFileTypeKey];

    if (self.restoreData[MORestoreFileURLKey] == nil)
        return MOManPageSourceName;
    if ([type isEqualToString:@"cat"] || [type isEqualToString:@"catgz"])
        return MOManPageSourceCatFile;
    return MOManPageSourceNroffFile;
}

- (void)applyCurrentStyle
{
    ManWindowController *manWC = self.windowControllers.firstObject;
    ManTextView *textView = manWC.textView;
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];

    if (textView == nil)
        return;

    NSUInteger top = [textView characterIndexAtTop];
    // The colors are the shared man page colors, which follow Preferences when drawn;
    // only the font needs an edit. A color change is just a redraw.
    BOOL fontsChanged = MOApplyManPageStyle(textView.textStorage, defaults.manFont, MOManPageTextColor());

    if (![textView.linkTextAttributes[NSForegroundColorAttributeName] isEqual:MOManPageLinkColor()])
        textView.linkTextAttributes = MOManPageLinkAttributes(textView.linkTextAttributes, MOManPageLinkColor());
    if (![textView.backgroundColor isEqual:MOManPageBackgroundColor()])
        textView.backgroundColor = MOManPageBackgroundColor();
    [textView setNeedsDisplay:YES];
    if (fontsChanged)
        [textView scrollCharacterIndexToTop:top];
}

- (void)reloadContent
{
    ManWindowController *manWC = self.windowControllers.firstObject;
    ManTextView *textView = manWC.textView;
    id savedURL = self.restoreData[MORestoreFileURLKey]; // restoreData holds an NSURL here, despite its declared type
    NSURL *fileURL = [savedURL isKindOfClass:[NSURL class]] ? savedURL : nil;
    NSString *fileType = self.restoreData[MORestoreFileTypeKey];

    if (fileURL == nil && self.sourceCommand == nil)
        return;

    NSString *oldText = [textView.string copy] ?: @"";
    NSUInteger oldTop = (textView != nil) ? [textView characterIndexAtTop] : 0;
    NSArray<NSString *> *oldSections = [self.sections copy] ?: @[];
    NSArray<NSValue *> *oldRanges = [self.sectionRanges copy] ?: @[];
    NSArray<NSValue *> *oldSelection = textView.selectedRanges;
    __weak ManDocument *weakSelf = self;

    // The old text stays until the new is ready (Plans 6.4, A5); then the reader keeps their place.
    self.afterShowing = ^{
        ManDocument *document = weakSelf;
        ManTextView *shownView = ((ManWindowController *)document.windowControllers.firstObject).textView;
        if (shownView == nil)
            return;
        if ([shownView.string isEqualToString:oldText] && oldSelection != nil)
            shownView.selectedRanges = oldSelection;
        [shownView scrollCharacterIndexToTop:MOAnchorAfterReload(oldText, oldTop, oldSections, oldRanges,
                                                                 shownView.string, document.sections ?: @[], document.sectionRanges ?: @[])];
    };
    if (fileURL != nil)
        [self readFromURL:fileURL ofType:fileType error:NULL]; // builds the formatter command again from Preferences
    else
        [self loadCommand:self.sourceCommand];
}

/* Always use global page layout */
- (IBAction)runPageLayout:(id)sender
{
    [[NSApplication sharedApplication] runPageLayout:sender];
}

- (void)printDocumentWithSettings:(NSDictionary<NSPrintInfoAttributeKey,id> *)printSettings showPrintPanel:(BOOL)showPrintPanel delegate:(id)delegate didPrintSelector:(SEL)didPrintSelector contextInfo:(void *)contextInfo
{
    ManWindowController *manWC = self.windowControllers.firstObject;
    /* Print a separate light-appearance copy, so Dark Mode never reaches the paper
       and the window itself doesn't change. */
    NSTextView *printView = MOMakeManPagePrintView([ManTextView class], manWC.textView);
    NSPrintOperation *operation = [NSPrintOperation printOperationWithView:printView];
    NSPrintInfo      *printInfo = [operation printInfo];

    [printInfo setVerticallyCentered:NO];
    [printInfo setHorizontallyCentered:YES];
    [printInfo setHorizontalPagination:NSPrintingPaginationModeFit];
    [operation setShowsPrintPanel:showPrintPanel];
    [operation setShowsProgressPanel:showPrintPanel];

    [operation runOperationModalForWindow:manWC.window delegate:nil didRunSelector:NULL contextInfo:NULL];
}


- (void)encodeRestorableStateWithCoder:(NSCoder *)coder
{
    [super encodeRestorableStateWithCoder:coder];
    [coder encodeObject:self.restoreData forKey:MORestoreWindowInfoKey];
}

- (void)restoreStateWithCoder:(NSCoder *)coder
{
    [super restoreStateWithCoder:coder];

    NSDictionary *restoreInfo = MODecodeManPageRestoreInfo(coder);
    BOOL restored;

    if (restoreInfo[MORestoreNameKey] != nil)
    {
        NSString *manPath = [[NSUserDefaults standardUserDefaults] manPath];

        [self _loadDocumentWithName:restoreInfo[MORestoreNameKey]
                            section:restoreInfo[MORestoreSectionKey]
                            manPath:manPath
                              title:restoreInfo[MORestoreTitleKey]];
        restored = YES;
    }
    /* Usually, URL-backed documents have been automatically restored already
       (the xManPageURL would be set), but just in case... */
    else if (restoreInfo[MORestoreFileURLKey] != nil && self.xManPageURL == nil)
    {
        restored = [self readFromURL:restoreInfo[MORestoreFileURLKey] ofType:restoreInfo[MORestoreFileTypeKey] error:NULL];
    }
    else
    {
        restored = (self.xManPageURL != nil);
    }

    if (!restored)
    {
        /* Nothing usable was saved (missing or invalid state, state saved by a
           build that restored blank windows, or a file that no longer exists).
           Don't leave an empty, untitled "No manual entry" window behind;
           close it once restoration finishes. */
        dispatch_async(dispatch_get_main_queue(), ^{
            [self close];
        });
        return;
    }

    [[self windowControllers] makeObjectsPerformSelector:@selector(synchronizeWindowTitleWithDocumentName)];
}

@end
