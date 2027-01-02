// SPDX-License-Identifier: GPL-3.0-only
//
//  AppModel.swift
//

import Foundation
import SwiftUI
import UIKit

final class LineCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var lines: [String] = []
    private let tag: String

    init(tag: String = "facet") { self.tag = tag }

    func add(_ line: String) {
        lock.lock(); lines.append(line); lock.unlock()
        NSLog("[Facet] %@", line)
        FacetLog.shared.append("[\(tag)] \(line)")
    }

    var snapshot: [String] {
        lock.lock(); defer { lock.unlock() }
        return lines
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var cards: [WalletCard] = []
    @Published var backups: [BackupEntry] = []
    @Published var errorText: String?
    @Published var alertMessage: String?
    @Published var log: [String] = []
    @Published var busy = false
    @Published var busyTitle = ""
    @Published var diagnostics = ""

    var cardsRoot: String? { CardStore.shared.cardsRoot }
    var accessMethod: String { CardStore.shared.accessMethod }

    /// Busy-state ownership: exactly one operation owns `busy` at a
    /// time and only the owner clears it, so a background rescan can
    /// neither overlap a write nor clear its spinner.
    private var busyOwner: UUID?

    private func beginBusy(title: String) -> UUID? {
        guard busyOwner == nil else { return nil }
        let owner = UUID()
        busyOwner = owner
        busy = true
        busyTitle = title
        return owner
    }

    private func endBusy(_ owner: UUID) {
        guard busyOwner == owner else { return }
        busyOwner = nil
        busy = false
    }

    func bootstrap() async {
        if UITestSeed.seedBackups || UITestSeed.seedDownloadFlow {
            if backups.isEmpty { backups = UITestSeed.fakeBackups() }
            if UITestSeed.seedDownloadFlow && cards.isEmpty {
                cards = UITestSeed.fakeCards()
            }
            return
        }
        guard cards.isEmpty else { return }
        Hotd0g.installLogger()
        FacetLog.shared.append("[app] Facet \(Brand.version) (\(Brand.build)) · iOS \(UIDevice.current.systemVersion) · \(UIDevice.current.model)")
        FacetLog.shared.append("[app] signing: " + Hotd0g.signingSummary())
        if Hotd0g.bundleMismatch() {
            FacetLog.shared.append("[app] the signature application-identifier belongs to another app; siriactionsd will refuse XPC (4097)")
            alertMessage = L("This build is signed with an application-identifier that belongs to another app, so the helper service refuses the connection. Re-sign with a wildcard profile or one whose app id matches org.aircards.next.")
        }
        await rescan(showSpinner: cards.isEmpty)
        await runSelfTestIfNeeded()
    }

    /// Command-line self-test: -e '{"CARDFACE_SELFTEST":"apply"}' writes the test image directly to a card after launch,
    /// enabling unattended verification with devicectl --console; "restore" restores the latest backup.
    private func runSelfTestIfNeeded() async {
        let env = ProcessInfo.processInfo.environment
        guard let mode = env["CARDFACE_SELFTEST"], !mode.isEmpty else { return }
        NSLog("[CardFace] selftest mode=%@", mode)
        guard let root = CardStore.shared.cardsRoot else {
            NSLog("[CardFace] selftest: no cards root")
            return
        }
        let wanted = env["CARDFACE_CARD"] ?? ""
        var card = cards.first { !wanted.isEmpty && $0.id.localizedCaseInsensitiveContains(wanted) }
        if card == nil {
            card = cards.first { $0.artworkHash != "-" && !$0.organization.contains("Apple") }
        }
        if card == nil { card = cards.first }
        guard let target = card else {
            NSLog("[CardFace] selftest: no cards")
            return
        }
        let dir = root + "/" + target.id + ".pkpass"
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: dir)) ?? []).sorted()
        NSLog("[CardFace] selftest card=%@ org=%@ files=%@", target.id, target.organization,
              names.joined(separator: ","))

        if mode == "restore" {
            if let backup = backups.first(where: { $0.cardID == target.id }) {
                await restore(backup)
                NSLog("[CardFace] selftest restored %@", backup.id)
            } else {
                NSLog("[CardFace] selftest: no backup for %@", target.id)
            }
            return
        }

        let image = Skins.testImage(label: "SELFTEST \(target.id.prefix(8))")
        guard let png = Skins.png(from: Skins.normalize(image), size: Skins.cardSize) else {
            NSLog("[CardFace] selftest: png failed")
            return
        }
        await apply(pngData: png, to: target)
        NSLog("[CardFace] selftest done alert=%@", alertMessage ?? "-")
        let files = ((try? FileManager.default.contentsOfDirectory(atPath: dir)) ?? []).sorted()
        NSLog("[CardFace] selftest after files=%@", files.joined(separator: ","))
    }

    func rescan(showSpinner: Bool = true) async {
        if UITestSeed.seedBackups || UITestSeed.seedDownloadFlow {
            if backups.isEmpty { backups = UITestSeed.fakeBackups() }
            if UITestSeed.seedDownloadFlow && cards.isEmpty {
                cards = UITestSeed.fakeCards()
            }
            return
        }
        // A rescan never overlaps another operation: when a write,
        // restore or diagnostics run owns busy, this scan is skipped
        // (the owner rescans when it finishes).
        guard let owner = beginBusy(title: L("Scanning Wallet…")) else { return }
        if !showSpinner { busy = false }
        defer { endBusy(owner) }
        let store = CardStore.shared
        let result: Result<[WalletCard], Error> = await Task.detached(priority: .userInitiated) {
            do { return .success(try store.scan()) } catch { return .failure(error) }
        }.value
        switch result {
        case .success(let cards):
            self.cards = cards
            self.errorText = nil
            FacetLog.shared.append("[wallet] scan: \(cards.count) cards via \(store.accessMethod)")
        case .failure(let error):
            self.errorText = error.localizedDescription
            FacetLog.shared.append("[wallet] scan failed: \(error.localizedDescription)")
        }
        backups = await Task.detached { store.backups() }.value
    }

    func apply(pngData: Data, to card: WalletCard) async {
        if UITestSeed.seedDownloadFlow {
            // Flow screenshots: simulate a successful write.
            busy = true
            busyTitle = L("Writing") + " \(card.displayName)…"
            try? await Task.sleep(nanoseconds: 600_000_000)
            busy = false
            alertMessage = String(
                format: L("Wrote %d files (sha256 %@…). Force-quit Wallet and reopen it to refresh the artwork."),
                3, "abc123def456")
            return
        }
        guard let owner = beginBusy(title: L("Writing") + " \(card.displayName)…") else { return }
        log = []
        let collector = LineCollector(tag: "wallet")
        let store = CardStore.shared
        let result: Result<CardStore.ApplyResult, Error> = await Task.detached(priority: .userInitiated) {
            do {
                return .success(try store.apply(pngData: pngData, to: card, log: { collector.add($0) }))
            } catch {
                collector.add("[Err] \(error.localizedDescription)")
                return .failure(error)
            }
        }.value
        endBusy(owner)
        log = collector.snapshot
        switch result {
        case .success(let applied):
            alertMessage = String(format: L("Wrote %d files (sha256 %@…). Force-quit Wallet and reopen it to refresh the artwork."), applied.written, String(applied.artworkHash.prefix(12)))
        case .failure(let error):
            alertMessage = L("Failed: ") + error.localizedDescription
        }
        await rescan(showSpinner: false)
    }

    func restore(_ entry: BackupEntry) async {
        guard let owner = beginBusy(title: L("Restoring") + " \(entry.cardName)…") else { return }
        log = []
        let collector = LineCollector(tag: "backups")
        let store = CardStore.shared
        let result: Result<Int, Error> = await Task.detached(priority: .userInitiated) {
            do { return .success(try store.restore(backupID: entry.id, log: { collector.add($0) })) }
            catch {
                collector.add("[Err] \(error.localizedDescription)")
                return .failure(error)
            }
        }.value
        endBusy(owner)
        log = collector.snapshot
        switch result {
        case .success(let count):
            alertMessage = String(format: L("Restored %d files. Force-quit Wallet and reopen it to apply."), count)
        case .failure(let error):
            alertMessage = L("Restore failed: ") + error.localizedDescription
        }
        await rescan(showSpinner: false)
    }

    func deleteBackup(_ entry: BackupEntry) {
        // backups() reads manifests + thumbnails from disk; keep it off the
        // main thread like rescan does.
        backups.removeAll { $0.id == entry.id }
        Task {
            await Task.detached { CardStore.shared.deleteBackup(backupID: entry.id) }.value
            // Re-read from the store so a rescan that finished while
            // the delete was queued cannot resurrect the entry.
            if busyOwner == nil {
                backups = await Task.detached { CardStore.shared.backups() }.value
            }
        }
    }

    func runDiagnostics() async {
        guard let owner = beginBusy(title: L("Running diagnostics…")) else { return }
        // UIDevice is main-actor isolated; capture before detaching.
        let systemVersion = UIDevice.current.systemVersion
        let text = await Task.detached(priority: .userInitiated) {
            CardStore.shared.diagnostics(systemVersion: systemVersion)
        }.value
        diagnostics = text
        endBusy(owner)
    }

}
