//
//  MOFormatterCommand.h
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/30/26.
//
//  The command that formats a man page file opened in ManOpen (Preferences ▸
//  "Formatter for man page files"; Plans finding R1).
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/* The preference key, kept from earlier versions: "NroffCommand". */
extern NSString * const MOFormatterCommandKey;

/*
 * The default: mandoc(1), which man(1) itself formats pages with, so a file
 * looks the same as the page opened by name. "%@" stands for the file.
 */
extern NSString * const MODefaultFormatterCommand; // "/usr/bin/mandoc '%@'"

/*
 * One-time cleanup at launch: earlier versions stored their default,
 * "nroff -mandoc '%@'", which no longer works because macOS no longer has
 * nroff. It's removed, so the current default applies. Any other command was
 * chosen by the user and is kept. Call before registering defaults.
 */
void MOMigrateFormatterCommand(NSUserDefaults *defaults);

/*
 * The shell command that formats `path` with `format`, in which "%@" (or
 * "'%@'") stands for the file. The path is quoted, so any file name works.
 * A gzipped file is decompressed first and the formatter reads it from its
 * input. A format without "%@" is used as it is.
 */
NSString *MOFormatterCommandForFile(NSString *format, NSString *path, BOOL isGzip);

NS_ASSUME_NONNULL_END
