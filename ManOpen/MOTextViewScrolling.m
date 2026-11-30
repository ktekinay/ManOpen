//
//  MOTextViewScrolling.m
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/30/26.
//

#import "MOTextViewScrolling.h"

void MOScrollTextViewRangeToTop(NSTextView *textView, NSRange range)
{
    NSLayoutManager *layout = textView.layoutManager;
    NSTextContainer *container = textView.textContainer;
    NSRange glyphRange = [layout glyphRangeForCharacterRange:range actualCharacterRange:NULL];
    NSRect rect = [layout boundingRectForGlyphRange:glyphRange inTextContainer:container];
    CGFloat height = NSHeight(textView.visibleRect);

    if (height > 0)
        rect.size.height = height;
    // Lay out a window's height from `range` on, so the view is tall enough to scroll there.
    [layout ensureLayoutForBoundingRect:rect inTextContainer:container];
    [textView scrollRectToVisible:rect];
}

NSUInteger MOTextViewCharacterIndexAtTop(NSTextView *textView)
{
    NSLayoutManager *layout = textView.layoutManager;
    NSPoint top = textView.visibleRect.origin;

    if (textView.textStorage.length == 0)
        return 0;
    top.x -= textView.textContainerOrigin.x;
    top.y -= textView.textContainerOrigin.y;
    return [layout characterIndexForGlyphAtIndex:[layout glyphIndexForPoint:top inTextContainer:textView.textContainer]];
}
