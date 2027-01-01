// SPDX-License-Identifier: GPL-3.0-or-later
//
//  WorseQuery.m
//  Minimal worse_query grant subset, adapted from WQ Files as vendored by
//  missuo/aircard-ios (GPL-3.0-or-later); technique by Taj C (forcequit),
//  https://github.com/forcequitOS/worse_query. See NOTICE.md.
//
//  How it works: the App Group container's Library/Caches is briefly
//  swapped for a symlink to the target folder (original preserved and
//  restored under a durable marker + flock), then a container query for
//  that App Group's Library/Caches part issues a sandbox extension token
//  that actually covers the target. The token is consumed and verified by
//  opening the target; failures are never cached by the Swift router.
//

#import "WorseQuery.h"
#import <dlfcn.h>
#import <errno.h>
#import <fcntl.h>
#import <stdio.h>
#import <string.h>
#import <sys/file.h>
#import <sys/param.h>
#import <sys/stat.h>
#import <sys/sysctl.h>
#import <unistd.h>
#import <xpc/xpc.h>

static WQLogCallback gLogger;
void wq_set_logger(WQLogCallback log) { gLogger = log; }

static void wq_log(NSString *format, ...) {
    int savedErrno = errno;
    va_list args;
    va_start(args, format);
    NSString *line = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
    NSLog(@"[worse_query] %@", line);
    if (gLogger) gLogger(NULL, line.UTF8String);
    errno = savedErrno;
}

static NSString *wq_errno(int err) {
    return [NSString stringWithFormat:@"%s (errno %d)", strerror(err), err];
}

static inline BOOL WQSameObject(const struct stat *a, const struct stat *b)
{
    return a->st_dev == b->st_dev && a->st_ino == b->st_ino;
}

// Only Apple's documented /var alias is allowed. Do not standardize away '..'
// before walking: every actual ancestor must be opened without following links.
static inline NSString *WQCanonicalVarPath(NSString *path)
{
    if ([path isEqualToString:@"/var"] || [path hasPrefix:@"/var/"])
        return [@"/private" stringByAppendingString:path];
    return path;
}

// What WQOpenDirectoryNoLinksReport tells its caller about how it got there.
typedef struct {
    int walkError;        // errno of the refused step, 0 if the walk went through
    BOOL singleOpen;      // reached by WQOpenDirectoryChecked instead
} WQNoLinksReport;

#ifdef WQ_ACCESS_SAFETY_TESTING
// Tests: refuse the walk at this component, as iOS 15's kernel does.
static NSString *WQTestRefusedComponent;
#endif

static inline BOOL WQWalkRefused(int err)
{
    // EINVAL: a kernel that rejects O_SEARCH outright.
    return err == EPERM || err == EACCES || err == EINVAL;
}

// Opens a directory in one call and proves afterwards that no link was
// followed: the opened directory's own path (F_GETPATH) must be exactly the
// requested one. A symlink anywhere along the way gives a different path.
// For kernels where the component walk below is refused: iOS 15 has no
// O_SEARCH, so each ancestor is opened for reading, which the sandbox refuses
// for the container parents, while a single open only needs to look them up.
static inline int WQOpenDirectoryChecked(NSString *path, int flags)
{
    path = WQCanonicalVarPath(path);
    if (![path hasPrefix:@"/"] || [path rangeOfString:@"\0"].location != NSNotFound) { errno = EINVAL; return -1; }
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    for (NSString *part in [path componentsSeparatedByString:@"/"]) {
        if (!part.length) continue;
        if ([part isEqualToString:@"."] || [part isEqualToString:@".."]) { errno = EINVAL; return -1; }
        [parts addObject:part];
    }
    NSString *wanted = [@"/" stringByAppendingString:[parts componentsJoinedByString:@"/"]];
    int mode = (flags == O_SEARCH) ? O_SEARCH : flags;
    int fd = open(wanted.fileSystemRepresentation, mode | O_DIRECTORY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0 && mode == O_SEARCH && WQWalkRefused(errno))
        fd = open(wanted.fileSystemRepresentation, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return -1;
    char real[MAXPATHLEN];
    if (fcntl(fd, F_GETPATH, real) != 0) { int err = errno; close(fd); errno = err; return -1; }
    NSString *got = [NSFileManager.defaultManager stringWithFileSystemRepresentation:real length:strlen(real)];
    if (!got || ![got.precomposedStringWithCanonicalMapping isEqualToString:wanted.precomposedStringWithCanonicalMapping]) {
        close(fd);
        errno = ELOOP;
        return -1;
    }
    return fd;
}

// Walks every component from "/" without following links. When a step is
// refused (see WQOpenDirectoryChecked), opens the whole path in one checked
// call instead; the report says which way it went.
static inline int WQOpenDirectoryNoLinksReport(NSString *path, int flags, WQNoLinksReport *report)
{
    if (report) *report = (WQNoLinksReport){0};
    path = WQCanonicalVarPath(path);
    if (![path hasPrefix:@"/"] || [path rangeOfString:@"\0"].location != NSNotFound) { errno = EINVAL; return -1; }
    // Ancestors need traversal, not enumeration. A file/folder-specific sandbox
    // extension need not grant read-directory rights on all container parents.
    int fd = open("/", O_SEARCH | O_CLOEXEC);
    if (fd < 0) return -1;
    for (NSString *part in [path componentsSeparatedByString:@"/"]) {
        if (!part.length) continue;
        if ([part isEqualToString:@"."] || [part isEqualToString:@".."]) { close(fd); errno = EINVAL; return -1; }
        int next = openat(fd, part.fileSystemRepresentation, O_SEARCH | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
#ifdef WQ_ACCESS_SAFETY_TESTING
        if (next >= 0 && [part isEqualToString:WQTestRefusedComponent]) { close(next); next = -1; errno = EPERM; }
#endif
        int err = errno;
        close(fd);
        if (next < 0) {
            if (!WQWalkRefused(err)) { errno = err; return -1; }
            int single = WQOpenDirectoryChecked(path, flags);
            if (single < 0) { errno = err; return -1; }
            if (report) *report = (WQNoLinksReport){ .walkError = err, .singleOpen = YES };
            return single;
        }
        fd = next;
    }
    if (flags == O_SEARCH) return fd;
    int result = openat(fd, ".", flags | O_DIRECTORY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    int err = errno;
    close(fd);
    if (result < 0) errno = err;
    return result;
}

static inline int WQOpenDirectoryNoLinksFlags(NSString *path, int flags)
{
    return WQOpenDirectoryNoLinksReport(path, flags, NULL);
}

static inline int WQOpenDirectoryNoLinks(NSString *path)
{
    return WQOpenDirectoryNoLinksFlags(path, O_RDONLY);
}

static inline BOOL WQSyncDirectory(int fd)
{
    int readable = openat(fd, ".", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (readable < 0) return NO;
    BOOL ok = fsync(readable) == 0;
    int err = errno;
    if (close(readable) != 0 && ok) { ok = NO; err = errno; }
    if (!ok) errno = err;
    return ok;
}

static inline int WQOpenRegularAt(int parent, const char *name, int flags, mode_t mode)
{
    // Never allow truncation before the file type has been verified.
    if (flags & O_TRUNC) { errno = EINVAL; return -1; }
    struct stat entry;
    if (fstatat(parent, name, &entry, AT_SYMLINK_NOFOLLOW) == 0) {
        if (!S_ISREG(entry.st_mode)) { errno = EINVAL; return -1; }
    } else if (errno != ENOENT || !(flags & O_CREAT)) return -1;
    int fd = openat(parent, name, flags | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC, mode);
    if (fd < 0) return -1;
    struct stat st = {0};
    if (fstat(fd, &st) != 0 || !S_ISREG(st.st_mode)) {
        int err = errno;
        if (!S_ISREG(st.st_mode)) err = EINVAL;
        close(fd); errno = err; return -1;
    }
    return fd;
}

static inline BOOL WQWriteBytes(int fd, NSData *data)
{
    const uint8_t *bytes = data.bytes;
    size_t done = 0;
    while (done < data.length) {
        ssize_t n = write(fd, bytes + done, data.length - done);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) { if (n == 0) errno = EIO; return NO; }
        done += (size_t)n;
    }
    return fsync(fd) == 0;
}

// A durable intent file precedes the rename. The preserved directory itself is
// never removed. Recovery accepts only our exact symlink or the original inode.
//
// Durability: this runs for every access grant (a Cache Cleaner scan makes
// over a thousand), so only the marker's contents are flushed. That flush is
// what recovery relies on: a marker that can't be read while the preserved
// directory exists must fail closed, so its contents have to reach the disk
// before Caches is renamed. The directory operations themselves need no flush:
// after an app crash or kill they are already in place, and APFS commits
// changes to one directory in order, so a power loss leaves one of the states
// WQCacheSwapRecover handles.
static const char *const WQCacheMarker = ".aircardnext-caches-swap.plist";
static const char *const WQCacheMarkerTemp = ".aircardnext-caches-swap.plist.tmp";
static const char *const WQCacheSaved = ".aircardnext-caches-preserved";

// An invalid marker means Begin never completed the marker write, so no swap
// should have started. It is safe to discard only when Caches is still a real
// directory and no preserved directory exists. Otherwise fail closed.
static inline BOOL WQCacheInvalidMarkerCanBeDiscarded(int library)
{
    struct stat saved, caches;
    if (fstatat(library, WQCacheSaved, &saved, AT_SYMLINK_NOFOLLOW) == 0) { errno = EEXIST; return NO; }
    if (errno != ENOENT) return NO;
    if (fstatat(library, "Caches", &caches, AT_SYMLINK_NOFOLLOW) != 0) return NO;
    if (!S_ISDIR(caches.st_mode)) { errno = EINVAL; return NO; }
    if (unlinkat(library, WQCacheMarker, 0) != 0) return NO;
    return fsync(library) == 0;
}

static inline BOOL WQCacheSwapRecover(int library)
{
    int marker = WQOpenRegularAt(library, WQCacheMarker, O_RDONLY, 0);
    if (marker < 0) {
        if (errno != ENOENT) return NO;
        struct stat saved;
        if (fstatat(library, WQCacheSaved, &saved, AT_SYMLINK_NOFOLLOW) == 0) { errno = EEXIST; return NO; }
        return errno == ENOENT;
    }
    struct stat ms;
    if (fstat(marker, &ms) != 0 || ms.st_size <= 0 || ms.st_size > 65536) {
        close(marker);
        errno = EINVAL;
        return WQCacheInvalidMarkerCanBeDiscarded(library);
    }
    NSMutableData *data = [NSMutableData dataWithLength:(NSUInteger)ms.st_size];
    size_t done = 0;
    while (done < data.length) {
        ssize_t n = read(marker, (uint8_t *)data.mutableBytes + done, data.length - done);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) {
            close(marker);
            errno = EIO;
            return WQCacheInvalidMarkerCanBeDiscarded(library);
        }
        done += (size_t)n;
    }
    close(marker);
    id record = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:nil];
    if (![record isKindOfClass:NSDictionary.class] || ![record[@"Format"] isEqual:@1] ||
        ![record[@"Device"] isKindOfClass:NSNumber.class] || ![record[@"Inode"] isKindOfClass:NSNumber.class] ||
        ![record[@"Target"] isKindOfClass:NSString.class]) {
        errno = EINVAL;
        return WQCacheInvalidMarkerCanBeDiscarded(library);
    }
    struct stat original = {0}, current = {0};
    original.st_dev = [record[@"Device"] intValue];
    original.st_ino = [record[@"Inode"] unsignedLongLongValue];
    BOOL savedExists = fstatat(library, WQCacheSaved, &original, AT_SYMLINK_NOFOLLOW) == 0;
    if (!savedExists && errno != ENOENT) return NO;
    struct stat expected = {0};
    expected.st_dev = [record[@"Device"] intValue];
    expected.st_ino = [record[@"Inode"] unsignedLongLongValue];
    if (savedExists && (!S_ISDIR(original.st_mode) || !WQSameObject(&original, &expected))) { errno = EINVAL; return NO; }
    BOOL cachesExists = fstatat(library, "Caches", &current, AT_SYMLINK_NOFOLLOW) == 0;
    if (!cachesExists && errno != ENOENT) return NO;
    if (savedExists) {
        if (cachesExists) {
            char link[65536];
            ssize_t n = S_ISLNK(current.st_mode) ? readlinkat(library, "Caches", link, sizeof(link) - 1) : -1;
            if (n < 0) { errno = EEXIST; return NO; }
            link[n] = 0;
            // The link was created from the target's file-system form, which
            // decomposes characters (é, ü, Hangul): compare in that form, or a
            // precomposed target never matches and the swap stays stuck.
            NSString *recorded = record[@"Target"];
            BOOL ours = [recorded isEqualToString:[NSString stringWithUTF8String:link] ?: @""] ||
                (recorded.length && strcmp(link, recorded.fileSystemRepresentation) == 0);
            if (!ours) { errno = EEXIST; return NO; }
            if (unlinkat(library, "Caches", 0) != 0) return NO;
        }
        if (renameatx_np(library, WQCacheSaved, library, "Caches", RENAME_EXCL) != 0) return NO;
    } else if (!cachesExists || !S_ISDIR(current.st_mode) || !WQSameObject(&current, &expected)) {
        errno = EINVAL; return NO;
    }
    return unlinkat(library, WQCacheMarker, 0) == 0;
}

// Normal startup performs no writes. Only an existing recovery marker or saved
// directory opens the same cross-process lock used by token issuance.
static inline BOOL WQRecoverCacheSwapAtPath(NSString *libraryPath)
{
    int library = WQOpenDirectoryNoLinks(libraryPath);
    if (library < 0) return errno == ENOENT;
    struct stat st;
    BOOL marker = fstatat(library, WQCacheMarker, &st, AT_SYMLINK_NOFOLLOW) == 0;
    int markerError = marker ? 0 : errno;
    BOOL saved = fstatat(library, WQCacheSaved, &st, AT_SYMLINK_NOFOLLOW) == 0;
    int savedError = saved ? 0 : errno;
    if ((!marker && markerError != ENOENT) || (!saved && savedError != ENOENT)) { close(library); return NO; }
    if (!marker && !saved) { close(library); return YES; }
    int lock = WQOpenRegularAt(library, ".aircardnext-caches-lock", O_RDWR | O_CREAT, 0600);
    BOOL ok = lock >= 0 && flock(lock, LOCK_EX | LOCK_NB) == 0 && WQCacheSwapRecover(library);
    int error = errno;
    if (lock >= 0) close(lock);
    close(library);
    if (!ok) errno = error;
    return ok;
}

// Manual repair (the startup check's Reset Access Cache): puts Library/Caches
// back to a plain folder whatever state it is in, e.g. a symbolic link left
// by another worse_query app sharing the App Group (issue #42). Nothing is
// deleted: anything in the way is renamed to .aircardnext-caches-reset-<id>. `done`
// gets a short description of the steps, for the Log.
static inline BOOL WQCacheSwapReset(int library, NSMutableArray<NSString *> *done)
{
    if (unlinkat(library, WQCacheMarkerTemp, 0) == 0) [done addObject:@"removed the temporary marker"];
    NSString *(^aside)(void) = ^NSString *{ return [@".aircardnext-caches-reset-" stringByAppendingString:NSUUID.UUID.UUIDString]; };
    struct stat st;
    if (fstatat(library, "Caches", &st, AT_SYMLINK_NOFOLLOW) == 0) {
        if (S_ISLNK(st.st_mode)) {
            if (unlinkat(library, "Caches", 0) != 0) return NO;
            [done addObject:@"removed the Caches link"];
        } else if (!S_ISDIR(st.st_mode)) {
            NSString *name = aside();
            if (renameatx_np(library, "Caches", library, name.fileSystemRepresentation, RENAME_EXCL) != 0) return NO;
            [done addObject:[@"moved a non-folder Caches to " stringByAppendingString:name]];
        }
    } else if (errno != ENOENT) return NO;
    if (fstatat(library, WQCacheSaved, &st, AT_SYMLINK_NOFOLLOW) == 0) {
        BOOL cachesFree = fstatat(library, "Caches", &st, AT_SYMLINK_NOFOLLOW) != 0 && errno == ENOENT;
        if (cachesFree) {
            if (renameatx_np(library, WQCacheSaved, library, "Caches", RENAME_EXCL) != 0) return NO;
            [done addObject:@"restored the preserved Caches"];
        } else {
            NSString *name = aside();
            if (renameatx_np(library, WQCacheSaved, library, name.fileSystemRepresentation, RENAME_EXCL) != 0) return NO;
            [done addObject:[@"moved the preserved Caches to " stringByAppendingString:name]];
        }
    } else if (errno != ENOENT) return NO;
    if (unlinkat(library, WQCacheMarker, 0) == 0) [done addObject:@"removed the swap marker"];
    else if (errno != ENOENT) return NO;
    if (fstatat(library, "Caches", &st, AT_SYMLINK_NOFOLLOW) != 0) {
        if (errno != ENOENT || mkdirat(library, "Caches", 0755) != 0) return NO;
        [done addObject:@"created Caches"];
    } else if (!S_ISDIR(st.st_mode)) { errno = EINVAL; return NO; }
    return fsync(library) == 0;
}

// Explicit repair only (Reset Access Cache). Token requests keep refusing a
// .aircardnext-caches-lock that is not a regular file. Repair moves such an entry (a
// link, folder, pipe...) aside with a no-replace rename to
// .aircardnext-caches-lock-quarantine-<id>; its target and contents are never
// followed, opened or removed. Then a new regular lock is created exclusively.
// Returns the open lock descriptor, or -1 with errno set.
static const char *const WQCacheLock = ".aircardnext-caches-lock";
static inline int WQCacheLockOpenForRepair(int library, NSMutableArray<NSString *> *done)
{
    int lock = WQOpenRegularAt(library, WQCacheLock, O_RDWR | O_CREAT, 0600);
    if (lock >= 0) return lock;
    struct stat st;
    if (fstatat(library, WQCacheLock, &st, AT_SYMLINK_NOFOLLOW) != 0) return -1;
    if (S_ISREG(st.st_mode)) { errno = EBUSY; return -1; }   // a regular lock that still could not be opened
    NSString *name = [@".aircardnext-caches-lock-quarantine-" stringByAppendingString:NSUUID.UUID.UUIDString];
    if (renameatx_np(library, WQCacheLock, library, name.fileSystemRepresentation, RENAME_EXCL) != 0) return -1;
    struct stat moved;
    BOOL same = fstatat(library, name.fileSystemRepresentation, &moved, AT_SYMLINK_NOFOLLOW) == 0 && WQSameObject(&moved, &st);
    NSString *kind = S_ISLNK(st.st_mode) ? @"link" : S_ISDIR(st.st_mode) ? @"folder" : @"special file";
    [done addObject:[NSString stringWithFormat:@"moved a non-regular lock (%@%@) to %@", kind,
                     same ? @"" : @", replaced meanwhile", name]];
    lock = WQOpenRegularAt(library, WQCacheLock, O_RDWR | O_CREAT | O_EXCL, 0600);
    if (lock < 0) return -1;
    if (fsync(library) != 0) { int err = errno; close(lock); errno = err; return -1; }
    [done addObject:@"created a new lock"];
    return lock;
}

static inline BOOL WQCacheSwapBegin(int library, NSString *target)
{
    if (!WQCacheSwapRecover(library)) return NO;
    struct stat st;
    if (fstatat(library, "Caches", &st, AT_SYMLINK_NOFOLLOW) != 0) {
        if (errno != ENOENT || mkdirat(library, "Caches", 0755) != 0 ||
            fstatat(library, "Caches", &st, AT_SYMLINK_NOFOLLOW) != 0) return NO;
    }
    if (!S_ISDIR(st.st_mode)) { errno = EINVAL; return NO; }
    NSDictionary *record = @{ @"Format": @1, @"Device": @(st.st_dev), @"Inode": @(st.st_ino), @"Target": target };
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:record format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    if (!data) { errno = EINVAL; return NO; }
    // A failed marker write must never leave a partial marker behind: write a
    // temporary sibling, flush it, then atomically rename it into place.
    unlinkat(library, WQCacheMarkerTemp, 0);
    int marker = WQOpenRegularAt(library, WQCacheMarkerTemp, O_WRONLY | O_CREAT | O_EXCL, 0600);
    if (marker < 0) return NO;
    BOOL durable = WQWriteBytes(marker, data);   // flushes the marker's contents
    if (close(marker) != 0) durable = NO;
    if (!durable) {
        unlinkat(library, WQCacheMarkerTemp, 0);
        return NO;
    }
    if (renameatx_np(library, WQCacheMarkerTemp, library, WQCacheMarker, RENAME_EXCL) != 0) {
        unlinkat(library, WQCacheMarkerTemp, 0);
        return NO;
    }
    if (renameatx_np(library, "Caches", library, WQCacheSaved, RENAME_EXCL) != 0) return NO;
    return symlinkat(target.fileSystemRepresentation, library, "Caches") == 0;
}

// The App Group folder the container manager hands out tokens for. Inside
// LiveContainer, NSFileManager returns a stand-in under LiveContainer's own
// group (<real group>/LiveContainer/Data/AppGroup/<id>); the token is for the
// real group's Library/Caches, so swapping the stand-in never works (#65).
static inline NSString *WQGroupRootForPath(NSString *path)
{
    if (!path.length) return nil;
    NSRange lc = [path rangeOfString:@"/LiveContainer/Data/AppGroup/"];
    if (lc.location == NSNotFound) return path;
    NSString *real = [path substringToIndex:lc.location];
    // Only a container directly under Shared/AppGroup qualifies.
    NSString *parent = WQCanonicalVarPath(real.stringByDeletingLastPathComponent);
    if (![parent isEqualToString:@"/private/var/mobile/Containers/Shared/AppGroup"]) return path;
    return real;
}

// The group container root from the path an App Group token covers:
// "/private/var/mobile/Containers/Shared/AppGroup/<one name>/Library/Caches"
// gives ".../AppGroup/<one name>"; anything else gives nil.
static inline NSString *WQGroupRootFromTokenPath(NSString *path)
{
    if (!path.length) return nil;
    NSString *p = WQCanonicalVarPath(path);
    if (![p hasSuffix:@"/Library/Caches"]) return nil;
    NSString *root = [p substringToIndex:p.length - @"/Library/Caches".length];
    if (![root.stringByDeletingLastPathComponent isEqualToString:@"/private/var/mobile/Containers/Shared/AppGroup"]) return nil;
    NSString *name = root.lastPathComponent;
    if (!name.length || [name isEqualToString:@"."] || [name isEqualToString:@".."]) return nil;
    return root;
}

// Apple patched worse_query in iOS 27.3 beta 2 (build 24C5049d; beta 1 was
// 24C5037i and still works). `build` is kern.osversion, e.g. "24C5049d":
// iOS major - 3 as a number, a letter per minor-release train, then the build
// (betas 5xxx, releases below 1000). Patched: every later train and iOS, and
// in the 24C train every build except betas before 24C5049. NO for an
// unreadable build.
static inline BOOL WQWorseQueryPatchedBuild(NSString *build)
{
    const char *s = build.UTF8String;
    if (!s) return NO;
    int major = 0, number = 0, digits = 0;
    while (*s >= '0' && *s <= '9') { major = major * 10 + (*s++ - '0'); digits++; }
    if (!digits || *s < 'A' || *s > 'Z') return NO;
    char train = *s++;
    digits = 0;
    while (*s >= '0' && *s <= '9' && digits < 6) { number = number * 10 + (*s++ - '0'); digits++; }
    if (!digits) return NO;
    if (major != 24) return major > 24;
    if (train != 'C') return train > 'C';
    return !(number >= 5000 && number < 5049);
}

#pragma mark - App group

typedef struct __SecTask *SecTaskRef;
extern SecTaskRef SecTaskCreateFromSelf(CFAllocatorRef allocator);
extern CFTypeRef SecTaskCopyValueForEntitlement(SecTaskRef task, CFStringRef entitlement, CFErrorRef *error);

static int64_t wq_query_token_ex(NSString *group, BOOL altFlags, BOOL consumeIt, NSString **covered);
static void wq_release_handle(int64_t handle);

static NSString *wq_token_group_root(NSString *group) {
    for (int alt = 0; alt < 2; alt++) {
        NSString *covered = nil;
        (void)wq_query_token_ex(group, alt == 1, NO, &covered);
        NSString *root = WQGroupRootFromTokenPath(covered);
        if (root) return root;
    }
    return nil;
}

static NSString *wq_cm_group_path(NSString *group) {
    void *mgr = dlopen("/usr/lib/system/libsystem_containermanager.dylib", RTLD_NOW | RTLD_LOCAL);
    if (!mgr) return nil;
    void *(*create)(void) = (void *(*)(void))dlsym(mgr, "container_query_create");
    void (*setClass)(void *, uint64_t) = (void (*)(void *, uint64_t))dlsym(mgr, "container_query_set_class");
    void (*setGroups)(void *, xpc_object_t) = (void (*)(void *, xpc_object_t))dlsym(mgr, "container_query_set_group_identifiers");
    void (*iterate)(void *, bool (^)(void *)) = (void (*)(void *, bool (^)(void *)))dlsym(mgr, "container_query_iterate_results_sync");
    void (*freeQuery)(void *) = (void (*)(void *))dlsym(mgr, "container_query_free");
    const char *(*getPath)(void *) = (const char *(*)(void *))dlsym(mgr, "container_object_get_path");
    __block NSString *found = nil;
    if (create && setClass && setGroups && iterate && freeQuery && getPath) {
        void *query = create();
        if (query) {
            setClass(query, 7);   // app group container
            setGroups(query, xpc_string_create(group.UTF8String));
            iterate(query, ^bool(void *object) {
                const char *path = object ? getPath(object) : NULL;
                if (path && path[0]) { found = @(path); return false; }
                return true;
            });
            freeQuery(query);
        }
    }
    dlclose(mgr);
    return found.length ? found : nil;
}

static BOOL wq_is_dir(NSString *path) {
    struct stat st;
    return path.length && lstat(path.fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode);
}

static NSString *wq_group_root(NSString *group) {
    if (!group) return nil;
    static NSMutableDictionary<NSString *, NSString *> *roots;
    static NSLock *lock;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ roots = [NSMutableDictionary new]; lock = [NSLock new]; });
    [lock lock];
    NSString *cached = roots[group];
    [lock unlock];
    if (cached) return cached;
    NSString *path = [NSFileManager.defaultManager containerURLForSecurityApplicationGroupIdentifier:group].path;
    NSString *root = nil;
    BOOL canAskTokens = NSProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26;
    NSString *tokenRoot = canAskTokens ? wq_token_group_root(group) : nil;
    if (tokenRoot && wq_is_dir(tokenRoot)) {
        root = tokenRoot;
    } else {
        NSString *managed = WQCanonicalVarPath(wq_cm_group_path(group) ?: @"");
        if (wq_is_dir(managed)) root = managed;
    }
    if (!root) {
        root = WQGroupRootForPath(path);
        if (root && ![root isEqualToString:path] && !wq_is_dir(root)) root = path;
    }
    if (!root) return nil;
    [lock lock];
    roots[group] = root;
    [lock unlock];
    return root;
}

NSString *wq_app_group(void) {
    static NSString *group;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSArray *groups = nil;
        SecTaskRef task = SecTaskCreateFromSelf(kCFAllocatorDefault);
        if (task) {
            CFTypeRef value = SecTaskCopyValueForEntitlement(task, CFSTR("com.apple.security.application-groups"), NULL);
            if (value) groups = (__bridge_transfer NSArray *)value;
            CFRelease(task);
        }
        // Prefer a group whose NSFileManager folder is the one tokens are
        // issued for (LiveContainer stand-ins disagree); else the first
        // group with a reachable root. A group stripped or rewritten by
        // signing simply yields no root and the router uses hotd0g.
        NSMutableArray *ordered = [NSMutableArray new];
        for (id candidate in groups) {
            if (![candidate isKindOfClass:NSString.class]) continue;
            NSString *fm = [NSFileManager.defaultManager containerURLForSecurityApplicationGroupIdentifier:candidate].path;
            BOOL canAsk = NSProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26;
            NSString *token = canAsk ? wq_token_group_root(candidate) : nil;
            BOOL agrees = fm.length && token && [token isEqualToString:WQCanonicalVarPath(fm)];
            if (agrees) { [ordered insertObject:candidate atIndex:0]; break; }
            [ordered addObject:candidate];
        }
        for (id candidate in groups)
            if ([candidate isKindOfClass:NSString.class] && ![ordered containsObject:candidate])
                [ordered addObject:candidate];
        for (NSString *candidate in ordered) {
            NSString *root = wq_group_root(candidate);
            if (root) {
                group = candidate;
                if (NSProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26 &&
                    !WQRecoverCacheSwapAtPath([root stringByAppendingPathComponent:@"Library"]))
                    wq_log(@"app-group cache recovery requires attention; preserved contents retained");
                break;
            }
        }
        wq_log(@"app group: %@ (entitled: %@)", group ?: @"NONE",
               groups.count ? [groups componentsJoinedByString:@", "] : @"none");
    });
    return group;
}

#pragma mark - Availability

static BOOL wq_supported_os(void) {
    if (NSProcessInfo.processInfo.operatingSystemVersion.majorVersion < 26) return NO;
    static BOOL patched;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        char build[32] = {0};
        size_t len = sizeof build - 1;
        BOOL have = sysctlbyname("kern.osversion", build, &len, NULL, 0) == 0;
        // Unreadable build: assume unpatched; a failed grant falls back.
        patched = have && WQWorseQueryPatchedBuild(@(build));
    });
    return !patched;
}

BOOL wq_available(void) {
    if (!wq_supported_os()) return NO;
    return wq_app_group() != nil;
}

#pragma mark - Token query

typedef void *(*cq_create_fn)(void);
typedef void (*cq_set_u64_fn)(void *, uint64_t);
typedef void (*cq_set_ids_fn)(void *, xpc_object_t);
typedef void *(*cq_result_fn)(void *);
typedef void (*cq_free_fn)(void *);
typedef char *(*cq_token_fn)(void *);
typedef int64_t (*ext_consume_fn)(const char *);

static void wq_release_handle(int64_t handle) {
    typedef int (*ext_release_fn)(int64_t);
    static ext_release_fn release;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ release = (ext_release_fn)dlsym(RTLD_DEFAULT, "sandbox_extension_release"); });
    if (release && handle >= 0) release(handle);
}

// consumeIt NO: only ask which path the token covers, without using it.
static int64_t wq_query_token_ex(NSString *group, BOOL altFlags, BOOL consumeIt, NSString **covered) {
    if (covered) *covered = nil;
    static void *mgr;
    static cq_create_fn create;
    static cq_set_u64_fn setClass, setFlags, setPart;
    static cq_set_ids_fn setGroups;
    static cq_result_fn single;
    static cq_free_fn freeQuery;
    static cq_token_fn copyToken;
    static ext_consume_fn consume;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        mgr = dlopen("/usr/lib/system/libsystem_containermanager.dylib", RTLD_NOW | RTLD_LOCAL);
        if (!mgr) return;
        create = (cq_create_fn)dlsym(mgr, "container_query_create");
        setClass = (cq_set_u64_fn)dlsym(mgr, "container_query_set_class");
        setGroups = (cq_set_ids_fn)dlsym(mgr, "container_query_set_group_identifiers");
        setFlags = (cq_set_u64_fn)dlsym(mgr, "container_query_operation_set_flags");
        setPart = (cq_set_u64_fn)dlsym(mgr, "container_query_operation_set_part");
        single = (cq_result_fn)dlsym(mgr, "container_query_get_single_result");
        freeQuery = (cq_free_fn)dlsym(mgr, "container_query_free");
        copyToken = (cq_token_fn)dlsym(mgr, "container_copy_sandbox_token");
        consume = (ext_consume_fn)dlsym(RTLD_DEFAULT, "sandbox_extension_consume");
    });
    if (!create || !setClass || !setGroups || !setFlags || !setPart || !single || !freeQuery || !copyToken || !consume)
        return -2;
    void *query = create();
    if (!query) return -3;
    char *token = NULL;
    @try {
        setClass(query, 7);  // app group container
        setGroups(query, xpc_string_create(group.UTF8String));
        setPart(query, 3);   // Library/Caches
        setFlags(query, altFlags ? 0x0000000800000000ULL : 0x0000008000000000ULL);
        void *result = single(query);
        token = result ? copyToken(result) : NULL;
        if (token && covered) {
            NSString *text = @(token) ?: @"";
            NSRange last = [text rangeOfString:@";" options:NSBackwardsSearch];
            if (last.location != NSNotFound) *covered = [text substringFromIndex:NSMaxRange(last)];
        }
        if (!consumeIt) return token ? 0 : (result ? -6 : -5);
        int64_t handle = token ? consume(token) : (result ? -6 : -5);
        return token && handle < 0 ? -7 : handle;
    } @finally {
        if (token) free(token);
        freeQuery(query);
    }
}

#pragma mark - Cache swap query

static BOOL wq_reset_access_cache(NSString **errorText) {
    NSString *group = wq_app_group();
    NSString *root = wq_group_root(group);
    if (!root) { if (errorText) *errorText = @"the App Group is missing"; return NO; }
    NSString *libraryPath = [root stringByAppendingPathComponent:@"Library"];
    [NSFileManager.defaultManager createDirectoryAtPath:libraryPath withIntermediateDirectories:YES attributes:nil error:nil];
    int library = WQOpenDirectoryNoLinks(libraryPath);
    if (library < 0) { if (errorText) *errorText = wq_errno(errno); return NO; }
    NSMutableArray<NSString *> *done = [NSMutableArray new];
    int lock = WQCacheLockOpenForRepair(library, done);
    if (lock < 0 || flock(lock, LOCK_EX | LOCK_NB) != 0) {
        int err = errno;
        if (lock >= 0) close(lock);
        close(library);
        if (errorText) *errorText = wq_errno(err);
        return NO;
    }
    BOOL ok = WQCacheSwapReset(library, done);
    int err = errno;
    close(lock);
    close(library);
    wq_log(@"access cache reset: %@%@", done.count ? [done componentsJoinedByString:@", "] : @"nothing to repair",
           ok ? @"" : [NSString stringWithFormat:@"; FAILED: %@", wq_errno(err)]);
    if (!ok && errorText) *errorText = wq_errno(err);
    return ok;
}

// One query for `target`: swap Caches, ask, restore. Negative codes:
// -1 unavailable, -4 busy/io, -5 cache state blocks the query (repairable),
// other negatives from the token query itself.
static int64_t wq_query(NSString *target, BOOL altFlags) {
    if (NSProcessInfo.processInfo.operatingSystemVersion.majorVersion < 26) return -1;
    NSString *group = wq_app_group();
    if (!group) return -1;
    NSString *root = wq_group_root(group);
    if (!root) return -1;
    NSString *libraryPath = [root stringByAppendingPathComponent:@"Library"];
    if (![NSFileManager.defaultManager createDirectoryAtPath:libraryPath
                                 withIntermediateDirectories:YES attributes:nil error:nil])
        return -4;
    int library = WQOpenDirectoryNoLinks(libraryPath);
    if (library < 0) return -4;
    int lock = WQOpenRegularAt(library, WQCacheLock, O_RDWR | O_CREAT, 0600);
    if (lock < 0 || flock(lock, LOCK_EX | LOCK_NB) != 0) {
        BOOL malformed = lock < 0 && (errno == EINVAL || errno == ELOOP || errno == EISDIR);
        if (lock >= 0) close(lock);
        close(library);
        return malformed ? -5 : -4;
    }
    int64_t handle = -4;
    @try {
        if (WQCacheSwapBegin(library, target)) {
            handle = wq_query_token_ex(group, altFlags, YES, NULL);
        } else {
            handle = -5;
            wq_log(@"access cache can't start a query: %@", wq_errno(errno));
        }
    } @catch (NSException *exception) {
        wq_log(@"token query exception: %@", exception.reason);
        handle = -9;
    } @finally {
        if (!WQCacheSwapRecover(library)) {
            wq_log(@"token cache recovery failed (%@); preserved contents retained", wq_errno(errno));
            if (handle >= 0) wq_release_handle(handle);
            if (handle != -5) handle = -8;
        }
        close(lock);
        close(library);
    }
    return handle;
}

#pragma mark - Grant

// Only EPERM counts as "the token didn't help"; EACCES/ENOENT are ordinary
// filesystem answers a token never changes.
static BOOL wq_grant_opens(NSString *path) {
    int fd;
    do { fd = open(path.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC); }
    while (fd < 0 && errno == EINTR);
    if (fd >= 0) { close(fd); return YES; }
    return errno != EPERM;
}

// Consumed handles are kept (bounded, LRU) so the extension stays alive;
// the Swift router caches which paths succeeded.
static NSMutableDictionary<NSString *, NSNumber *> *gHandles;
static NSMutableArray<NSString *> *gHandleOrder;
static NSLock *gGrantLock;
static const NSUInteger kMaxHandles = 192;

static void wq_store_handle(NSString *path, int64_t handle) {
    [gGrantLock lock];
    if (gHandles[path]) {
        wq_release_handle(gHandles[path].longLongValue);
        [gHandleOrder removeObject:path];
    }
    while (gHandleOrder.count >= kMaxHandles) {
        NSString *oldest = gHandleOrder.firstObject;
        wq_release_handle(gHandles[oldest].longLongValue);
        [gHandles removeObjectForKey:oldest];
        [gHandleOrder removeObjectAtIndex:0];
    }
    gHandles[path] = @(handle);
    [gHandleOrder addObject:path];
    [gGrantLock unlock];
}

static NSDictionary<NSString *, id> *wq_grant_path_locked(NSString *path);

NSDictionary<NSString *, id> *wq_grant_path(NSString *path) {
    // Serialize: the cache swap is flock-guarded across processes, and the
    // remembered query flags are process state; concurrent grants would
    // otherwise fail busy and needlessly fall back.
    static NSLock *serialize;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ serialize = [NSLock new]; });
    [serialize lock];
    NSDictionary<NSString *, id> *result = wq_grant_path_locked(path);
    [serialize unlock];
    return result;
}

static NSDictionary<NSString *, id> *wq_grant_path_locked(NSString *path) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gHandles = [NSMutableDictionary new];
        gHandleOrder = [NSMutableArray new];
        gGrantLock = [NSLock new];
    });
    NSString *target = WQCanonicalVarPath(path.stringByStandardizingPath);
    if (!wq_supported_os())
        return @{ @"ok": @NO, @"detail": @"worse_query is patched or absent on this iOS build" };
    if (!wq_app_group())
        return @{ @"ok": @NO, @"detail": @"no App Group entitlement survived signing" };
    struct stat st;
    if (lstat(target.fileSystemRepresentation, &st) != 0)
        return @{ @"ok": @NO, @"detail": [NSString stringWithFormat:@"target not statable: %@", wq_errno(errno)] };

    // iOS 26 needs the alternative flags, 27 the standard set; remember
    // whichever first works, and try the other when a token doesn't open.
    static int preferAlt = -1;
    BOOL altFirst = preferAlt >= 0 ? (BOOL)preferAlt
        : NSProcessInfo.processInfo.operatingSystemVersion.majorVersion < 27;
    int64_t handle = wq_query(target, altFirst);
    if (handle == -5) {
        static CFAbsoluteTime lastRepair;
        if (CFAbsoluteTimeGetCurrent() - lastRepair > 60) {
            lastRepair = CFAbsoluteTimeGetCurrent();
            NSString *error = nil;
            BOOL repaired = wq_reset_access_cache(&error);
            wq_log(@"access cache repaired automatically%@", repaired ? @"" :
                   [NSString stringWithFormat:@" — FAILED: %@", error ?: @"?"]);
            if (repaired) handle = wq_query(target, altFirst);
        }
    }
    BOOL usedAlt = altFirst;
    if (handle >= 0 && !wq_grant_opens(target)) {
        wq_log(@"token for %@ doesn't open it (%@ flags); trying the other flags",
               target, altFirst ? @"alternative" : @"standard");
        wq_release_handle(handle);
        handle = -8;
    }
    if (handle < 0 && handle != -1 && handle != -2) {
        int64_t alt = wq_query(target, !altFirst);
        if (alt >= 0 && !wq_grant_opens(target)) {
            wq_release_handle(alt);
            alt = -8;
        }
        if (alt >= 0) { handle = alt; usedAlt = !altFirst; }
    }
    if (handle < 0)
        return @{ @"ok": @NO, @"detail": [NSString stringWithFormat:@"query refused (code %lld)", handle] };
    if (preferAlt < 0) preferAlt = usedAlt;
    wq_store_handle(target, handle);
    return @{ @"ok": @YES, @"detail": usedAlt ? @"alternative flags" : @"standard flags" };
}
