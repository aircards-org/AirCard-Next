// SPDX-License-Identifier: GPL-3.0-only
//
//  Hotd0g.swift
//  Dual-channel access: worse_query (WorseQuery.{h,m}) and the AirBeep
//  hotd0g shim (Hotd0gShim.{h,m}), routed per grant request. Automatic
//  tries worse_query first and falls back to hotd0g in the same request;
//  where worse_query cannot work (patched build, App Group stripped by
//  signing) every route still reaches hotd0g. Successful grants are
//  cached per path; failures never are.
//
//  The shim reconnects after an interrupted/invalidated XPC connection and
//  writes files in place without pre-truncating instead of Foundation's
//  atomic temp-file + rename, which the granted sandbox extension does not
//  always cover. Facet's status-bar and call-tone tools go through it.
//

import Foundation
import Darwin

enum Hotd0gError: LocalizedError {
    case xpc(String)
    case access(String)
    case io(String)

    var errorDescription: String? {
        switch self {
        case .xpc(let s): return L("Could not reach the helper service: ") + s
        case .access(let s): return L("Could not obtain access: ") + s
        case .io(let s): return L("Read/write failed: ") + s
        }
    }
}

enum Hotd0g {
    /// Serializes verified writes so a rollback cannot interleave with
    /// another write to the same file. Recursive because writeVerified
    /// calls write/writeCreating/remove, which may re-enter via grant.
    private static let writeLock = NSRecursiveLock()

    // MARK: - Dictionary helpers

    private static func dict(_ value: Any?) -> [String: Any] {
        if let d = value as? [String: Any] { return d }
        if let d = value as? NSDictionary {
            var out: [String: Any] = [:]
            for (k, v) in d { if let k = k as? String { out[k] = v } }
            return out
        }
        return [:]
    }

    private static func check(_ result: [String: Any]) throws {
        if result["ok"] as? Bool == true { return }
        let stage = result["stage"] as? String ?? "?"
        let detail = result["detail"] as? String ?? "unknown"
        switch stage {
        case "connect", "interrupted", "timeout": throw Hotd0gError.xpc(detail)
        case "open", "read", "write": throw Hotd0gError.io(detail)
        default: throw Hotd0gError.access(detail)
        }
    }

    // MARK: - External sandbox tokens (blobswap / hotd0g helper compatibility)

    private static let tokenDefaultsKey = "Facet.sandboxTokens.v1"
    private static let tokenLock = NSLock()
    private static var consumedRoots: Set<String> = []

    static var activeTokenPaths: [String] {
        tokenLock.lock()
        defer { tokenLock.unlock() }
        return consumedRoots.sorted()
    }

    static var savedTokenStrings: [String] {
        UserDefaults.standard.stringArray(forKey: tokenDefaultsKey) ?? []
    }

    private static func extractPath(from token: String) -> String? {
        let parts = token.split(separator: ";")
        guard let last = parts.last else { return nil }
        let path = String(last).trimmingCharacters(in: .whitespacesAndNewlines)
        return path.hasPrefix("/") ? path : nil
    }

    private static func normalizePath(_ path: String) -> String {
        var p = path
        while p.count > 1 && p.hasSuffix("/") { p.removeLast() }
        if p.hasPrefix("/var/") { p = "/private" + p }
        return p
    }

    static func hasTokenCoverage(for path: String) -> Bool {
        if isUnsandboxed { return true }
        let target = normalizePath(path)
        tokenLock.lock()
        let roots = consumedRoots
        tokenLock.unlock()
        for root in roots {
            if target == root || target.hasPrefix(root + "/") {
                return true
            }
        }
        return false
    }

    /// Consumes any previously saved external sandbox tokens on launch.
    @discardableResult
    static func consumeSavedTokens() -> [String] {
        let saved = savedTokenStrings
        guard !saved.isEmpty else { return [] }
        var okRoots: Set<String> = []
        for raw in saved {
            if hd_consume_token(raw) >= 0, let p = extractPath(from: raw) {
                okRoots.insert(normalizePath(p))
            }
        }
        tokenLock.lock()
        consumedRoots.formUnion(okRoots)
        let all = consumedRoots.sorted()
        tokenLock.unlock()
        return all
    }

    /// Parses one or more newline-separated sandbox-extension tokens (e.g. copied
    /// from YangJiiii/blobswap), consumes them immediately, and persists valid ones.
    @discardableResult
    static func importTokens(_ raw: String) -> (consumed: Int, paths: [String]) {
        let candidates = raw
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var validTokens = savedTokenStrings
        var consumedCount = 0
        var addedPaths: [String] = []

        for tok in candidates {
            if hd_consume_token(tok) >= 0 {
                consumedCount += 1
                if let p = extractPath(from: tok) {
                    let norm = normalizePath(p)
                    tokenLock.lock()
                    consumedRoots.insert(norm)
                    tokenLock.unlock()
                    addedPaths.append(norm)
                }
                if !validTokens.contains(tok) {
                    validTokens.append(tok)
                }
            }
        }
        if consumedCount > 0 {
            UserDefaults.standard.set(validTokens, forKey: tokenDefaultsKey)
        }
        return (consumedCount, addedPaths)
    }

    static func clearImportedTokens() {
        UserDefaults.standard.removeObject(forKey: tokenDefaultsKey)
        tokenLock.lock()
        consumedRoots.removeAll()
        tokenLock.unlock()
    }

    // MARK: - Connection

    // MARK: - Channel routing

    private static let routeDefaultsKey = "AccessRoute.v1"
    private static let routeLock = NSLock()
    private static var routeState = RouteState(
        route: AccessRoute(rawValue: UserDefaults.standard.integer(forKey: routeDefaultsKey)) ?? .automatic)
    private static var grantedPaths: [String: AccessChannel] = [:]
    private static var lastChannel: AccessChannel?

    static var route: AccessRoute {
        get {
            routeLock.lock(); defer { routeLock.unlock() }
            return routeState.route
        }
        set {
            routeLock.lock()
            // Grants from the old route must not answer for the new
            // one; they are re-requested on next use, and completions
            // still in flight from the old route are rejected by
            // generation. The consumed extensions themselves stay
            // valid until process exit. During a write/restore
            // transaction the change is deferred until it ends.
            let changed = routeState.requestRoute(newValue)
            let deferred = routeState.hasPendingRoute
            if changed {
                grantedPaths.removeAll()
                lastChannel = nil
                UserDefaults.standard.set(routeState.route.rawValue, forKey: routeDefaultsKey)
            }
            routeLock.unlock()
            if deferred {
                FacetLog.shared.append("[access] route change to \(newValue.label) deferred until the current write finishes")
            } else {
                FacetLog.shared.append("[access] route set to \(newValue.label)")
            }
        }
    }

    /// Generation of the current route; cached roots and grants are
    /// only valid for the generation that acquired them.
    static var routeGeneration: Int {
        routeLock.lock(); defer { routeLock.unlock() }
        return routeState.generation
    }

    /// Marks a write/restore transaction: route changes are deferred
    /// until the matching endTransaction, so a transaction never
    /// switches channel halfway through.
    static func beginTransaction() {
        routeLock.lock()
        routeState.beginTransaction()
        routeLock.unlock()
    }

    static func endTransaction() {
        routeLock.lock()
        let changed = routeState.endTransaction()
        if changed {
            grantedPaths.removeAll()
            lastChannel = nil
            UserDefaults.standard.set(routeState.route.rawValue, forKey: routeDefaultsKey)
        }
        let label = routeState.route.label
        routeLock.unlock()
        if changed {
            FacetLog.shared.append("[access] deferred route change applied: \(label)")
        }
    }

    /// True when worse_query is eligible here: supported OS build plus
    /// the exact App Group entitlement with a matching container.
    /// Eligibility is not a grant; a request can still fail.
    static var worseQueryAvailable: Bool { wq_available() }

    static var appGroup: String? { wq_app_group() }

    /// Channel that granted the most recent request, for diagnostics.
    static var lastGrantChannel: AccessChannel? {
        routeLock.lock(); defer { routeLock.unlock() }
        return lastChannel
    }

    /// False only in worse_query-only route where that channel works:
    /// shim-direct hotd0g I/O must not bypass the user's route choice.
    private static var hotd0gAllowed: Bool {
        route.channelOrder(worseQueryAvailable: worseQueryAvailable).contains(.hotd0g)
    }

    /// Where an access grant actually came from, for diagnostics.
    /// Imported tokens and an unsandboxed process are not hotd0g.
    enum GrantProvenance: Equatable {
        case channel(AccessChannel)
        case importedToken
        case unsandboxed

        var label: String {
            switch self {
            case .channel(let channel): return channel.label
            case .importedToken: return "imported token"
            case .unsandboxed: return "unsandboxed"
            }
        }
    }

    /// Records a verified grant only when the route has not changed
    /// since the request started. Returns false for a stale
    /// completion, which must not repopulate the cleared cache.
    private static func recordGrant(_ path: String, _ channel: AccessChannel,
                                    generation: Int) -> Bool {
        routeLock.lock(); defer { routeLock.unlock() }
        guard routeState.isCurrent(generation) else { return false }
        grantedPaths[normalizePath(path)] = channel
        lastChannel = channel
        return true
    }

    private static func evictGrant(for path: String) {
        let target = normalizePath(path)
        routeLock.lock()
        grantedPaths.removeValue(forKey: target)
        for root in Array(grantedPaths.keys) where target.hasPrefix(root + "/") {
            grantedPaths.removeValue(forKey: root)
        }
        routeLock.unlock()
    }

    private static func cachedChannel(for path: String) -> AccessChannel? {
        let target = normalizePath(path)
        routeLock.lock(); defer { routeLock.unlock() }
        if let channel = grantedPaths[target] { return channel }
        // A granted folder covers everything beneath it.
        for (root, channel) in grantedPaths where target.hasPrefix(root + "/") {
            return channel
        }
        return nil
    }

    /// Verifies a grant by actually opening the target. Only a
    /// successful open is success: ENOENT, EPERM, EACCES, ELOOP,
    /// EMFILE and every other errno are failures that must not be
    /// cached as a successful grant.
    private static func verifyGrantOpens(_ path: String) -> GrantVerification {
        var fd: Int32 = -1
        repeat { fd = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK) } while fd < 0 && errno == EINTR
        if fd >= 0 { close(fd); return .opened }
        return GrantVerification.classify(errnoValue: errno)
    }

    /// Eligibility summary for diagnostics: what could grant access,
    /// kept separate from what any particular operation actually used.
    static func eligibilitySummary() -> String {
        var parts: [String] = []
        parts.append("worse_query " + (worseQueryAvailable ? "eligible" : "unavailable"))
        parts.append("hotd0g probe " + (dict(hd_connect())["ok"] as? Bool == true ? "ok" : "failed"))
        if !activeTokenPaths.isEmpty {
            parts.append("imported tokens: \(activeTokenPaths.count)")
        }
        if isUnsandboxed { parts.append("unsandboxed") }
        return parts.joined(separator: ", ")
    }

    /// True when the binary carries the TrollStore no-sandbox entitlement, so
    /// every system path is reachable with a plain syscall and hotd0g's XPC
    /// grant dance is unnecessary. Probed once against a directory no sandboxed
    /// app can open and no hotd0g token ever covers, so token order can't fool it.
    static let isUnsandboxed: Bool = {
        let fd = open("/private/var/mobile/Media", O_RDONLY | O_DIRECTORY)
        if fd >= 0 { close(fd); return true }
        return false
    }()

    /// Grants access to `path`, verifying by actually opening it, and
    /// reports where the grant came from. Failures are never cached;
    /// a cached grant that no longer opens is evicted and re-requested.
    @discardableResult
    static func grant(_ path: String) throws -> GrantProvenance {
        if isUnsandboxed { return .unsandboxed }
        if hasTokenCoverage(for: path), verifyGrantOpens(path).isSuccess {
            return .importedToken
        }
        // Restart once if the route changes mid-request, so the grant
        // that answers is always from the current route.
        for _ in 0..<2 {
            routeLock.lock()
            let generation = routeState.generation
            let order = routeState.route.channelOrder(worseQueryAvailable: worseQueryAvailable)
            routeLock.unlock()
            if let channel = cachedChannel(for: path) {
                if verifyGrantOpens(path).isSuccess {
                    return .channel(channel)
                }
                evictGrant(for: path)
            }
            var failures: [String] = []
            var stale = false
            for channel in order {
                switch channel {
                case .worseQuery:
                    let result = dict(wq_grant_path(path))
                    guard result["ok"] as? Bool == true else {
                        failures.append("worse_query: \(result["detail"] as? String ?? "refused")")
                        continue
                    }
                    guard verifyGrantOpens(path).isSuccess else {
                        failures.append("worse_query: grant did not open the target")
                        continue
                    }
                    guard recordGrant(path, .worseQuery, generation: generation) else {
                        stale = true
                        break
                    }
                    return .channel(.worseQuery)
                case .hotd0g:
                    do {
                        try check(dict(hd_grant_path(path)))
                    } catch {
                        failures.append("hotd0g: \(error.localizedDescription)")
                        continue
                    }
                    // Verify by actually opening: a grant the sandbox
                    // still refuses must fall through to the next
                    // channel instead of failing later inside file I/O.
                    guard verifyGrantOpens(path).isSuccess else {
                        failures.append("hotd0g: grant did not open the target")
                        continue
                    }
                    guard recordGrant(path, .hotd0g, generation: generation) else {
                        stale = true
                        break
                    }
                    return .channel(.hotd0g)
                }
            }
            if stale { continue }
            // Failures are not cached: the next request retries.
            throw Hotd0gError.access(failures.joined(separator: "; "))
        }
        throw Hotd0gError.access("access route changed during the grant request")
    }

    // MARK: - File I/O

    /// Reads a whole file, or nil when it does not exist.
    static func readOptional(_ path: String) throws -> Data? {
        // A routed grant (either channel) covers the parent folder, so a
        // plain open works; the shim's own hotd0g read stays as fallback
        // where the route allows hotd0g.
        var grantError: Error?
        if !hasTokenCoverage(for: path), !isUnsandboxed {
            do { try grant((path as NSString).deletingLastPathComponent) }
            catch { grantError = error }
        }
        if hasTokenCoverage(for: path) || cachedChannel(for: path) != nil
            || cachedChannel(for: (path as NSString).deletingLastPathComponent) != nil
            || isUnsandboxed {
            var fd: Int32 = -1
            repeat { fd = open(path, O_RDONLY) } while fd < 0 && errno == EINTR
            if fd < 0 {
                if errno == ENOENT { return nil }
                throw Hotd0gError.io(String(cString: strerror(errno)) + " (open)")
            }
            defer { close(fd) }
            var out = Data()
            var buf = [UInt8](repeating: 0, count: 16384)
            while true {
                let n = Darwin.read(fd, &buf, buf.count)
                if n < 0 && errno == EINTR { continue }
                if n > 0 {
                    out.append(contentsOf: buf[0..<n])
                } else if n == 0 {
                    break
                } else {
                    throw Hotd0gError.io(String(cString: strerror(errno)) + " (read)")
                }
            }
            return out
        }
        guard hotd0gAllowed else {
            throw grantError ?? Hotd0gError.access("worse_query grant did not cover the parent folder")
        }
        let result = dict(hd_read_file(path))
        if result["ok"] as? Bool == true { return result["data"] as? Data ?? Data() }
        if (result["errnoValue"] as? NSNumber)?.int32Value == ENOENT { return nil }
        try check(result)
        return nil
    }

    private static func writeDescriptor(_ fd: Int32, _ data: Data) throws {
        var writeErrno: Int32 = 0
        var ok = true
        data.withUnsafeBytes { raw in
            var remaining = raw.count
            var base = raw.baseAddress
            while remaining > 0 {
                guard let ptr = base else { break }
                let n = Darwin.write(fd, ptr, remaining)
                if n < 0 && errno == EINTR { continue }
                if n <= 0 {
                    writeErrno = n < 0 ? errno : EIO
                    ok = false
                    break
                }
                remaining -= n
                base = ptr.advanced(by: n)
            }
        }
        if !ok {
            throw Hotd0gError.io(String(cString: strerror(writeErrno)) + " (write)")
        }
        var truncRes: Int32 = 0
        repeat { truncRes = Darwin.ftruncate(fd, off_t(data.count)) } while truncRes < 0 && errno == EINTR
        guard truncRes == 0 else {
            throw Hotd0gError.io(String(cString: strerror(errno)) + " (ftruncate)")
        }
        var syncRes: Int32 = 0
        repeat { syncRes = Darwin.fsync(fd) } while syncRes < 0 && errno == EINTR
        guard syncRes == 0 else {
            throw Hotd0gError.io(String(cString: strerror(errno)) + " (fsync)")
        }
    }

    /// Writes in place without pre-truncating on open (truncates only after all
    /// bytes land, retrying on EINTR). The file must already exist.
    static func write(_ path: String, _ data: Data) throws {
        var grantError: Error?
        if !hasTokenCoverage(for: path), !isUnsandboxed {
            do { try grant((path as NSString).deletingLastPathComponent) }
            catch { grantError = error }
        }
        if hasTokenCoverage(for: path)
            || cachedChannel(for: (path as NSString).deletingLastPathComponent) != nil
            || isUnsandboxed {
            var fd: Int32 = -1
            repeat { fd = open(path, O_WRONLY) } while fd < 0 && errno == EINTR
            guard fd >= 0 else {
                throw Hotd0gError.io(String(cString: strerror(errno)) + " (open)")
            }
            var needsClose = true
            defer { if needsClose { close(fd) } }
            try writeDescriptor(fd, data)
            needsClose = false
            guard close(fd) == 0 else {
                throw Hotd0gError.io(String(cString: strerror(errno)) + " (close)")
            }
            return
        }
        guard hotd0gAllowed else {
            throw grantError ?? Hotd0gError.access("worse_query grant did not cover the parent folder")
        }
        try check(dict(hd_write_file(path, data)))
    }

    /// Writes, creating the file if needed: grant the parent directory, then
    /// open with O_CREAT (without O_TRUNC so a failed write does not zero out
    /// an existing file before bytes are written). The consumed sandbox
    /// extension is process-wide, so the
    /// Darwin open here sees the same access the shim's own writes do.
    static func writeCreating(_ path: String, _ data: Data) throws {
        let dir = (path as NSString).deletingLastPathComponent
        try grant(dir)
        try openWriteCreate(path, data, regrantDir: dir)
    }

    private static func openWriteCreate(_ path: String, _ data: Data, regrantDir dir: String) throws {
        var fd: Int32 = -1
        repeat { fd = open(path, O_CREAT | O_WRONLY, 0o644) } while fd < 0 && errno == EINTR
        if fd < 0, errno == EACCES || errno == EPERM {
            try grant(dir)
            repeat { fd = open(path, O_CREAT | O_WRONLY, 0o644) } while fd < 0 && errno == EINTR
        }
        guard fd >= 0 else {
            throw Hotd0gError.io(String(cString: strerror(errno)) + " (open)")
        }
        var needsClose = true
        defer { if needsClose { close(fd) } }
        try writeDescriptor(fd, data)
        needsClose = false
        guard close(fd) == 0 else {
            throw Hotd0gError.io(String(cString: strerror(errno)) + " (close)")
        }
    }

    /// Transactional write with byte-for-byte readback verification and automatic
    /// rollback to the prior file state if writing or verification fails.
    /// In-place writing is not crash-atomic (the granted access does not
    /// cover temp-file siblings); rollback covers in-process failures.
    static func writeVerified(_ path: String, _ data: Data, creating: Bool) throws {
        writeLock.lock()
        defer { writeLock.unlock() }
        if creating {
            // The pre-read needs the same directory access as the write.
            try grant((path as NSString).deletingLastPathComponent)
        }
        // Identity guard: never follow a symlink, and only roll back the
        // exact file this operation touched. A dangling symlink reads as
        // absent, so without this a failed create would unlink it.
        func identity() -> (dev: dev_t, ino: ino_t, isSymlink: Bool)? {
            var st = stat()
            guard lstat(path, &st) == 0 else { return nil }
            return (st.st_dev, st.st_ino, (st.st_mode & S_IFMT) == S_IFLNK)
        }
        if let before = identity(), before.isSymlink {
            throw Hotd0gError.io("refusing to write through symlink \((path as NSString).lastPathComponent)")
        }
        let beforeIdentity = identity()
        let previous = try readOptional(path)
        do {
            if creating {
                try writeCreating(path, data)
            } else {
                try write(path, data)
            }
            guard let actual = try readOptional(path), actual == data else {
                throw Hotd0gError.io("readback mismatch after writing \((path as NSString).lastPathComponent)")
            }
        } catch {
            // Roll back through the same mechanism as the forward write,
            // and verify it; surface a compound error if rollback fails.
            // Skip rollback entirely when the file identity changed under
            // us (concurrent replacement) — restoring by pathname would
            // destroy someone else's update.
            if let beforeIdentity {
                guard let now = identity(), now.dev == beforeIdentity.dev,
                      now.ino == beforeIdentity.ino, !now.isSymlink else {
                    throw Hotd0gError.io("\(error.localizedDescription); file changed concurrently, rollback skipped")
                }
            }
            do {
                if let previous {
                    if creating {
                        try writeCreating(path, previous)
                    } else {
                        try write(path, previous)
                    }
                    guard try readOptional(path) == previous else {
                        throw Hotd0gError.io("rollback readback mismatch")
                    }
                } else if creating {
                    // Only delete a file whose contents look like our own
                    // (possibly partial) forward write; unrelated content
                    // means someone else created it meanwhile.
                    if let actual = try readOptional(path) {
                        if data.starts(with: actual) {
                            try Self.remove(path)
                        } else {
                            throw Hotd0gError.io("file created concurrently, rollback skipped")
                        }
                    }
                }
            } catch let rollbackError {
                throw Hotd0gError.io("\(error.localizedDescription); rollback also failed: \(rollbackError.localizedDescription)")
            }
            throw error
        }
    }

    /// Removes a file after granting its parent directory.
    static func remove(_ path: String) throws {
        let dir = (path as NSString).deletingLastPathComponent
        try grant(dir)
        if unlink(path) != 0, errno != ENOENT {
            throw Hotd0gError.io(String(cString: strerror(errno)) + " (unlink)")
        }
    }

    /// Grants access to the nearest existing ancestor and creates `path` (including intermediate directories).
    static func ensureDirectory(_ path: String) throws {
        let norm = normalizePath(path)
        var probe = norm
        while probe.count > 1 {
            var st = stat()
            if stat(probe, &st) == 0 {
                _ = try? grant(probe)
                break
            }
            let parent = (probe as NSString).deletingLastPathComponent
            if parent == probe { break }
            _ = try? grant(parent)
            probe = parent
        }
        _ = try? grant("/private/var/mobile/Library")

        let comps = norm.split(separator: "/").map(String.init)
        var current = ""
        for comp in comps {
            current += "/" + comp
            var st = stat()
            if stat(current, &st) == 0 { continue }
            if mkdir(current, 0o755) != 0 && errno != EEXIST {
                let parent = (current as NSString).deletingLastPathComponent
                _ = try? grant(parent)
                if mkdir(current, 0o755) != 0 && errno != EEXIST {
                    throw Hotd0gError.io("mkdir \((current as NSString).lastPathComponent): " + String(cString: strerror(errno)))
                }
            }
        }
    }

    static func fileExists(_ path: String) -> Bool {
        let norm = normalizePath(path)
        let dir = (norm as NSString).deletingLastPathComponent
        _ = try? grant(dir)
        var st = stat()
        if stat(norm, &st) == 0 { return true }
        _ = try? grant("/private/var/mobile/Library")
        return stat(norm, &st) == 0
    }

    static func modificationDate(_ path: String) -> Date? {
        let norm = normalizePath(path)
        let dir = (norm as NSString).deletingLastPathComponent
        _ = try? grant(dir)
        var st = stat()
        if stat(norm, &st) != 0 {
            _ = try? grant("/private/var/mobile/Library")
            guard stat(norm, &st) == 0 else { return nil }
        }
        let sec = TimeInterval(st.st_mtimespec.tv_sec) + TimeInterval(st.st_mtimespec.tv_nsec) / 1_000_000_000
        return Date(timeIntervalSince1970: sec)
    }

    static func listDirectory(_ path: String) -> [String] {
        let norm = normalizePath(path)
        _ = try? grant(norm)
        var dp = opendir(norm)
        if dp == nil {
            _ = try? grant((norm as NSString).deletingLastPathComponent)
            _ = try? grant("/private/var/mobile/Library")
            dp = opendir(norm)
        }
        guard let dirp = dp else { return [] }
        defer { closedir(dirp) }
        var out: [String] = []
        while let ent = readdir(dirp) {
            let name = withUnsafePointer(to: ent.pointee.d_name) {
                $0.withMemoryRebound(to: CChar.self, capacity: Int(ent.pointee.d_namlen) + 1) {
                    String(cString: $0)
                }
            }
            if name != "." && name != ".." {
                out.append(name)
            }
        }
        return out.sorted()
    }

    static func removeDirectoryRecursive(_ path: String) {
        let norm = normalizePath(path)
        let dir = (norm as NSString).deletingLastPathComponent
        _ = try? grant(dir)
        _ = try? grant("/private/var/mobile/Library")
        var st = stat()
        guard lstat(norm, &st) == 0 else { return }
        if (st.st_mode & S_IFMT) == S_IFDIR {
            for child in listDirectory(norm) {
                removeDirectoryRecursive(norm + "/" + child)
            }
            _ = rmdir(norm)
        } else {
            _ = unlink(norm)
        }
    }

    // MARK: - Diagnostics / logging

    static func signingSummary() -> String {
        dict(hd_signing_info())["summary"] as? String ?? "unknown"
    }

    /// True when the signature's application-identifier belongs to another app.
    /// siriactionsd refuses such clients with 4097 on the first message, which
    /// looks like a permission bug but is really a signing-profile mismatch.
    static func bundleMismatch() -> Bool {
        (dict(hd_signing_info())["bundleMismatch"] as? NSNumber)?.boolValue ?? false
    }

    private static var loggerInstalled = false
    static func installLogger() {
        guard !loggerInstalled else { return }
        loggerInstalled = true
        hd_set_logger { _, message in
            guard let message else { return }
            FacetLog.shared.append("[hotd0g] " + String(cString: message))
        }
        wq_set_logger { _, message in
            guard let message else { return }
            FacetLog.shared.append("[worse_query] " + String(cString: message))
        }
    }
}
