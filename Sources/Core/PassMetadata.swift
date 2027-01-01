// SPDX-License-Identifier: GPL-3.0-only
//
//  PassMetadata.swift
//  Pure-Foundation classification of a Wallet pass.json: card kind
//  (payment / transit / other) and the card number suffix shown in
//  the list. Only the last four digits are ever kept; a full card
//  number is never stored, logged, or displayed.
//

import Foundation

enum PassKind: String, Hashable {
    case payment
    case transit
    case other

    /// Payment and transit cards list first; everything else folds
    /// into "Other passes" but stays tappable and flashable.
    var isPrimary: Bool { self != .other }
}

enum ArtworkSource: String, Hashable {
    case original   // artwork file inside the .pkpass directory
    case cache      // Wallet-rendered FrontFace/Preview cache image
    case none
}

struct PassMetadata {
    var organization = ""
    var title = ""
    var network = ""
    var passType = ""
    var kind: PassKind = .other
    var last4 = ""

    static func parse(_ obj: [String: Any]) -> PassMetadata {
        var meta = PassMetadata()
        meta.organization = obj["organizationName"] as? String ?? ""
        let logo = obj["logoText"] as? String ?? ""
        let desc = obj["description"] as? String ?? ""
        meta.passType = obj["passTypeIdentifier"] as? String ?? ""
        let payment = obj["paymentInformation"] as? [String: Any]
        if let payment {
            meta.network = payment["network"] as? String ?? ""
        }
        if meta.network.isEmpty, let nfc = obj["nfc"] as? [String: Any] {
            meta.network = nfc["message"] as? String ?? ""
        }
        meta.title = !logo.isEmpty ? logo : (!desc.isEmpty ? desc : meta.organization)
        meta.kind = classify(obj, payment: payment)
        meta.last4 = last4(in: obj, payment: payment)
        return meta
    }

    private static func classify(_ obj: [String: Any], payment: [String: Any]?) -> PassKind {
        // Explicit non-card pass styles are never payment/transit,
        // even if they carry payment-adjacent fields.
        let styleKeys = ["boardingPass", "eventTicket", "coupon", "storeCard", "generic"]
        let hasStyle = styleKeys.contains { obj[$0] is [String: Any] }
        if hasStyle, payment == nil { return .other }

        if hasTransitMarker(obj) || (payment.map(hasTransitMarker) ?? false) {
            return .transit
        }
        if payment != nil || passTypeIsPayment(obj) {
            return .payment
        }
        return .other
    }

    private static func passTypeIsPayment(_ obj: [String: Any]) -> Bool {
        let passType = (obj["passTypeIdentifier"] as? String ?? "").lowercased()
        return passType.contains("paymentpass") || passType.contains("payment.pass")
    }

    /// Transit markers appear under several names across issuers
    /// (transitInformation, transitType, fare/transit product ids).
    /// Match key names only, never free-text values, so a bank card
    /// whose description mentions transit is not misclassified.
    private static func hasTransitMarker(_ dict: [String: Any]) -> Bool {
        for (key, value) in dict {
            let k = key.lowercased()
            if k.contains("transit") { return true }
            if let nested = value as? [String: Any], hasTransitMarker(nested) {
                return true
            }
        }
        return false
    }

    private static let last4Keys = [
        "lastFourDigits", "last4Digits", "lastFour", "last4",
        "primaryAccountNumberSuffix", "accountNumberSuffix",
        "cardNumberSuffix", "panSuffix", "numberSuffix",
    ]

    private static func last4(in obj: [String: Any], payment: [String: Any]?) -> String {
        for dict in [payment, obj].compactMap({ $0 }) {
            for key in last4Keys {
                if let raw = dict[key] as? String, let suffix = digitsSuffix(raw) {
                    return suffix
                }
                if let raw = dict[key] as? NSNumber, let suffix = digitsSuffix(raw.stringValue) {
                    return suffix
                }
            }
        }
        return ""
    }

    /// Keep only the final four digits of a (possibly masked) value.
    /// Anything with fewer than four digits is not a card suffix.
    static func digitsSuffix(_ raw: String) -> String? {
        let digits = raw.filter { $0.isNumber }
        guard digits.count >= 4 else { return nil }
        return String(digits.suffix(4))
    }
}
