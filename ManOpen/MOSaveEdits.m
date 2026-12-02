//
//  MOSaveEdits.m
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 12/2/26.
//

#import "MOSaveEdits.h"

void MOSaveEditsWhenClosing(NSWindow *window)
{
    __weak NSWindow *weakWindow = window;
    void (^endEditing)(NSNotification *) = ^(NSNotification *notification) {
        NSWindow *closing = weakWindow;
        if (closing != nil && ![closing makeFirstResponder:nil])
            [closing endEditingFor:nil];
    };

    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserverForName:NSWindowWillCloseNotification object:window queue:nil usingBlock:endEditing];
    // Quitting doesn't close windows.
    [center addObserverForName:NSApplicationWillTerminateNotification object:nil queue:nil usingBlock:endEditing];
}
