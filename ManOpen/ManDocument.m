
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
#import "MOPageLookup.h"

/* What a load produced: the page, and for a page opened by name, what the lookup found. */
@interface MOLoadedPage : NSObject
@property(nonatomic, strong) MORenderedPage *page;
@property(nonatomic, strong) MOFoundPage *found;
@end

@implementation MOLoadedPage
@end

@interface ManDocument ()
/* The man path a page opened by name is looked up in. */
@property(nonatomic, copy) NSString *manPath;
/* The page found before the window opened (Plans 6.5, F2), for the first load only. */
@property(nonatomic, strong) MOFoundPage *foundBeforeOpening;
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
                   noteRecent:(BOOL)noteRecent
{
    [self setFileType:@"man"];
    [self setShortTitle:title];
    
    self.xManPageURL = MOManPageURL(name, section); // from the name: the title has the section in it too (B1)
    
    self.restoreData = [[NSMutableDictionary alloc] initWithObjectsAndKeys:
                   name,    MORestoreNameKey,
                   title,   MORestoreTitleKey,
                   section, MORestoreSectionKey,
                   nil];
    
    self.manPath = manPath;

    [self loadPageNoteRecent:noteRecent];
}

/* Whether the page was opened by a name and section that could be a page's (Plans 6.0). */
- (BOOL)isPossiblePageName
{
    return MOManPageArguments(self.restoreData[MORestoreNameKey], self.restoreData[MORestoreSectionKey]) != nil;
}

/*
 * Looks the page up once, in the background, and shows the file found as man
 * shows it (Plans 6.5, F1); a page opened by name was found already, before its
 * window opened. A name that can't be a page's runs nothing: no manual entry.
 */
- (void)loadPageNoteRecent:(BOOL)noteRecent
{
    MOFoundPage *foundAlready = self.foundBeforeOpening;
    self.foundBeforeOpening = nil;
    NSString *name = self.restoreData[MORestoreNameKey];
    NSString *section = self.restoreData[MORestoreSectionKey];
    NSString *manPath = self.manPath;
    NSString *filter = [self filterCommand];
    NSFont *font = [[NSUserDefaults standardUserDefaults] manFont];
    __weak ManDocument *weakSelf = self;

    if (![self isPossiblePageName])
    {
        [self.loading cancel];
        self.loading = nil;
        self.readyPage = [MORenderedPage noManualEntry];
        [self showData];
        return;
    }

    [self loadWithWork:^MOLoadedPage *(MOBackgroundCommand *run) {
        MOLoadedPage *loaded = [[MOLoadedPage alloc] init];
        loaded.found = foundAlready ?: MOLookUpManPage(name, section, manPath, ^NSData *(NSString *command, NSDictionary *extraEnvironment) {
            return [run outputOfCommand:command extraEnvironment:extraEnvironment];
        });
        NSData *output = nil;
        if (loaded.found.file != nil)
            output = [run outputOfCommand:[NSString stringWithFormat:@"%@ | %@", MOManPageDisplayCommand(loaded.found.file), filter]
                         extraEnvironment:nil];
        loaded.page = [MORenderedPage pageFromOutput:output];
        [loaded.page applyFont:font textColor:MOManPageTextColor()];
        return loaded;
    } then:^(MOLoadedPage *loaded) {
        [weakSelf didFindPage:loaded.found noteRecent:noteRecent];
    }];
}

/*
 * A page opened by name was found before its window opened, under its installed
 * spelling (Plans 6.5, F2). A restored or reloaded one is looked up again in
 * its window, and may then take another spelling (Plans 1a.15), unless that page
 * is open already; then that one comes forward instead. The Recent menu gets
 * the file (F3).
 */
- (void)didFindPage:(MOFoundPage *)found noteRecent:(BOOL)noteRecent
{
    ManDocumentController *controller = [ManDocumentController sharedDocumentController];
    NSString *section = self.restoreData[MORestoreSectionKey];

    if (![found.name isEqualToString:self.restoreData[MORestoreNameKey]])
    {
        NSString *title = MOManPageTitle(found.name, section);
        ManDocument *open = [controller documentForTitle:title];
        if (open != nil && open != self)
        {
            [open showWindows];
            [self close];
            return;
        }
        self.shortTitle = title;
        self.xManPageURL = MOManPageURL(found.name, section);
        self.restoreData[MORestoreNameKey] = found.name;
        self.restoreData[MORestoreTitleKey] = title;
        [self.windowControllers makeObjectsPerformSelector:@selector(synchronizeWindowTitleWithDocumentName)];
        [self invalidateRestorableState];
    }
    if (noteRecent && found.file != nil)
        [controller noteNewRecentDocumentURL:[NSURL fileURLWithPath:found.file]];
}

- (instancetype)initWithPage:(MOFoundPage *)found section:(NSString *)section manPath:(NSString *)manPath
{
    self = [super init];
    if (self)
    {
        self.foundBeforeOpening = found;
        [self _loadDocumentWithName:found.name section:section manPath:manPath
                              title:MOManPageTitle(found.name, section) noteRecent:YES];
    }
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

        /* The user's font and colors, normally applied in the background already
           (Plans 6.5, F5). HTML, or a font changed in the meantime, is styled here. */
        @try
        {
            NSFont *font = [[NSUserDefaults standardUserDefaults] manFont];
            if (![page.styledFont isEqual:font])
                MOApplyManPageStyle(storage, font, MOManPageTextColor());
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
    NSFont *font = [[NSUserDefaults standardUserDefaults] manFont];

    [self loadWithWork:^MOLoadedPage *(MOBackgroundCommand *run) {
        MOLoadedPage *loaded = [[MOLoadedPage alloc] init];
        loaded.page = [MORenderedPage pageFromOutput:[run outputOfCommand:fullCommand extraEnvironment:nil]];
        [loaded.page applyFont:font textColor:MOManPageTextColor()];
        return loaded;
    } then:nil];
}

/* Runs `work` in the background, replacing a load still running; then `then`, and the page is shown. */
- (void)loadWithWork:(MOLoadedPage *(^)(MOBackgroundCommand *run))work then:(void (^)(MOLoadedPage *loaded))then
{
    __weak ManDocument *weakSelf = self;

    [self.loading cancel];
    self.readyPage = nil;
    self.loading = [MOBackgroundCommand runWork:work completion:^(MOLoadedPage *loaded) {
        ManDocument *document = weakSelf;
        document.loading = nil;
        if (then != nil)
            then(loaded);
        if (![[NSDocumentController sharedDocumentController].documents containsObject:document])
            return; // closed: the page was open in another window already
        document.readyPage = loaded.page;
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

    if (fileURL == nil && ![self isPossiblePageName])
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
        [self loadPageNoteRecent:NO]; // looked up again: an upgrade may have moved it (F4)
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
                              title:restoreInfo[MORestoreTitleKey]
                         noteRecent:NO];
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
