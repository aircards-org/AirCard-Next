// SPDX-License-Identifier: GPL-3.0-only

import Foundation
import UIKit
import Photos
import Combine

/// Main-thread-only storage for community downloads and pending card images.
final class CommunityDownloads: ObservableObject {
    static let shared = CommunityDownloads()

    @Published private(set) var pendingImageURL: URL?

    enum SaveResult {
        case saved
        case denied
        case failed
    }

    private let fileManager = FileManager.default
    private let defaults = UserDefaults.standard
    private let pendingPathKey = "aircardnext.pendingSkinPath"

    private init() {
        if let path = defaults.string(forKey: pendingPathKey),
           fileManager.fileExists(atPath: path) {
            pendingImageURL = URL(fileURLWithPath: path)
        } else {
            defaults.removeObject(forKey: pendingPathKey)
        }

        prune()
    }

    var downloadsDirectory: URL {
        var directory = fileManager.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0].appendingPathComponent("CommunityDownloads", isDirectory: true)

        do {
            try fileManager.createDirectory(
                at: directory,
                withIntermediateDirectories: true,
                attributes: nil
            )

            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try directory.setResourceValues(values)
        } catch {
            // WebKit reports a download failure if the destination is unavailable.
        }

        return directory
    }

    func destinationURL(
        suggestedFilename: String?,
        mimeType: String?
    ) -> URL {
        let directory = downloadsDirectory
        let names = (try? fileManager.contentsOfDirectory(
            atPath: directory.path
        )) ?? []

        let filename = DownloadPolicy.destinationFilename(
            suggested: suggestedFilename,
            mimeType: mimeType,
            date: Date(),
            existingNames: Set(names)
        )

        return directory.appendingPathComponent(filename, isDirectory: false)
    }

    @discardableResult
    func registerDownloadedFile(at url: URL, mimeType: String?) -> Bool {
        defer { prune() }

        guard DownloadPolicy.isImage(
            mimeType: mimeType,
            filename: url.lastPathComponent
        ), UIImage(contentsOfFile: url.path) != nil else {
            return false
        }

        pendingImageURL = url
        defaults.set(url.path, forKey: pendingPathKey)
        return true
    }

    func consumePendingImage() -> UIImage? {
        defer { discardPending() }

        guard let url = pendingImageURL else {
            return nil
        }

        return UIImage(contentsOfFile: url.path)
    }

    func discardPending() {
        pendingImageURL = nil
        defaults.removeObject(forKey: pendingPathKey)
    }

    func prune() {
        let directory = downloadsDirectory
        let keys: Set<URLResourceKey> = [
            .isRegularFileKey,
            .contentModificationDateKey
        ]

        guard let urls = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: Array(keys),
            options: []
        ) else {
            return
        }

        let files: [DownloadPolicy.StoredFile] = urls.compactMap { url in
            guard let values = try? url.resourceValues(forKeys: keys),
                  values.isRegularFile == true,
                  let modified = values.contentModificationDate else {
                return nil
            }

            return DownloadPolicy.StoredFile(
                name: url.lastPathComponent,
                modified: modified
            )
        }

        let names = DownloadPolicy.filesToPrune(
            files,
            now: Date(),
            pendingName: pendingImageURL?.lastPathComponent
        )

        for name in names {
            let url = directory.appendingPathComponent(
                name,
                isDirectory: false
            )
            try? fileManager.removeItem(at: url)
        }
    }

    func saveToPhotos(_ url: URL) async -> SaveResult {
        let status: PHAuthorizationStatus = await withCheckedContinuation {
            continuation in
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                continuation.resume(returning: status)
            }
        }

        switch status {
        case .authorized, .limited:
            return await withCheckedContinuation { continuation in
                PHPhotoLibrary.shared().performChanges({
                    _ = PHAssetCreationRequest.creationRequestForAssetFromImage(
                        atFileURL: url
                    )
                }, completionHandler: { success, _ in
                    continuation.resume(returning: success ? .saved : .failed)
                })
            }

        case .denied, .restricted:
            return .denied

        case .notDetermined:
            return .failed

        @unknown default:
            return .failed
        }
    }
}
