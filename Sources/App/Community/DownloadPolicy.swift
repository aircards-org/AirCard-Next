// SPDX-License-Identifier: GPL-3.0-only

import Foundation

enum DownloadPolicy {
    struct StoredFile: Equatable {
        let name: String
        let modified: Date
    }

    private static let maximumFilenameLength = 80
    private static let maximumStoredFiles = 20
    private static let maximumFileAge: TimeInterval = 14 * 24 * 60 * 60

    private static let imageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "heic", "heif", "webp", "gif", "bmp", "tiff"
    ]

    private static let mimeExtensions: [String: String] = [
        "image/png": "png",
        "image/jpeg": "jpg",
        "image/webp": "webp",
        "image/heic": "heic",
        "image/gif": "gif",
        "application/pdf": "pdf",
        "application/zip": "zip"
    ]

    private static let forbiddenCharacters = CharacterSet(
        charactersIn: "/\\:*?\"<>|"
    ).union(.controlCharacters)

    static func shouldDownload(
        mimeType: String?,
        contentDisposition: String?,
        canShowMIMEType: Bool
    ) -> Bool {
        if contentDisposition?.range(
            of: "attachment",
            options: .caseInsensitive
        ) != nil {
            return true
        }

        guard canShowMIMEType else {
            return true
        }

        switch normalizedMIMEType(mimeType) {
        case "application/octet-stream", "application/zip":
            return true

        default:
            return false
        }
    }

    static func isImage(mimeType: String?, filename: String) -> Bool {
        let mime = normalizedMIMEType(mimeType)
        let pathExtension = (filename as NSString).pathExtension.lowercased()

        guard mime != "image/svg+xml", pathExtension != "svg" else {
            return false
        }

        if mime.hasPrefix("image/") {
            return true
        }

        return imageExtensions.contains(pathExtension)
    }

    static func sanitizedFilename(
        suggested: String?,
        mimeType: String?
    ) -> String {
        let suggestedExtension = mimeExtensions[normalizedMIMEType(mimeType)]

        let component = (suggested ?? "")
            .replacingOccurrences(of: "\\", with: "/")
            .components(separatedBy: "/")
            .last ?? ""

        let filteredScalars = component.unicodeScalars.filter {
            !forbiddenCharacters.contains($0)
        }

        let filtered = String(String.UnicodeScalarView(filteredScalars))

        var filename = filtered
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")

        filename = String(filename.drop(while: { $0 == "." || $0.isWhitespace }))

        if filename.isEmpty {
            filename = "download"
        }

        // Avoid trailing dots that would produce an empty extension.
        while filename.last == "." || filename.last?.isWhitespace == true {
            filename.removeLast()
        }

        if filename.isEmpty {
            filename = "download"
        }

        if (filename as NSString).pathExtension.isEmpty,
           let suggestedExtension {
            filename += "." + suggestedExtension
        }

        guard filename.count > maximumFilenameLength else {
            return filename
        }

        let pathExtension = (filename as NSString).pathExtension
        let extensionSuffix = pathExtension.isEmpty ? "" : "." + pathExtension

        // An oversized extension cannot be preserved within the length limit.
        guard extensionSuffix.count < maximumFilenameLength else {
            return String(filename.prefix(maximumFilenameLength))
        }

        let stem = (filename as NSString).deletingPathExtension
        let availableLength = maximumFilenameLength - extensionSuffix.count
        let truncatedStem = String(stem.prefix(availableLength))
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return truncatedStem + extensionSuffix
    }

    static func destinationFilename(
        suggested: String?,
        mimeType: String?,
        date: Date,
        existingNames: Set<String>
    ) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .current
        formatter.dateFormat = "yyyyMMdd-HHmmss-"

        let prefix = formatter.string(from: date)
        let filename = sanitizedFilename(
            suggested: suggested,
            mimeType: mimeType
        )

        let originalName = prefix + filename

        guard existingNames.contains(originalName) else {
            return originalName
        }

        let stem = (filename as NSString).deletingPathExtension
        let pathExtension = (filename as NSString).pathExtension
        let extensionSuffix = pathExtension.isEmpty ? "" : "." + pathExtension

        var index = 1

        while true {
            let candidate = "\(prefix)\(stem)-\(index)\(extensionSuffix)"

            if !existingNames.contains(candidate) {
                return candidate
            }

            index += 1
        }
    }

    static func filesToPrune(
        _ files: [StoredFile],
        now: Date,
        pendingName: String?
    ) -> [String] {
        let cutoff = now.addingTimeInterval(-maximumFileAge)

        let sortedFiles = files.sorted { lhs, rhs in
            if lhs.modified == rhs.modified {
                return lhs.name < rhs.name
            }

            return lhs.modified > rhs.modified
        }

        return sortedFiles.enumerated().compactMap { index, file -> String? in
            guard file.name != pendingName else {
                return nil
            }

            if index >= maximumStoredFiles || file.modified < cutoff {
                return file.name
            }

            return nil
        }.sorted()
    }

    private static func normalizedMIMEType(_ mimeType: String?) -> String {
        guard let mimeType else {
            return ""
        }

        return mimeType
            .components(separatedBy: ";")
            .first?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() ?? ""
    }
}
