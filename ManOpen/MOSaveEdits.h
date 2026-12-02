//
//  MOSaveEdits.h
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 12/2/26.
//
//  A text field bound to a setting saves what was typed when editing ends:
//  Return, Tab, or clicking into another field. Closing the window doesn't end
//  editing, so typing followed by closing the window (or quitting) would be
//  lost, although the field still shows it when the window is opened again.
//

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

/*
 * From now on, whenever `window` closes, however it's closed, and when
 * ManOpen quits, editing in it ends, so what was typed is saved.
 */
void MOSaveEditsWhenClosing(NSWindow *window);

NS_ASSUME_NONNULL_END
