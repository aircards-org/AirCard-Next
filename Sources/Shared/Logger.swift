import Foundation
import OSLog

final class AppLogger: @unchecked Sendable {
    static let shared = AppLogger()

    private let maximumFileSize = 512 * 1024
    private let retainedFileSize = 384 * 1024

    private let queue = DispatchQueue(
        label: "org.aircards.AirCardNext.logger",
        qos: .utility
    )

    private let logger: Logger
    private let fileManager: FileManager
    private let fileURL: URL?
    private let dateFormatter: ISO8601DateFormatter

    private init() {
        let fileManager = FileManager.default

        self.fileManager = fileManager

        self.logger = Logger(
            subsystem: Bundle.main.bundleIdentifier
                ?? "org.aircards.AirCardNext",
            category: "Application"
        )

        self.fileURL = fileManager.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )
        .first?
        .appendingPathComponent("aircard.log", isDirectory: false)

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [
            .withInternetDateTime,
            .withFractionalSeconds
        ]

        self.dateFormatter = formatter
    }

    // MARK: - Public API

    func append(_ message: String) {
        logger.info("\(message, privacy: .private)")

        let timestamp = Date()

        queue.async { [self] in
            guard let fileURL else {
                logger.error("Unable to get the log file path")
                return
            }

            do {
                let entry = makeEntry(
                    message: message,
                    timestamp: timestamp
                )

                try appendEntry(entry, to: fileURL)
            } catch {
                logger.error(
                    "Failed to write to the log: \(error.localizedDescription, privacy: .private)"
                )
            }
        }
    }

    func readAll() -> String {
        queue.sync {
            guard
                let fileURL,
                fileManager.fileExists(atPath: fileURL.path)
            else {
                return ""
            }

            do {
                let data = try readTail(
                    from: fileURL,
                    maximumBytes: maximumFileSize
                )

                return String(decoding: data, as: UTF8.self)
            } catch {
                logger.error(
                    "Failed to read the log: \(error.localizedDescription, privacy: .private)"
                )

                return ""
            }
        }
    }

    func clear() {
        queue.sync {
            guard
                let fileURL,
                fileManager.fileExists(atPath: fileURL.path)
            else {
                return
            }

            do {
                try fileManager.removeItem(at: fileURL)
            } catch {
                logger.error(
                    "Failed to clear the log: \(error.localizedDescription, privacy: .private)"
                )
            }
        }
    }

    // MARK: - Entry Formatting

    private func makeEntry(
        message: String,
        timestamp: Date
    ) -> Data {
        let timestampString = dateFormatter.string(from: timestamp)

        let normalizedMessage = message
            .replacingOccurrences(of: "\r\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "\\n")
            .replacingOccurrences(of: "\n", with: "\\n")

        let prefix = "[\(timestampString)] "
        let suffix = "\n"
        let truncationMarker = "…"

        let availableBytes = maximumFileSize
            - prefix.utf8.count
            - suffix.utf8.count

        if normalizedMessage.utf8.count <= availableBytes {
            return Data(
                (prefix + normalizedMessage + suffix).utf8
            )
        }

        let truncated = utf8Prefix(
            normalizedMessage,
            maximumBytes: availableBytes - truncationMarker.utf8.count
        )

        return Data(
            (prefix + truncated + truncationMarker + suffix).utf8
        )
    }

    private func utf8Prefix(
        _ string: String,
        maximumBytes: Int
    ) -> String {
        guard maximumBytes > 0 else {
            return ""
        }

        var bytes = Array(string.utf8.prefix(maximumBytes))

        while !bytes.isEmpty {
            if let result = String(bytes: bytes, encoding: .utf8) {
                return result
            }

            bytes.removeLast()
        }

        return ""
    }

    // MARK: - File Management

    private func appendEntry(
        _ entry: Data,
        to url: URL
    ) throws {
        let directory = url.deletingLastPathComponent()

        try fileManager.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )

        guard fileManager.fileExists(atPath: url.path) else {
            try writeFile(entry, to: url)
            return
        }

        let attributes = try fileManager.attributesOfItem(
            atPath: url.path
        )

        let currentSize = (attributes[.size] as? NSNumber)?.uint64Value ?? 0

        let availableSize = maximumFileSize - entry.count

        if currentSize > UInt64(max(0, availableSize)) {
            try rotateAndAppend(entry, to: url)
            return
        }

        let handle = try FileHandle(forWritingTo: url)

        defer {
            try? handle.close()
        }

        try handle.seekToEnd()
        try handle.write(contentsOf: entry)
    }

    private func rotateAndAppend(
        _ entry: Data,
        to url: URL
    ) throws {
        let retainedLimit = min(
            retainedFileSize,
            max(0, maximumFileSize - entry.count)
        )

        var retained = try readTail(
            from: url,
            maximumBytes: retainedLimit
        )

        retained.append(entry)

        try writeFile(retained, to: url)
    }

    private func readTail(
        from url: URL,
        maximumBytes: Int
    ) throws -> Data {
        guard maximumBytes > 0 else {
            return Data()
        }

        let handle = try FileHandle(forReadingFrom: url)

        defer {
            try? handle.close()
        }

        let fileSize = try handle.seekToEnd()

        guard fileSize > 0 else {
            return Data()
        }

        let limit = UInt64(maximumBytes)

        if fileSize <= limit {
            try handle.seek(toOffset: 0)

            return try handle.read(upToCount: maximumBytes) ?? Data()
        }

        let startOffset = fileSize - limit

        try handle.seek(toOffset: startOffset - 1)

        let data = try handle.read(
            upToCount: maximumBytes + 1
        ) ?? Data()

        guard !data.isEmpty else {
            return Data()
        }

        if data.first == 0x0A {
            return Data(data.dropFirst())
        }

        guard let newlineIndex = data.firstIndex(of: 0x0A) else {
            return Data()
        }

        let nextIndex = data.index(after: newlineIndex)

        return Data(data[nextIndex...])
    }

    private func writeFile(
        _ data: Data,
        to url: URL
    ) throws {
        try data.write(
            to: url,
            options: [
                .atomic,
                .completeFileProtectionUntilFirstUserAuthentication
            ]
        )

        var resourceURL = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true

        try resourceURL.setResourceValues(values)
    }
}
