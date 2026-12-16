import Foundation
import UIKit
import ImageIO

enum CommerceError: LocalizedError {
    case unauthenticated
    case notPurchased
    case downloadFailed(String)
    case invalidImage
    case network(String)

    var errorDescription: String? {
        switch self {
        case .unauthenticated:
            return "Your session has expired. Please sign in again."
        case .notPurchased:
            return "You haven't purchased this card face, or your account doesn't have permission to download it."
        case .downloadFailed(let message):
            return "Download failed: \(message)"
        case .invalidImage:
            return "The image file is invalid or corrupted. Please download it again."
        case .network(let message):
            return "Network request failed: \(message)"
        }
    }
}

final class CommerceClient {
    @MainActor
    static let shared = CommerceClient()

    private static let origin = "https://aircards.org"
    private static let maximumImageBytes = 25 * 1024 * 1024
    private static let maximumJSONBytes = 2 * 1024 * 1024

    private let session: URLSession
    private let baseURL: URL

    @MainActor
    private init() {
        guard let url = URL(string: Self.origin) else {
            preconditionFailure("Invalid website URL")
        }

        baseURL = url

        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = CookieSync.shared.storage
        configuration.httpShouldSetCookies = true
        configuration.httpCookieAcceptPolicy = .onlyFromMainDocumentDomain
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 120

        var headers = configuration.httpAdditionalHeaders ?? [:]

        let defaultUserAgent = headers["User-Agent"] as? String
            ?? Self.defaultUserAgent()

        headers["User-Agent"] = "\(defaultUserAgent) AirCardNext/0.1.0"
        headers["Origin"] = Self.origin
        headers["Referer"] = Self.origin

        configuration.httpAdditionalHeaders = headers

        session = URLSession(
            configuration: configuration,
            delegate: CommerceRedirectDelegate(),
            delegateQueue: nil
        )
    }

    func fetchMe() async throws -> [Purchase] {
        do {
            await CookieSync.shared.sync()
            try Task.checkCancellation()

            let url = baseURL
                .appendingPathComponent("api")
                .appendingPathComponent("commerce")
                .appendingPathComponent("me")

            let request = makeRequest(
                url: url,
                accept: "application/json"
            )

            let (data, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw CommerceError.network("Invalid server response.")
            }

            switch httpResponse.statusCode {
            case 200..<300:
                break
            case 401:
                throw CommerceError.unauthenticated
            default:
                throw CommerceError.network(
                    "The server returned HTTP \(httpResponse.statusCode)."
                )
            }

            do {
                let response = try JSONDecoder().decode(
                    MeResponse.self,
                    from: data
                )

                return response.purchases
            } catch {
                throw CommerceError.network("Unable to read your purchase history.")
            }
        } catch {
            throw Self.normalizedError(error)
        }
    }

    func downloadDelivery(productId: String) async throws -> Data {
        do {
            await CookieSync.shared.sync()
            try Task.checkCancellation()

            let identifier = productId.trimmingCharacters(
                in: .whitespacesAndNewlines
            )

            guard !identifier.isEmpty,
                  identifier != ".",
                  identifier != "..",
                  !identifier.contains("/"),
                  !identifier.contains("\\") else {
                throw CommerceError.downloadFailed("Invalid product ID.")
            }

            let url = baseURL
                .appendingPathComponent("api")
                .appendingPathComponent("commerce")
                .appendingPathComponent("products")
                .appendingPathComponent(identifier)
                .appendingPathComponent("download")

            return try await fetchDelivery(
                from: url,
                allowsJSON: true
            )
        } catch {
            throw Self.normalizedError(error)
        }
    }

    private func fetchDelivery(
        from url: URL,
        allowsJSON: Bool
    ) async throws -> Data {
        let request = makeRequest(
            url: url,
            accept: allowsJSON
                ? "image/*, application/json, application/octet-stream"
                : "image/*, application/octet-stream"
        )

        let (bytes, response) = try await session.bytes(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            bytes.task.cancel()
            throw CommerceError.downloadFailed("Invalid server response.")
        }

        switch httpResponse.statusCode {
        case 200..<300:
            break
        case 401:
            bytes.task.cancel()
            throw CommerceError.unauthenticated
        case 402, 403:
            bytes.task.cancel()
            throw CommerceError.notPurchased
        case 404:
            bytes.task.cancel()
            throw CommerceError.downloadFailed("The file wasn't found.")
        default:
            bytes.task.cancel()
            throw CommerceError.downloadFailed(
                "The server returned HTTP \(httpResponse.statusCode)."
            )
        }

        let mimeType = httpResponse.mimeType?.lowercased() ?? ""
        let isJSON = mimeType == "application/json"
            || mimeType.hasSuffix("+json")

        if isJSON {
            guard allowsJSON else {
                bytes.task.cancel()
                throw CommerceError.downloadFailed("The download URL returned invalid content.")
            }

            let data = try await readData(
                from: bytes,
                response: httpResponse,
                maximumBytes: Self.maximumJSONBytes,
                sizeError: "The download information exceeds the size limit."
            )

            guard let payload = try? JSONDecoder().decode(
                DeliveryURLResponse.self,
                from: data
            ) else {
                throw CommerceError.downloadFailed("Unable to read the download URL.")
            }

            let rawURL = payload.url.trimmingCharacters(
                in: .whitespacesAndNewlines
            )

            guard !rawURL.isEmpty,
                  let deliveryURL = URL(
                    string: rawURL,
                    relativeTo: httpResponse.url ?? baseURL
                  )?.absoluteURL,
                  deliveryURL.scheme?.lowercased() == "https",
                  deliveryURL.host != nil,
                  deliveryURL.user == nil,
                  deliveryURL.password == nil else {
                throw CommerceError.downloadFailed("Invalid download URL.")
            }

            try Task.checkCancellation()

            return try await fetchDelivery(
                from: deliveryURL,
                allowsJSON: false
            )
        }

        guard mimeType.hasPrefix("image/")
                || mimeType == "application/octet-stream"
                || mimeType == "binary/octet-stream"
                || mimeType.isEmpty else {
            bytes.task.cancel()
            throw CommerceError.downloadFailed("The server didn't return an image file.")
        }

        let data = try await readData(
            from: bytes,
            response: httpResponse,
            maximumBytes: Self.maximumImageBytes,
            sizeError: "The image exceeds 25 MB."
        )

        try Task.checkCancellation()

        guard !data.isEmpty,
              let imageSource = CGImageSourceCreateWithData(
                data as CFData,
                nil
              ),
              CGImageSourceGetCount(imageSource) > 0,
              CGImageSourceGetStatus(imageSource) == .statusComplete,
              let image = UIImage(data: data),
              image.size.width > 0,
              image.size.height > 0,
              image.cgImage != nil else {
            throw CommerceError.invalidImage
        }

        return data
    }

    private func readData(
        from bytes: URLSession.AsyncBytes,
        response: HTTPURLResponse,
        maximumBytes: Int,
        sizeError: String
    ) async throws -> Data {
        let expectedLength = response.expectedContentLength

        guard expectedLength <= Int64(maximumBytes) else {
            bytes.task.cancel()
            throw CommerceError.downloadFailed(sizeError)
        }

        var data = Data()

        if expectedLength > 0 {
            data.reserveCapacity(Int(expectedLength))
        } else {
            data.reserveCapacity(min(maximumBytes, 64 * 1024))
        }

        do {
            for try await byte in bytes {
                guard data.count < maximumBytes else {
                    throw CommerceError.downloadFailed(sizeError)
                }

                if data.count % 16_384 == 0 {
                    try Task.checkCancellation()
                }

                data.append(byte)
            }

            return data
        } catch {
            bytes.task.cancel()
            throw error
        }
    }

    private func makeRequest(
        url: URL,
        accept: String
    ) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.httpShouldHandleCookies = true
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue(accept, forHTTPHeaderField: "Accept")
        request.setValue(Self.origin, forHTTPHeaderField: "Origin")
        request.setValue(Self.origin, forHTTPHeaderField: "Referer")

        return request
    }

    private static func defaultUserAgent() -> String {
        let bundle = Bundle.main
        let executable = bundle.object(
            forInfoDictionaryKey: "CFBundleExecutable"
        ) as? String ?? "AirCardNext"

        let version = bundle.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "0.1.0"

        let os = ProcessInfo.processInfo.operatingSystemVersion

        return "\(executable)/\(version) "
            + "(iOS \(os.majorVersion).\(os.minorVersion).\(os.patchVersion))"
    }

    private static func normalizedError(_ error: Error) -> Error {
        if let commerceError = error as? CommerceError {
            return commerceError
        }

        if error is CancellationError || Task.isCancelled {
            return CancellationError()
        }

        if let urlError = error as? URLError {
            switch urlError.code {
            case .cancelled:
                return CancellationError()
            case .notConnectedToInternet:
                return CommerceError.network("You're not connected to the internet.")
            case .timedOut:
                return CommerceError.network("The request timed out. Please try again later.")
            case .networkConnectionLost:
                return CommerceError.network("The network connection was lost. Please try again.")
            case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
                return CommerceError.network("Unable to connect to the server.")
            case .secureConnectionFailed,
                 .serverCertificateHasBadDate,
                 .serverCertificateUntrusted,
                 .serverCertificateHasUnknownRoot,
                 .serverCertificateNotYetValid:
                return CommerceError.network("Unable to establish a secure connection.")
            default:
                return CommerceError.network(urlError.localizedDescription)
            }
        }

        return CommerceError.network(error.localizedDescription)
    }

    private struct DeliveryURLResponse: Decodable {
        let url: String
    }
}

private final class CommerceRedirectDelegate:
    NSObject,
    URLSessionTaskDelegate
{
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        guard let url = request.url,
              url.scheme?.lowercased() == "https",
              url.host != nil,
              url.user == nil,
              url.password == nil else {
            completionHandler(nil)
            return
        }

        var redirectedRequest = request

        if response.url?.host?.lowercased() != url.host?.lowercased() {
            redirectedRequest.setValue(
                nil,
                forHTTPHeaderField: "Cookie"
            )
            redirectedRequest.setValue(
                nil,
                forHTTPHeaderField: "Authorization"
            )
        }

        redirectedRequest.httpShouldHandleCookies = true
        redirectedRequest.setValue(
            "https://aircards.org",
            forHTTPHeaderField: "Origin"
        )
        redirectedRequest.setValue(
            "https://aircards.org",
            forHTTPHeaderField: "Referer"
        )

        completionHandler(redirectedRequest)
    }
}
