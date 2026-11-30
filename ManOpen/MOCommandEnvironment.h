//
//  MOCommandEnvironment.h
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/13/26.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/*
 * Returns the environment for a man, apropos, or filter command run by ManOpen.
 *
 * ManOpen reads the output of man and apropos through a pipe, so it must not
 * depend on the user's pager settings. ManOpen inherits the environment of
 * whatever launched it; launched from a shell (directly, with open(1), or by
 * openman), that includes PAGER and friends. An interactive pager such as
 * pspg produces no output without a terminal, which made every page and
 * search come back empty.
 *
 * The result is a copy of `inherited` where:
 *   - MANPAGER, PAGER, and WHATISPAGER are set to "cat",
 *   - MANCOLOR is removed, so man(1) never pipes through "less -R",
 *   - the character encoding is UTF-8 (see below),
 * and then every entry in `extra` (for example MANPATH) is added on top.
 * All other inherited variables are passed through unchanged.
 *
 * Character encoding: mandoc writes characters outside ASCII only in a UTF-8
 * locale; otherwise each becomes "<?>". An app launched from Finder usually
 * inherits no locale at all, so a Japanese page or an emoji came out as
 * "<?>". When the inherited locale's encoding (LC_ALL, else LC_CTYPE, else
 * LANG) isn't UTF-8, LC_CTYPE is set to MOCommandCharacterLocale, which
 * changes only the encoding, not the language. If LC_ALL was what set it, its
 * value moves to LANG, so every other category stays as it was.
 */
extern NSString * const MOCommandCharacterLocale;


NSDictionary<NSString *, NSString *> *MOCommandEnvironment(NSDictionary<NSString *, NSString *> * _Nullable inherited,
                                                           NSDictionary<NSString *, NSString *> * _Nullable extra);

/*
 * The text a command wrote (finding Q7): UTF-8, which man and apropos write on
 * current macOS, so "™" and "‘" come through; Latin-1 if it isn't valid UTF-8,
 * which accepts any bytes. nil only for nil data.
 */
NSString * _Nullable MOStringFromCommandOutput(NSData * _Nullable output);

NS_ASSUME_NONNULL_END
