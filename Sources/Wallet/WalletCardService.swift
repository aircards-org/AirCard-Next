import Foundation
import UIKit
import CoreFoundation

struct WalletCard: Identifiable, Hashable {
    let id: String
    let directory: String
    var organization: String
    var title: String
    var network: String
    var thumbnail: Data?
    var appliedAt: Date?
    var displayName: String
    var subtitle: String
}

struct BackupRecord: Codable, Identifiable {
    let id: UUID
    let cardID: String
    let cardName: String
    let createdAt: Date
    let sourceProductID: String?
    let directoryName: String
    let isOriginal: Bool
}

enum WalletError: LocalizedError {
    case accessUnavailable(String)
    case noCards
    case io(String)
    case invalidImage

    var errorDescription: String? {
        switch self {
        case .accessUnavailable(let message):
            return message
        case .noCards:
            return "No available Wallet cards found."
        case .io(let message):
            return message
        case .invalidImage:
            return "The image is invalid or couldn't be used to create a card face. Choose another image and try again."
        }
    }
}

final class WalletCardService {
    static let shared = WalletCardService()

    private let fileManager = FileManager.default
    private let lock = NSRecursiveLock()

    private let cardsRoot = URL(
        fileURLWithPath: "/private/var/mobile/Library/Passes/Cards",
        isDirectory: true
    )

    private let thumbnailNames = [
        "cardBackgroundCombined@3x.png",
        "cardBackgroundCombined@2x.png",
        "strip@3x.png"
    ]

    private let backupFileNames = [
        "cardBackgroundCombined@3x.png",
        "cardBackgroundCombined@2x.png",
        "cardBackgroundCombined.png",
        "strip@3x.png",
        "strip@2x.png",
        "background@3x.png",
        "background@2x.png",
        "diffuse@3x.png",
        "diffuse@2x.png"
    ]

    private let renderTargets: [(name: String, size: CGSize)] = [
        (
            "cardBackgroundCombined@3x.png",
            CGSize(width: 1536, height: 969)
        ),
        (
            "cardBackgroundCombined@2x.png",
            CGSize(width: 1024, height: 646)
        ),
        (
            "cardBackgroundCombined.png",
            CGSize(width: 512, height: 323)
        )
    ]

    private let accessMessage = """
    The Wallet card directory isn't accessible in the current environment. Use a supported version installed with TrollStore or wait for a future version that lets you grant access.
    """

    private struct BackupManifest: Codable {
        let record: BackupRecord
        let files: [String]
        let previousAppliedAt: Date?
    }

    private init() {}

    var isAccessAvailable: Bool {
        var isDirectory: ObjCBool = false

        guard fileManager.fileExists(
            atPath: cardsRoot.path,
            isDirectory: &isDirectory
        ),
        isDirectory.boolValue,
        fileManager.isReadableFile(atPath: cardsRoot.path) else {
            return false
        }

        do {
            _ = try fileManager.contentsOfDirectory(
                at: cardsRoot,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            )
            return true
        } catch {
            return false
        }
    }

    func listCards() throws -> [WalletCard] {
        lock.lock()
        defer { lock.unlock() }

        try requireAccess()

        let directories: [URL]

        do {
            directories = try fileManager.contentsOfDirectory(
                at: cardsRoot,
                includingPropertiesForKeys: [
                    .isDirectoryKey,
                    .isSymbolicLinkKey
                ],
                options: [.skipsHiddenFiles]
            )
        } catch {
            throw mappedError(error, operation: "Couldn't load the list of Wallet cards")
        }

        let appliedDates = try loadAppliedDates()

        return directories
            .filter { url in
                guard url.pathExtension.lowercased() == "pkpass",
                      let values = try? url.resourceValues(
                        forKeys: [.isDirectoryKey, .isSymbolicLinkKey]
                      ) else {
                    return false
                }

                return values.isDirectory == true
                    && values.isSymbolicLink != true
            }
            .map { directory in
                makeCard(
                    directory: directory,
                    appliedDates: appliedDates
                )
            }
            .sorted { lhs, rhs in
                let result = lhs.displayName.localizedStandardCompare(
                    rhs.displayName
                )

                if result == .orderedSame {
                    return lhs.id < rhs.id
                }

                return result == .orderedAscending
            }
    }

    func apply(
        image: UIImage,
        to card: WalletCard,
        sourceProductID: String?
    ) throws -> BackupRecord {
        lock.lock()
        defer { lock.unlock() }

        try requireAccess()

        guard image.size.width.isFinite,
              image.size.height.isFinite,
              image.size.width > 0,
              image.size.height > 0 else {
            throw WalletError.invalidImage
        }

        let directory = try cardDirectory(for: card.id)

        guard directory.standardizedFileURL.path
                == URL(fileURLWithPath: card.directory)
                    .standardizedFileURL.path else {
            throw WalletError.io("The card directory doesn't match the card ID.")
        }

        var appliedDates = try loadAppliedDates()
        let previousAppliedAt = appliedDates[card.id]

        let backup = try createBackup(
            for: card,
            directory: directory,
            sourceProductID: sourceProductID,
            previousAppliedAt: previousAppliedAt
        )

        var renderedFiles: [(name: String, data: Data)] = []

        for target in renderTargets {
            guard let data = ImageNormalizer.pngData(
                image,
                target: target.size
            ) else {
                throw WalletError.invalidImage
            }

            renderedFiles.append((target.name, data))
        }

        do {
            for file in renderedFiles {
                let destination = directory.appendingPathComponent(
                    file.name,
                    isDirectory: false
                )

                try writeCardFile(file.data, to: destination)
            }

            appliedDates[card.id] = Date()
            try saveAppliedDates(appliedDates)

            return backup.record
        } catch {
            do {
                try restoreFiles(
                    from: backup,
                    to: directory
                )
            } catch {
                throw WalletError.io(
                    "Couldn't apply the card face or automatically undo the changes. Restore it manually from a backup."
                )
            }

            throw mappedError(error, operation: "Couldn't apply the card face")
        }
    }

    func backups(for cardID: String) -> [BackupRecord] {
        lock.lock()
        defer { lock.unlock() }

        guard isValidCardID(cardID),
              let root = try? backupsDirectory(for: cardID),
              let directories = try? fileManager.contentsOfDirectory(
                at: root,
                includingPropertiesForKeys: [
                    .isDirectoryKey,
                    .isSymbolicLinkKey
                ],
                options: [.skipsHiddenFiles]
              ) else {
            return []
        }

        return directories.compactMap { directory -> BackupRecord? in
            guard let values = try? directory.resourceValues(
                forKeys: [.isDirectoryKey, .isSymbolicLinkKey]
            ),
            values.isDirectory == true,
            values.isSymbolicLink != true,
            let manifest = try? readManifest(in: directory),
            manifest.record.cardID == cardID,
            manifest.record.directoryName == directory.lastPathComponent else {
                return nil
            }

            return manifest.record
        }
        .sorted { lhs, rhs in
            if lhs.createdAt == rhs.createdAt {
                return lhs.directoryName > rhs.directoryName
            }

            return lhs.createdAt > rhs.createdAt
        }
    }

    func restore(_ record: BackupRecord) throws {
        lock.lock()
        defer { lock.unlock() }

        try requireAccess()

        let manifest = try validatedManifest(for: record)
        let directory = try cardDirectory(for: manifest.record.cardID)
        var appliedDates = try loadAppliedDates()

        let currentFiles = try readCardFiles(in: directory)

        do {
            try restoreFiles(from: manifest, to: directory)

            if manifest.record.isOriginal {
                appliedDates.removeValue(forKey: manifest.record.cardID)
            } else {
                appliedDates[manifest.record.cardID] =
                    manifest.previousAppliedAt ?? Date()
            }

            try saveAppliedDates(appliedDates)
        } catch {
            do {
                try replaceCardFiles(
                    with: currentFiles,
                    in: directory
                )
            } catch {
                throw WalletError.io(
                    "Couldn't restore the card face or automatically undo the changes. Check the Wallet directory permissions and try again."
                )
            }

            throw mappedError(error, operation: "Couldn't restore the card face")
        }
    }

    func deleteBackup(_ record: BackupRecord) throws {
        lock.lock()
        defer { lock.unlock() }

        guard !record.isOriginal else {
            throw WalletError.io("The original card face backup can't be deleted.")
        }

        let manifest = try validatedManifest(for: record)

        guard !manifest.record.isOriginal else {
            throw WalletError.io("The original card face backup can't be deleted.")
        }

        let directory = try backupDirectory(for: manifest.record)

        do {
            try fileManager.removeItem(at: directory)
        } catch {
            throw mappedError(error, operation: "Couldn't delete the backup")
        }
    }

    @discardableResult
    func refreshSpringBoard() -> Bool {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let name = CFNotificationName(
            rawValue: "com.apple.language.changed" as CFString
        )

        CFNotificationCenterPostNotification(
            center,
            name,
            nil,
            nil,
            true
        )

        AppLogger.shared.append(
            "Interface refresh requested. Couldn't confirm whether the system refreshed the interface."
        )

        return true
    }

    // MARK: - Card Parsing

    private func makeCard(
        directory: URL,
        appliedDates: [String: Date]
    ) -> WalletCard {
        let cardID = directory.lastPathComponent
        let fallbackName = directory.deletingPathExtension().lastPathComponent
        let passURL = directory.appendingPathComponent("pass.json")

        var pass: [String: Any] = [:]

        if isRegularFile(passURL),
           let data = try? Data(contentsOf: passURL),
           let json = try? JSONSerialization.jsonObject(with: data),
           let dictionary = json as? [String: Any] {
            pass = dictionary
        }

        let paymentPass = pass["paymentPass"] as? [String: Any] ?? [:]

        let organization = firstString([
            pass["organizationName"],
            paymentPass["organizationName"],
            paymentPass["issuerName"],
            pass["issuerName"]
        ]) ?? ""

        let title = firstString([
            pass["description"],
            paymentPass["localizedDescription"],
            paymentPass["cardDescription"],
            pass["logoText"],
            organization
        ]) ?? fallbackName

        let network = firstString([
            paymentPass["paymentNetwork"],
            paymentPass["network"],
            pass["paymentNetwork"],
            pass["network"]
        ]) ?? ""

        let accountSuffix = firstString([
            paymentPass["primaryAccountNumberSuffix"],
            paymentPass["deviceAccountNumberSuffix"],
            pass["primaryAccountNumberSuffix"],
            pass["accountNumberSuffix"]
        ])

        let accountIdentifier = firstString([
            paymentPass["primaryAccountIdentifier"],
            pass["primaryAccountIdentifier"]
        ])

        let displayName = firstString([
            paymentPass["cardName"],
            pass["logoText"],
            title,
            organization
        ]) ?? fallbackName

        var subtitleParts: [String] = []

        for value in [organization, network] {
            guard !value.isEmpty,
                  value.caseInsensitiveCompare(displayName) != .orderedSame,
                  !subtitleParts.contains(where: {
                      $0.caseInsensitiveCompare(value) == .orderedSame
                  }) else {
                continue
            }

            subtitleParts.append(value)
        }

        if let accountSuffix {
            let digits = accountSuffix.filter(\.isNumber)

            if !digits.isEmpty {
                subtitleParts.append("Ending in \(String(digits.suffix(4)))")
            }
        } else if let accountIdentifier, subtitleParts.isEmpty {
            let suffix = String(accountIdentifier.suffix(4))

            if !suffix.isEmpty {
                subtitleParts.append("Card ID: \(suffix)")
            }
        }

        if subtitleParts.isEmpty,
           title.caseInsensitiveCompare(displayName) != .orderedSame {
            subtitleParts.append(title)
        }

        return WalletCard(
            id: cardID,
            directory: directory.path,
            organization: organization,
            title: title,
            network: network,
            thumbnail: loadThumbnail(in: directory),
            appliedAt: appliedDates[cardID],
            displayName: displayName,
            subtitle: subtitleParts.joined(separator: " · ")
        )
    }

    private func firstString(_ values: [Any?]) -> String? {
        for value in values {
            let string: String

            switch value {
            case let text as String:
                string = text
            case let number as NSNumber:
                string = number.stringValue
            default:
                continue
            }

            let trimmed = string.trimmingCharacters(
                in: .whitespacesAndNewlines
            )

            if !trimmed.isEmpty {
                return trimmed
            }
        }

        return nil
    }

    private func loadThumbnail(in directory: URL) -> Data? {
        for name in thumbnailNames {
            let url = directory.appendingPathComponent(name)

            guard isRegularFile(url),
                  let data = try? Data(contentsOf: url),
                  !data.isEmpty,
                  UIImage(data: data) != nil else {
                continue
            }

            return data
        }

        return nil
    }

    // MARK: - Backup

    private func createBackup(
        for card: WalletCard,
        directory: URL,
        sourceProductID: String?,
        previousAppliedAt: Date?
    ) throws -> BackupManifest {
        let files = try readCardFiles(in: directory)
        let root = try backupsDirectory(for: card.id)

        do {
            try fileManager.createDirectory(
                at: root,
                withIntermediateDirectories: true
            )
        } catch {
            throw mappedError(error, operation: "Couldn't create the backup directory")
        }

        let createdAt = Date()
        let directoryName = uniqueBackupDirectoryName(
            at: root,
            date: createdAt
        )

        let existingRecords = backups(for: card.id)
        let isOriginal = previousAppliedAt == nil
            && !existingRecords.contains(where: \.isOriginal)

        let record = BackupRecord(
            id: UUID(),
            cardID: card.id,
            cardName: card.displayName,
            createdAt: createdAt,
            sourceProductID: sourceProductID,
            directoryName: directoryName,
            isOriginal: isOriginal
        )

        let manifest = BackupManifest(
            record: record,
            files: files.keys.sorted(),
            previousAppliedAt: previousAppliedAt
        )

        let destination = root.appendingPathComponent(
            directoryName,
            isDirectory: true
        )

        let staging = root.appendingPathComponent(
            ".\(UUID().uuidString).tmp",
            isDirectory: true
        )

        do {
            try fileManager.createDirectory(
                at: staging,
                withIntermediateDirectories: false
            )

            for (name, data) in files {
                let url = staging.appendingPathComponent(name)
                try data.write(to: url, options: .atomic)
            }

            let manifestData = try makeEncoder().encode(manifest)

            try manifestData.write(
                to: staging.appendingPathComponent("manifest.json"),
                options: .atomic
            )

            try fileManager.moveItem(at: staging, to: destination)

            return manifest
        } catch {
            try? fileManager.removeItem(at: staging)
            throw mappedError(error, operation: "Couldn't back up the current card face")
        }
    }

    private func readManifest(in directory: URL) throws -> BackupManifest {
        let url = directory.appendingPathComponent("manifest.json")

        guard isRegularFile(url) else {
            throw WalletError.io("The backup manifest is missing or unavailable.")
        }

        do {
            let data = try Data(contentsOf: url)
            let manifest = try makeDecoder().decode(
                BackupManifest.self,
                from: data
            )

            guard Set(manifest.files).isSubset(of: Set(backupFileNames)),
                  Set(manifest.files).count == manifest.files.count else {
                throw WalletError.io("The backup manifest contains invalid card face files.")
            }

            return manifest
        } catch {
            throw mappedError(error, operation: "Couldn't read the backup manifest")
        }
    }

    private func validatedManifest(
        for record: BackupRecord
    ) throws -> BackupManifest {
        let directory = try backupDirectory(for: record)

        guard let values = try? directory.resourceValues(
            forKeys: [.isDirectoryKey, .isSymbolicLinkKey]
        ),
        values.isDirectory == true,
        values.isSymbolicLink != true else {
            throw WalletError.io("The backup directory is missing or unavailable.")
        }

        let manifest = try readManifest(in: directory)

        guard manifest.record.id == record.id,
              manifest.record.cardID == record.cardID,
              manifest.record.directoryName == record.directoryName else {
            throw WalletError.io("The backup record doesn't match the manifest.")
        }

        return manifest
    }

    private func restoreFiles(
        from manifest: BackupManifest,
        to directory: URL
    ) throws {
        let source = try backupDirectory(for: manifest.record)
        var files: [String: Data] = [:]

        for name in manifest.files {
            guard backupFileNames.contains(name) else {
                throw WalletError.io("The backup contains unsupported files.")
            }

            let url = source.appendingPathComponent(name)

            guard isRegularFile(url) else {
                throw WalletError.io("Missing backup file: \(name)")
            }

            do {
                files[name] = try Data(contentsOf: url)
            } catch {
                throw mappedError(
                    error,
                    operation: "Couldn't read the backup file: \(name)"
                )
            }
        }

        try replaceCardFiles(with: files, in: directory)
    }

    private func uniqueBackupDirectoryName(
        at root: URL,
        date: Date
    ) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd-HHmmss-SSS"

        let timestamp = formatter.string(from: date)
        var name = timestamp
        var index = 1

        while fileManager.fileExists(
            atPath: root.appendingPathComponent(name).path
        ) {
            name = "\(timestamp)-\(index)"
            index += 1
        }

        return name
    }

    // MARK: - Card Face Files

    private func readCardFiles(
        in directory: URL
    ) throws -> [String: Data] {
        var files: [String: Data] = [:]

        do {
            let existingNames = Set(
                try fileManager.contentsOfDirectory(atPath: directory.path)
            )

            for name in backupFileNames where existingNames.contains(name) {
                let url = directory.appendingPathComponent(name)

                guard isRegularFile(url) else {
                    throw WalletError.io("Unexpected card face file type: \(name)")
                }

                files[name] = try Data(contentsOf: url)
            }

            return files
        } catch {
            throw mappedError(error, operation: "Couldn't read the current card face files")
        }
    }

    private func replaceCardFiles(
        with files: [String: Data],
        in directory: URL
    ) throws {
        for name in backupFileNames {
            let destination = directory.appendingPathComponent(name)

            if let data = files[name] {
                try writeCardFile(data, to: destination)
            } else if renderTargets.contains(where: { $0.name == name }) {
                // Applying the card face may have created composite files that didn't exist at the time of backup.
                if fileManager.fileExists(atPath: destination.path) {
                    guard isRegularFile(destination) else {
                        throw WalletError.io("Unexpected card face file type: \(name)")
                    }

                    do {
                        try fileManager.removeItem(at: destination)
                    } catch {
                        throw mappedError(
                            error,
                            operation: "Couldn't remove the new card face file: \(name)"
                        )
                    }
                }
            }
        }
    }

    private func writeCardFile(
        _ data: Data,
        to destination: URL
    ) throws {
        guard backupFileNames.contains(destination.lastPathComponent) else {
            throw WalletError.io("Unsupported card face filename.")
        }

        let directory = destination.deletingLastPathComponent()

        do {
            let existingNames = try fileManager.contentsOfDirectory(
                atPath: directory.path
            )

            if existingNames.contains(destination.lastPathComponent) {
                guard isRegularFile(destination) else {
                    throw WalletError.io(
                        "Unexpected card face file type: \(destination.lastPathComponent)"
                    )
                }

                guard fileManager.isWritableFile(atPath: destination.path) else {
                    throw WalletError.accessUnavailable(accessMessage)
                }
            } else if !fileManager.isWritableFile(atPath: directory.path) {
                throw WalletError.accessUnavailable(accessMessage)
            }

            try data.write(to: destination, options: .atomic)
        } catch {
            throw mappedError(
                error,
                operation: "Couldn't write the card face file: \(destination.lastPathComponent)"
            )
        }
    }

    // MARK: - Card Face Application History

    private func loadAppliedDates() throws -> [String: Date] {
        let url = try applicationSupportDirectory()
            .appendingPathComponent("applied.json")

        guard fileManager.fileExists(atPath: url.path) else {
            return [:]
        }

        do {
            let data = try Data(contentsOf: url)
            return try makeDecoder().decode(
                [String: Date].self,
                from: data
            )
        } catch {
            throw mappedError(error, operation: "Couldn't read the card face application history")
        }
    }

    private func saveAppliedDates(
        _ dates: [String: Date]
    ) throws {
        let url = try applicationSupportDirectory()
            .appendingPathComponent("applied.json")

        do {
            let data = try makeEncoder().encode(dates)
            try data.write(to: url, options: .atomic)
        } catch {
            throw mappedError(error, operation: "Couldn't save the card face application history")
        }
    }

    private func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .millisecondsSince1970
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    private func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        return decoder
    }

    // MARK: - Path and Access Checks

    private func requireAccess() throws {
        guard isAccessAvailable else {
            throw WalletError.accessUnavailable(accessMessage)
        }
    }

    private func applicationSupportDirectory() throws -> URL {
        do {
            let base = try fileManager.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )

            let directory = base.appendingPathComponent(
                "AirCardNext",
                isDirectory: true
            )

            try fileManager.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )

            return directory
        } catch {
            throw mappedError(error, operation: "Couldn't create the app data directory")
        }
    }

    private func cardDirectory(for cardID: String) throws -> URL {
        guard isValidCardID(cardID) else {
            throw WalletError.io("Invalid card ID.")
        }

        let directory = cardsRoot.appendingPathComponent(
            cardID,
            isDirectory: true
        )

        guard let values = try? directory.resourceValues(
            forKeys: [.isDirectoryKey, .isSymbolicLinkKey]
        ),
        values.isDirectory == true,
        values.isSymbolicLink != true else {
            throw WalletError.io("Couldn't find the matching Wallet card. Refresh the list and try again.")
        }

        guard fileManager.isReadableFile(atPath: directory.path) else {
            throw WalletError.accessUnavailable(accessMessage)
        }

        return directory
    }

    private func backupsDirectory(for cardID: String) throws -> URL {
        guard isValidCardID(cardID) else {
            throw WalletError.io("Invalid card ID.")
        }

        return try applicationSupportDirectory()
            .appendingPathComponent("Backups", isDirectory: true)
            .appendingPathComponent(cardID, isDirectory: true)
    }

    private func backupDirectory(
        for record: BackupRecord
    ) throws -> URL {
        guard isValidPathComponent(record.directoryName) else {
            throw WalletError.io("Invalid backup directory name.")
        }

        return try backupsDirectory(for: record.cardID)
            .appendingPathComponent(
                record.directoryName,
                isDirectory: true
            )
    }

    private func isValidCardID(_ value: String) -> Bool {
        isValidPathComponent(value)
            && value.lowercased().hasSuffix(".pkpass")
            && value.count > ".pkpass".count
    }

    private func isValidPathComponent(_ value: String) -> Bool {
        !value.isEmpty
            && value != "."
            && value != ".."
            && !value.contains("/")
            && !value.contains("\\")
            && !value.contains("\0")
    }

    private func isRegularFile(_ url: URL) -> Bool {
        guard let values = try? url.resourceValues(
            forKeys: [.isRegularFileKey, .isSymbolicLinkKey]
        ) else {
            return false
        }

        return values.isRegularFile == true
            && values.isSymbolicLink != true
    }

    private func mappedError(
        _ error: Error,
        operation: String
    ) -> WalletError {
        if let walletError = error as? WalletError {
            return walletError
        }

        let nsError = error as NSError

        if nsError.domain == NSCocoaErrorDomain,
           nsError.code == CocoaError.fileReadNoPermission.rawValue
            || nsError.code == CocoaError.fileWriteNoPermission.rawValue {
            return .accessUnavailable(accessMessage)
        }

        if nsError.domain == NSPOSIXErrorDomain,
           nsError.code == Int(POSIXErrorCode.EACCES.rawValue)
            || nsError.code == Int(POSIXErrorCode.EPERM.rawValue) {
            return .accessUnavailable(accessMessage)
        }

        return .io("\(operation): \(error.localizedDescription)")
    }
}
