//
//  MOPageLookup.h
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/30/26.
//
//  Finding the file of a page opened by name, and showing that file as man(1)
//  does, so man's search runs once per page instead of twice (Plans 6.5, P2).
//  All of it runs off the main thread.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/* Runs a shell command (in ManOpen's command environment plus `extraEnvironment`) and returns its output. */
typedef NSData * _Nonnull (^MOCommandRunner)(NSString *command, NSDictionary<NSString *, NSString *> * _Nullable extraEnvironment);

/* What a lookup found: the page's name as installed, and its file (nil if there's none). */
@interface MOFoundPage : NSObject
@property(nonatomic, readonly, copy) NSString *name;
@property(nonatomic, readonly, copy, nullable) NSString *file;
@end

/* How a page's window is titled: "name(section)", or "name" with no section. */
NSString *MOManPageTitle(NSString *name, NSString * _Nullable section);

/*
 * The file `man -w` gives for `name` and `section`, searching `manPath` (passed
 * as -M; nil or empty means man's default path). nil if there's none, or the
 * name or section can't be a page's (then nothing runs).
 */
NSString * _Nullable MOManFileForName(NSString *name, NSString * _Nullable section,
                                      NSString * _Nullable manPath, MOCommandRunner run);

/*
 * The page a user asking for `name` gets (Plans 1a.15): the page of that name;
 * if there's none, the page with the lowercased name; then any installed page
 * whose name matches ignoring case, in man's search order. The found page's
 * name is spelled as installed. If nothing is found, the name is `name` and
 * the file nil.
 */
MOFoundPage *MOLookUpManPage(NSString *name, NSString * _Nullable section,
                             NSString * _Nullable manPath, MOCommandRunner run);

/*
 * The shell command that writes `file` (one `man -w` found) as man(1) shows it:
 * from the directory above its man* directory (where its .so requests point),
 * decompressed as man does, through mandoc. A preformatted page (in a cat*
 * directory) is only decompressed.
 */
NSString *MOManPageDisplayCommand(NSString *file);

/*
 * Opens a page asked for by name, from ManOpen or from outside it: a Service,
 * Terminal or openman (Plans 6.5, F2). A window titled as asked that's open
 * already comes forward at once with `show`. Otherwise the page is looked up
 * first, in the background, and no window opens until it's found. Then, on the
 * main thread, a window already showing the page found (asked for in another
 * case, or asked for again meanwhile) comes forward with `show`; only otherwise
 * does `create` make one, given the page found so it isn't looked up again.
 * Nothing found: `create` too, with no file.
 */
void MOOpenManPageNamed(NSString *name, NSString * _Nullable section, NSString * _Nullable manPath,
                        id _Nullable (^openWindowTitled)(NSString *title),
                        void (^show)(id open),
                        void (^create)(MOFoundPage *found));

NS_ASSUME_NONNULL_END
