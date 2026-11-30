
#import "NSData+Utils.h"
#import <Foundation/NSException.h>
#import <libc.h>
#import <ctype.h>

@implementation NSData (Utils)

/* YES if `bytes` (of `length`) has the C string `prefix` at `index`. Never reads past `length`. */
static BOOL HasPrefixAt(const unsigned char *bytes, NSUInteger length, NSUInteger index, const char *prefix)
{
    size_t prefixLength = strlen(prefix);
    return index <= length && length - index >= prefixLength && memcmp(bytes + index, prefix, prefixLength) == 0;
}

/*
 * Checks the data to see if it looks like the start of an nroff file.
 * Derived from logic in FreeBSD's file(1) command. Every read is checked
 * against the data's length: NSData isn't NUL-terminated, and an empty or
 * short header must not read past its end (finding S4).
 */
- (BOOL)isNroffData
{
    const unsigned char *bytes = [self bytes];
    NSUInteger length = [self length];
    NSUInteger i = 0;

    if (bytes == NULL || length == 0)
        return NO;

#define MATCH(str) HasPrefixAt(bytes, length, i, str)

    while (i < length && isspace(bytes[i])) i++;

    /* Some X11R6 pages have a weird #pragma line at the start */
    if (MATCH("#pragma"))
    {
        const unsigned char *nextline = memchr(bytes + i, '\n', length - i);
        if (nextline != NULL) {
            i = (NSUInteger)(nextline - bytes);
            while (i < length && isspace(bytes[i])) i++;
        }
    }

    /* A line holding only "." is an empty request, which roff ignores (jq.1 starts with one). */
    while (i < length && bytes[i] == '.')
    {
        NSUInteger j = i + 1;
        while (j < length && (bytes[j] == ' ' || bytes[j] == '\t')) j++;
        if (j >= length || (bytes[j] != '\n' && bytes[j] != '\r'))
            break;
        i = j;
        while (i < length && isspace(bytes[i])) i++;
    }

    /* If not at the beginning of a line, bail. */
    if (!(i == 0 || bytes[i-1] == '\n' || bytes[i-1] == '\r')) return NO;

    /* Try for some common prefixes: .\", '\", '.\", \", and .\<sp> */
    if (MATCH(".\\\""))  return YES;
    if (MATCH("'\\\""))  return YES;
    if (MATCH("'.\\\"")) return YES;
    if (MATCH("\\\""))   return YES;
    if (MATCH(".\\ "))   return YES;
    if (MATCH("\\.\""))  return YES;  // found this on a joke man page

    /*
     * Now check for .[letter][letter], and .\" again.  In either case,
     * allow spaces after the '.'
     */
    if (i < length && bytes[i] == '.')
    {
        /* skip over '.' and whitespace */
        i++;
        while (i < length && isspace(bytes[i])) i++;

        if (length - i >= 2)
        {
            if (isalnum(bytes[i]) && isalnum(bytes[i+1])) return YES;
            if (bytes[i] == '\\' && bytes[i+1] == '"')    return YES;
        }
    }

#undef MATCH
    return NO;
}

- (BOOL)hasPrefixBytes:(void *)bytes length:(NSUInteger)len
{
    if ([self length] < len) return NO;
    return (memcmp([self bytes], bytes, (size_t)len) == 0);
}

- (BOOL)isRTFData
{
    char *header = "{\\rtf";
    return [self hasPrefixBytes:header length:strlen(header)];
}

- (BOOL)isGzipData
{
    return ([self hasPrefixBytes:"\037\235" length:2] ||    // compress(1) header
            [self hasPrefixBytes:"\037\213" length:2]);     // gzip(1) header
}

/* Very rough check -- see if more than a third of the first 100 bytes have the high bit set */
- (BOOL)isBinaryData
{
    NSUInteger checklen = MIN((NSUInteger)100, [self length]);
    NSUInteger i;
    NSUInteger badByteCount = 0;
    unsigned const char *bytes = [self bytes];

    if (checklen == 0) return NO;
    for (i=0; i<checklen; i++, bytes++)
        if (*bytes == '\0' || !isascii((int)*bytes)) badByteCount++;

    return (badByteCount > 0) && (checklen / badByteCount) <= 2;
}

@end

#import <sys/types.h>
#import <errno.h>
#import <assert.h>

@implementation NSFileHandle (Utils)

/*
 * The NSData -readDataToEndOfFile method does not deal with EINTR errors, which in most
 * cases is fine, but sometimes not when running under a debugger.  So... this is more to help
 * folks working on the code, rather the users ;-)
 */
- (NSData *)readDataToEndOfFileIgnoreInterrupt
{
    int fd = [self fileDescriptor];
    size_t offset = 0;
    size_t allocated = 16384;
    unsigned char *bytes = malloc(allocated);
    ssize_t bytesRead;
    
    do {
        if (offset >= allocated) {
            allocated *= 2;
            bytes = reallocf(bytes, allocated);
        }
        assert(bytes != NULL);

        do {
            bytesRead = read(fd, bytes + offset, allocated - offset);
        } while (bytesRead < 0 && ((errno == EINTR) || (errno == EAGAIN) || (errno == EWOULDBLOCK)));
        
        if (bytesRead > 0) {
            offset += bytesRead;
        }

    } while (bytesRead > 0);
    
    if (bytesRead < 0) {
        free(bytes);
        [NSException raise:NSFileHandleOperationException format:@"%s: %s", __FUNCTION__, strerror(errno)];
    }

    bytes = reallocf(bytes, offset);
    return [NSData dataWithBytesNoCopy:bytes length:(NSUInteger)offset];
}

@end
