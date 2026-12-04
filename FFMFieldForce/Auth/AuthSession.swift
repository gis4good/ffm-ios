import Foundation
import UIKit

/// Port of `LoginActivity` session handling:
///   - Stores USER_ID + UD (designation) + LOGIN_TIME
///   - 30-day session timeout, auto-login if still valid
///   - Persists a stable DEVICE_ID across launches
final class AuthSession: ObservableObject {
    static let shared = AuthSession()

    private let defaults = UserDefaults.standard
    private let keyUser = "USER_ID"
    private let keyUD = "UD"
    private let keyLoginTime = "LOGIN_TIME"
    private let keyDeviceId = "DEVICE_ID"

    /// 30 days, same as Android SESSION_TIMEOUT.
    private let sessionTimeout: TimeInterval = 30 * 24 * 60 * 60

    @Published private(set) var userId: String?
    @Published private(set) var ud: String?

    private init() {
        if isSessionValid() {
            userId = defaults.string(forKey: keyUser)
            ud = defaults.string(forKey: keyUD)
        }
    }

    var isLoggedIn: Bool {
        return isSessionValid() && (userId?.isEmpty == false)
    }

    func isSessionValid() -> Bool {
        let loginTime = defaults.double(forKey: keyLoginTime) // epoch seconds
        if loginTime == 0 { return false }
        return (Date().timeIntervalSince1970 - loginTime) < sessionTimeout
    }

    func save(userId: String, ud: String) {
        defaults.set(userId, forKey: keyUser)
        defaults.set(ud, forKey: keyUD)
        defaults.set(Date().timeIntervalSince1970, forKey: keyLoginTime)
        self.userId = userId
        self.ud = ud
    }

    func logout() {
        defaults.removeObject(forKey: keyUser)
        defaults.removeObject(forKey: keyUD)
        defaults.removeObject(forKey: keyLoginTime)
        userId = nil
        ud = nil
    }

    /// Stable device id (port of getOrGenerateDeviceId → identifierForVendor).
    static func deviceId() -> String {
        let defaults = UserDefaults.standard
        if let existing = defaults.string(forKey: "DEVICE_ID"), !existing.isEmpty {
            return existing
        }
        let newId = UIDevice.current.identifierForVendor?.uuidString ?? UUID().uuidString
        defaults.set(newId, forKey: "DEVICE_ID")
        return newId
    }
}
