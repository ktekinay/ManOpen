//
//  MOServiceFiles.h
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 11/30/26.
//
//  The files the "Open File in ManOpen" service is asked to open (Plans 1a.16).
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/*
 * File URLs for selected text: one path per line, surrounding spaces ignored.
 * A line may be an absolute path, a path starting with "~", or a file: URL.
 * Anything else (a relative path, a web address, a sentence) is skipped, since
 * the service has no folder to resolve it against.
 */
NSArray<NSURL *> *MOFileURLsFromServiceText(NSString * _Nullable text);

NS_ASSUME_NONNULL_END
