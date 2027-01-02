// SPDX-License-Identifier: GPL-3.0-only
//
//  PassMetadata.swift
//  Pure-Foundation classification of a Wallet pass.json: card kind
//  (payment / transit / other) and the card number suffix shown in
//  the list. Only the last four digits are ever kept; a full card
//  number is never stored, logged, or displayed. Display metadata is
//  sanitized the same way, and the NFC payload (the data transmitted
//  to a terminal) is never read at all.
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

/// Sanitization for issuer-controlled strings that reach the UI, the
/// session log, diagnostics or a backup manifest. A long digit run
/// (a full card number, with or without space/dash grouping) is
/// replaced by its last four digits; control characters are dropped
/// and the result is length-capped.
enum MetadataPrivacy {
    static func sanitizeDisplay(_ raw: String, maxLength: Int = 80) -> String {
        var cleaned = ""
        cleaned.reserveCapacity(raw.count)
        for scalar in raw.unicodeScalars {
            if CharacterSet.controlCharacters.contains(scalar) {
                cleaned.append(" ")
            } else {
                cleaned.unicodeScalars.append(scalar)
            }
        }
        let masked = maskLongDigitRuns(cleaned)
        let collapsed = masked.split(separator: " ").joined(separator: " ")
        guard collapsed.count > maxLength else { return collapsed }
        return String(collapsed.prefix(maxLength))
    }

    /// Redacts a log line: long digit runs are masked as above and
    /// absolute paths under the mobile container tree are truncated,
    /// so a shared session log carries neither card numbers nor
    /// per-pass directory names.
    static func redactLogLine(_ line: String) -> String {
        maskLongDigitRuns(redactPaths(line))
    }

    /// Replaces every run of 7+ digits (digits may be grouped with
    /// single spaces or dashes, as card numbers are printed) with
    /// "•••• <last4>". Runs glued to letters (hashes, identifiers)
    /// are left alone.
    static func maskLongDigitRuns(_ text: String) -> String {
        let chars = Array(text)
        var out = ""
        var i = 0
        while i < chars.count {
            guard chars[i].isNumber, i == 0 || !chars[i - 1].isLetter else {
                out.append(chars[i])
                i += 1
                continue
            }
            // Scan a digit run, allowing single space/dash separators
            // between digit groups.
            var j = i
            var digits: [Character] = []
            while j < chars.count {
                if chars[j].isNumber {
                    digits.append(chars[j])
                    j += 1
                } else if (chars[j] == " " || chars[j] == "-"),
                          j + 1 < chars.count, chars[j + 1].isNumber {
                    j += 1
                } else {
                    break
                }
            }
            let followedByLetter = j < chars.count && chars[j].isLetter
            if digits.count >= 7, !followedByLetter {
                out += "•••• " + String(digits.suffix(4))
            } else {
                out += String(chars[i..<j])
            }
            i = j
        }
        return out
    }

    private static func redactPaths(_ line: String) -> String {
        var result = line
        for prefix in ["/private/var/mobile/", "/var/mobile/"] {
            var searchFrom = result.startIndex
            while let range = result.range(of: prefix, range: searchFrom..<result.endIndex) {
                // Extend to the end of the path token.
                var end = range.upperBound
                while end < result.endIndex, !result[end].isWhitespace,
                      result[end] != "\"", result[end] != "'", result[end] != ")" {
                    end = result.index(after: end)
                }
                let path = String(result[range.lowerBound..<end])
                let components = path.split(separator: "/")
                // Keep only the fixed system prefix; drop everything
                // that identifies a container, pass or file.
                let keep = components.prefix(4).joined(separator: "/")
                let replacement = "/" + keep + "/…"
                result.replaceSubrange(range.lowerBound..<end, with: replacement)
                searchFrom = result.index(range.lowerBound, offsetBy: replacement.count)
            }
        }
        return result
    }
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
        meta.organization = MetadataPrivacy.sanitizeDisplay(obj["organizationName"] as? String ?? "")
        let logo = MetadataPrivacy.sanitizeDisplay(obj["logoText"] as? String ?? "")
        let desc = MetadataPrivacy.sanitizeDisplay(obj["description"] as? String ?? "")
        meta.passType = MetadataPrivacy.sanitizeDisplay(obj["passTypeIdentifier"] as? String ?? "")
        let payment = obj["paymentInformation"] as? [String: Any]
        if let payment {
            // Only the network name; never the NFC message, which is
            // the payload transmitted to a terminal and can carry the
            // full card number.
            let network = MetadataPrivacy.sanitizeDisplay(payment["network"] as? String ?? "", maxLength: 32)
            meta.network = network.filter { $0.isNumber }.count >= 4 ? "" : network
        }
        meta.title = !logo.isEmpty ? logo : (!desc.isEmpty ? desc : meta.organization)
        meta.kind = classify(obj, payment: payment)
        meta.last4 = last4(in: obj, payment: payment)
        return meta
    }

    private static func classify(_ obj: [String: Any], payment: [String: Any]?) -> PassKind {
        // Explicit non-card pass styles win over every other signal,
        // including a paymentInformation block: a boarding pass or
        // store card is never a payment/transit card.
        let styleKeys = ["boardingPass", "eventTicket", "coupon", "storeCard", "generic"]
        if styleKeys.contains(where: { obj[$0] is [String: Any] }) {
            return .other
        }
        if hasTransitMarker(obj) || (payment.map(hasTransitMarker) ?? false)
            || passTypeIsTransit(obj) {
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

    private static func passTypeIsTransit(_ obj: [String: Any]) -> Bool {
        let passType = (obj["passTypeIdentifier"] as? String ?? "").lowercased()
        return passType.contains("transitpass") || passType.contains(".transit.")
            || passType.hasSuffix(".transit")
    }

    /// Recognized transit marker keys. Substring matching is not
    /// enough: "transitionStyle" is not transit, and a marker only
    /// counts when its value is meaningful (non-empty collection or
    /// string, true, non-zero), so "supportsTransit": false does not
    /// classify a bank card as transit.
    private static let transitMarkerKeys: Set<String> = [
        "transitinformation", "transitproducts", "transitproduct",
        "transitcard", "istransitcard", "transitpass", "fareproduct",
        "fareproducts", "supportstransit", "transitbalance",
        "transitcardnumber", "transitaccount",
    ]

    private static func hasTransitMarker(_ dict: [String: Any]) -> Bool {
        for (key, value) in dict {
            if transitMarkerKeys.contains(key.lowercased()), isMeaningful(value) {
                return true
            }
            if let nested = value as? [String: Any], hasTransitMarker(nested) {
                return true
            }
        }
        return false
    }

    private static func isMeaningful(_ value: Any) -> Bool {
        switch value {
        case let dict as [String: Any]: return !dict.isEmpty
        case let array as [Any]: return !array.isEmpty
        case let string as String: return !string.isEmpty
        case let number as NSNumber: return number.boolValue || number.doubleValue != 0
        default: return false
        }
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
