//
//  MOMenuIcons.h
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/30/26.
//

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

/*
 * Since macOS 26, menus show an icon beside standard items such as Copy and
 * Paste. The system knows nothing of ManOpen's own items, so Copy URL, between
 * the two, had none. This gives ManOpen's items the matching SF Symbol (Copy
 * URL: "link", as Safari's Copy Link) everywhere in `menu` and its submenus.
 * An item that already has an image keeps it. Before macOS 26, menus show no
 * icons, so nothing changes there.
 */
void MOAddMenuIcons(NSMenu *menu);

/* The SF Symbol for an item with `action`, or nil. Doesn't depend on the macOS version. */
NSString * _Nullable MOMenuIconSymbolForAction(SEL _Nullable action);

NS_ASSUME_NONNULL_END
