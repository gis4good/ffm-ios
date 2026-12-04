import Foundation
import UIKit

/// Port of `LoginActivity.verifyCredentialsWithApi`:
///   GET https://ffm.afplgis.com/usercheck
///   query: user_id, password, v=7.0, active=yes,
///          device_model, android_version, device_id
///   success JSON: { "status": "success", "ud": "FCO" }
enum LoginError: Error {
    case network(String)
    case server(String)

    var message: String {
        switch self {
        case .network(let m), .server(let m): return m
        }
    }
}

struct LoginService {
    private let endpoint = "https://ffm.afplgis.com/usercheck"

    /// Returns the user designation (`ud`) on success.
    func login(userId: String, password: String) async throws -> String {
        guard var comps = URLComponents(string: endpoint) else {
            throw LoginError.network("Bad endpoint")
        }

        let deviceModel = UIDevice.current.model                 // e.g. "iPhone"
        let osVersion = "iOS \(UIDevice.current.systemVersion)"  // sent in the android_version key for backend compatibility
        let deviceId = AuthSession.deviceId()

        comps.queryItems = [
            URLQueryItem(name: "user_id", value: userId),
            URLQueryItem(name: "password", value: password),
            URLQueryItem(name: "v", value: "7.0"),
            URLQueryItem(name: "active", value: "yes"),
            URLQueryItem(name: "device_model", value: deviceModel),
            URLQueryItem(name: "android_version", value: osVersion),
            URLQueryItem(name: "device_id", value: deviceId),
            URLQueryItem(name: "platform", value: "ios")
        ]

        guard let url = comps.url else { throw LoginError.network("Bad URL") }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 60

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw LoginError.network("No response")
            }

            let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]

            if (200...299).contains(http.statusCode) {
                let status = (json["status"] as? String) ?? ""
                if status.caseInsensitiveCompare("success") == .orderedSame {
                    let ud = (json["ud"] as? String) ?? ""
                    return ud
                } else {
                    throw LoginError.server((json["message"] as? String) ?? "Login failed")
                }
            } else {
                let msg = (json["message"] as? String) ?? "Unauthorized access"
                throw LoginError.server("Error: \(http.statusCode) - \(msg)")
            }
        } catch let e as LoginError {
            throw e
        } catch {
            throw LoginError.network("Network error")
        }
    }
}
