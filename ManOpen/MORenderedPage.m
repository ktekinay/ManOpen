//
//  MORenderedPage.m
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/30/26.
//

#import "MORenderedPage.h"
#import "NSData+Utils.h"
#import "MOManPageStyle.h"

@interface MORenderedPage ()
@property(nonatomic, readwrite) NSTextStorage *text;
@property(nonatomic, readwrite) NSArray<NSString *> *sections;
@property(nonatomic, readwrite) NSArray<NSValue *> *sectionRanges;
@property(nonatomic, readwrite, nullable) NSData *htmlData;
@property(nonatomic, readwrite, nullable) NSFont *styledFont;
/* Shown after "No manual entry." if there's no page. */
@property(nonatomic, copy, nullable) NSString *errors;
@end

@implementation MORenderedPage

+ (instancetype)pageFromOutput:(NSData *)output
{
    return [self pageFromOutput:output errors:nil];
}

+ (instancetype)pageFromOutput:(NSData *)output errors:(NSString *)errors
{
    MORenderedPage *page = [[self alloc] init];
    NSTextStorage *text = nil;

    if (output.isRTFData)
        text = [[NSTextStorage alloc] initWithRTF:output documentAttributes:NULL];
    else if (output.length > 0)
        page.htmlData = output;

    page.errors = errors;
    [page finishWithText:text];
    return page;
}

+ (instancetype)noManualEntry
{
    MORenderedPage *page = [[self alloc] init];
    [page finishWithText:nil];
    return page;
}

- (void)resolveOnMainThread
{
    NSAssert([NSThread isMainThread], @"HTML is parsed on the main thread only");
    if (self.htmlData == nil)
        return;
    NSTextStorage *text = [[NSTextStorage alloc] initWithHTML:self.htmlData documentAttributes:NULL];
    self.htmlData = nil;
    [self finishWithText:text];
}

- (void)applyFont:(NSFont *)font textColor:(NSColor *)textColor
{
    if (self.htmlData != nil)
        return;

    NSSet<NSFont *> *originals = MOManPageOriginalFonts(self.text);
    __block NSDictionary<NSFont *, NSFont *> *conversions = nil;
    void (^convert)(void) = ^{ conversions = MOManPageFontConversions(originals, font); };
    if ([NSThread isMainThread])
        convert();
    else
        dispatch_sync(dispatch_get_main_queue(), convert);

    MOApplyManPageFonts(self.text, conversions, textColor);
    self.styledFont = font;
}

- (void)finishWithText:(NSTextStorage *)text
{
    if (text == nil)
        text = [[NSTextStorage alloc] init];
    if (self.htmlData == nil && [text.string rangeOfCharacterFromSet:[NSCharacterSet letterCharacterSet]].length == 0)
    {
        NSString *errors = [self.errors stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        [text.mutableString setString:(errors.length > 0) ? [@"\nNo manual entry.\n\n" stringByAppendingString:errors]
                                                          : @"\nNo manual entry."];
    }
    self.text = text;
    [self findSections];
}

/* cat2rtf -H marks headings with a font other than Courier. */
- (void)findSections
{
    NSMutableArray<NSString *> *sections = [NSMutableArray array];
    NSMutableArray<NSValue *> *ranges = [NSMutableArray array];
    NSTextStorage *text = self.text;
    NSUInteger index = 0;

    while (index < text.length)
    {
        NSRange range;
        NSFont *font = [text attribute:NSFontAttributeName atIndex:index effectiveRange:&range];
        if (font != nil && ![font.familyName isEqualToString:@"Courier"])
        {
            NSString *header = [text.string substringWithRange:range];
            // A heading is in capitals; error text sometimes isn't Courier either.
            if ([header rangeOfCharacterFromSet:[NSCharacterSet uppercaseLetterCharacterSet]].length > 0 &&
                [header rangeOfCharacterFromSet:[NSCharacterSet lowercaseLetterCharacterSet]].length == 0)
            {
                // The heading as the Section menu shows it: without its line break.
                NSString *name = [header stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                NSString *label = name;
                for (int count = 2; [sections containsObject:label]; count++)
                    label = [NSString stringWithFormat:@"%@ [%d]", name, count];
                [sections addObject:label];
                [ranges addObject:[NSValue valueWithRange:range]];
            }
        }
        index = NSMaxRange(range);
    }
    self.sections = sections;
    self.sectionRanges = ranges;
}

@end
