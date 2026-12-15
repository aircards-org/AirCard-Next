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
            return "登录状态已失效，请重新登录。"
        case .notPurchased:
            return "尚未购买该卡片，或当前账号没有下载权限。"
        case .downloadFailed(let message):
            return "下载失败：\(message)"
        case .invalidImage:
            return "图片文件无效或已损坏，请重新下载。"
        case .network(let message):
            return "网络请求失败：\(message)"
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
            preconditionFailure("网站地址无效")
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
                throw CommerceError.network("服务器响应无效。")
            }

            switch httpResponse.statusCode {
            case 200..<300:
                break
            case 401:
                throw CommerceError.unauthenticated
            default:
                throw CommerceError.network(
                    "服务器返回 HTTP \(httpResponse.statusCode)。"
                )
            }

            do {
                let response = try JSONDecoder().decode(
                    MeResponse.self,
                    from: data
                )

                return response.purchases
            } catch {
                throw CommerceError.network("无法解析购买记录。")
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
                throw CommerceError.downloadFailed("商品编号无效。")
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
            throw CommerceError.downloadFailed("服务器响应无效。")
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
            throw CommerceError.downloadFailed("未找到交付文件。")
        default:
            bytes.task.cancel()
            throw CommerceError.downloadFailed(
                "服务器返回 HTTP \(httpResponse.statusCode)。"
            )
        }

        let mimeType = httpResponse.mimeType?.lowercased() ?? ""
        let isJSON = mimeType == "application/json"
            || mimeType.hasSuffix("+json")

        if isJSON {
            guard allowsJSON else {
                bytes.task.cancel()
                throw CommerceError.downloadFailed("下载地址返回了无效内容。")
            }

            let data = try await readData(
                from: bytes,
                response: httpResponse,
                maximumBytes: Self.maximumJSONBytes,
                sizeError: "下载信息超过大小限制。"
            )

            guard let payload = try? JSONDecoder().decode(
                DeliveryURLResponse.self,
                from: data
            ) else {
                throw CommerceError.downloadFailed("无法解析下载地址。")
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
                throw CommerceError.downloadFailed("下载地址无效。")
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
            throw CommerceError.downloadFailed("服务器未返回图片文件。")
        }

        let data = try await readData(
            from: bytes,
            response: httpResponse,
            maximumBytes: Self.maximumImageBytes,
            sizeError: "图片大小超过 25 MB。"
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
                return CommerceError.network("当前没有网络连接。")
            case .timedOut:
                return CommerceError.network("请求超时，请稍后重试。")
            case .networkConnectionLost:
                return CommerceError.network("网络连接已中断，请重试。")
            case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
                return CommerceError.network("无法连接到服务器。")
            case .secureConnectionFailed,
                 .serverCertificateHasBadDate,
                 .serverCertificateUntrusted,
                 .serverCertificateHasUnknownRoot,
                 .serverCertificateNotYetValid:
                return CommerceError.network("无法建立安全连接。")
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
