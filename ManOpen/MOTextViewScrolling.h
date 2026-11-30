//
//  MOTextViewScrolling.h
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/30/26.
//

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

/*
 * Scrolls `textView` so `range` starts at the top of the window, as far as
 * the text allows (the Section menu, and keeping the reader's place after a
 * reload, Plans 1a.9).
 *
 * Right after the text is replaced, it's laid out only as far as `range`, so
 * the view is too short to put `range` at the top and the scroll stopped a
 * window's height short; each reload then crept up the page. The text a
 * window's height past `range` is laid out first.
 */
void MOScrollTextViewRangeToTop(NSTextView *textView, NSRange range);

/* The index of the character at the top of `textView`'s visible area (0 for no text). */
NSUInteger MOTextViewCharacterIndexAtTop(NSTextView *textView);

NS_ASSUME_NONNULL_END
