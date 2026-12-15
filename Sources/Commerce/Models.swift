import Foundation

struct Purchase: Identifiable, Codable {
    let productId: String
    let title: String
    let priceCents: Int
    let state: String
    let productState: String?
    let productKind: String?
    let thumbnailURL: URL?
    let createdAt: String

    var id: String { productId }

    enum CodingKeys: String, CodingKey {
        case productId = "product_id"
        case title
        case priceCents = "price_cents"
        case state
        case productState = "product_state"
        case productKind = "product_kind"
        case thumbnailURL = "thumbnail_url"
        case createdAt = "created_at"
    }

    init(
        productId: String,
        title: String,
        priceCents: Int,
        state: String,
        productState: String? = nil,
        productKind: String? = nil,
        thumbnailURL: URL? = nil,
        createdAt: String
    ) {
        self.productId = productId
        self.title = title
        self.priceCents = priceCents
        self.state = state
        self.productState = productState
        self.productKind = productKind
        self.thumbnailURL = Self.resolveThumbnailURL(
            thumbnailURL?.relativeString
        )
        self.createdAt = createdAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        if let stringID = try? container.decode(
            String.self,
            forKey: .productId
        ) {
            productId = stringID
        } else {
            productId = String(
                try container.decode(Int64.self, forKey: .productId)
            )
        }

        title = try container.decode(String.self, forKey: .title)
        priceCents = try container.decode(Int.self, forKey: .priceCents)
        state = try container.decode(String.self, forKey: .state)
        productState = try container.decodeIfPresent(
            String.self,
            forKey: .productState
        )
        productKind = try container.decodeIfPresent(
            String.self,
            forKey: .productKind
        )
        createdAt = try container.decode(String.self, forKey: .createdAt)

        let rawThumbnailURL = try container.decodeIfPresent(
            String.self,
            forKey: .thumbnailURL
        )
        thumbnailURL = Self.resolveThumbnailURL(rawThumbnailURL)
    }

    private static func resolveThumbnailURL(_ value: String?) -> URL? {
        guard let value else {
            return nil
        }

        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmed.isEmpty,
              let baseURL = URL(string: "https://aircards.org/"),
              let url = URL(
                string: trimmed,
                relativeTo: baseURL
              )?.absoluteURL,
              let scheme = url.scheme?.lowercased(),
              ["https", "http"].contains(scheme),
              url.host != nil else {
            return nil
        }

        return url
    }
}

struct MeResponse: Codable {
    let purchases: [Purchase]
}
