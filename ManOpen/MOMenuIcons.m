//
//  MOMenuIcons.m
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/30/26.
//

#import "MOMenuIcons.h"

NSString *MOMenuIconSymbolForAction(SEL action)
{
    if (action != NULL && action == NSSelectorFromString(@"copyURL:")) // ManWindowController
        return @"link";
    return nil;
}

static void AddIcons(NSMenu *menu)
{
    for (NSMenuItem *item in menu.itemArray)
    {
        NSString *symbol = MOMenuIconSymbolForAction(item.action);
        if (symbol != nil && item.image == nil)
            item.image = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:nil];
        if (item.submenu != nil)
            AddIcons(item.submenu);
    }
}

void MOAddMenuIcons(NSMenu *menu)
{
    if (@available(macOS 26.0, *))
        AddIcons(menu);
}
