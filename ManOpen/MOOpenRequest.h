//
//  MOOpenRequest.h
//  ManOpen (Application)
//
//  Created by Kem Tekinay on 12/1/26.
//
//  A request from openman, as it arrives on ManOpen's message port (Plans 6.3,
//  finding S6). Any program can send one, so only what openman sends, in the
//  form it sends it, is taken from it; the rest is left out.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/* The most files, and the most pages or searches, taken from one request. */
extern const NSUInteger MOOpenRequestMaxItems;
/* The largest message read (bytes). openman's are well under 100 KB. */
extern const NSUInteger MOOpenRequestMaxMessageLength;

@interface MOOpenRequest : NSObject

/*
 * The request in `message`, an archived dictionary as openman sends it; nil
 * if it's too large or isn't one. Within it:
 *   - Files: absolute paths (strings starting with "/", at most PATH_MAX
 *     bytes); anything else in the list is left out;
 *   - NamesAndSections: dictionaries with a Name (a non-empty string of at
 *     most 1024 characters) and optionally a Section (a string); entries
 *     without a usable Name are left out, and a Section that isn't a string
 *     is dropped. Names and sections are checked again when looked up
 *     (MOManPageArguments), as from every other source;
 *   - Apropos: a number; anything else means no;
 *   - ManPath: a string of at most 4096 characters without NUL; anything
 *     else means none (Preferences' man path is used).
 * Each list keeps at most MOOpenRequestMaxItems entries.
 */
+ (nullable instancetype)requestFromMessage:(nullable NSData *)message;

@property(nonatomic, readonly, copy) NSArray<NSString *> *files;
/* Each has "Name", and "Section" if one was given. */
@property(nonatomic, readonly, copy) NSArray<NSDictionary<NSString *, NSString *> *> *namesAndSections;
@property(nonatomic, readonly) BOOL apropos;
@property(nonatomic, readonly, copy, nullable) NSString *manPath;

@end

NS_ASSUME_NONNULL_END
