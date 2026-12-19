// SPDX-License-Identifier: GPL-3.0-only
//
//  BackupsView.swift
//  Wallet card-face backups. Backups live inside their original
//  /private/var/mobile/Library/Passes directory, so they remain intact
//  and restorable even if the app is deleted and reinstalled. Older
//  backups may carry manifest keys from removed tools; BackupManifest
//  is Codable, so unknown keys are ignored on decode.
//

import SwiftUI
import UIKit

struct BackupsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var refreshTick = UUID()

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return f
    }()

    var body: some View {
        List {
            if !model.backups.isEmpty {
                Section(L("Wallet Card Face")) {
                    ForEach(model.backups) { entry in
                        BackupRow(
                            entry: entry,
                            dateText: Self.dateFormatter.string(from: entry.createdAt),
                            onRestore: {
                                Task { await model.restore(entry) }
                            },
                            onDelete: {
                                model.deleteBackup(entry)
                            }
                        )
                    }
                }
            }

            if model.backups.isEmpty {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 32, weight: .light))
                            .foregroundStyle(.secondary)
                        Text(L("No backups yet")).font(.headline)
                        Text(L("All backups are saved in-place inside the target system directories, so they can still be restored after reinstalling Facet."))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .listRowBackground(Color.clear)
                }
            } else {
                Section {
                    EmptyView()
                } footer: {
                    Text(L("All backups are saved in-place inside the target system directories, so they can still be restored after reinstalling Facet."))
                }
            }
        }
        .id(refreshTick)
        .navigationTitle(L("Backups"))
        .task {
            await model.rescan(showSpinner: false)
            refreshTick = UUID()
        }
        .refreshable {
            await model.rescan(showSpinner: false)
            refreshTick = UUID()
        }
        .overlay {
            if model.busy {
                BusyOverlay(title: model.busyTitle, log: model.log)
            }
        }
        .alert(Brand.name, isPresented: Binding(
            get: { model.alertMessage != nil },
            set: { if !$0 { model.alertMessage = nil; refreshTick = UUID() } }
        )) {
            Button(L("OK")) {
                model.alertMessage = nil
                refreshTick = UUID()
            }
        } message: {
            Text(model.alertMessage ?? "")
        }
    }
}

struct BackupRow: View {
    let entry: BackupEntry
    let dateText: String
    let onRestore: () -> Void
    let onDelete: () -> Void
    @State private var confirm = false
    @State private var confirmDelete = false

    var body: some View {
        HStack(spacing: 12) {
            // No glass surface over the artwork: on iOS 26 glassEffect would
            // blur/tint the thumbnail itself.
            if let data = entry.thumbnailData, let ui = UIImage(data: data) {
                Image(uiImage: ui)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 48, height: 30)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                Image(systemName: entry.direction == "flash" ? "creditcard" : "arrow.uturn.backward")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.primary)
                    .frame(width: 48, height: 30)
                    .facetGlassSurface(cornerRadius: 6)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.cardName)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                Text("\(dateText) · " + String(format: L("%d files"), entry.fileCount))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer()
            Button(role: .destructive) {
                confirmDelete = true
            } label: {
                Image(systemName: "trash")
                    .font(.footnote.weight(.medium))
            }
            .buttonStyle(.borderless)
            .frame(maxHeight: .infinity, alignment: .center)
            .accessibilityLabel(L("Delete"))
            .confirmationDialog(L("Delete this backup?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(L("Delete"), role: .destructive, action: onDelete)
                Button(L("Cancel"), role: .cancel) {}
            } message: {
                Text(L("Removes this backup. This cannot be undone."))
            }
            Button(L("Restore")) {
                confirm = true
            }
            .font(.footnote.weight(.medium))
            .facetGlassButton()
            .controlSize(.small)
            .confirmationDialog(L("Restore this card?"), isPresented: $confirm, titleVisibility: .visible) {
                Button(L("Restore"), action: onRestore)
                Button(L("Cancel"), role: .cancel) {}
            } message: {
                Text(L("Puts the original pre-write artwork files back."))
            }
        }
        .swipeActions(allowsFullSwipe: false) {
            // Icon only (no caption under it); the system centers the
            // icon vertically in the swipe action area.
            Button(role: .destructive) {
                confirmDelete = true
            } label: {
                Image(systemName: "trash")
            }
            .accessibilityLabel(L("Delete"))
        }
    }
}
