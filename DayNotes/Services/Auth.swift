import LocalAuthentication

/// Device authentication for locked entries.
enum Auth {
    static var isAvailable: Bool {
        var error: NSError?
        return LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }

    /// Face ID / Touch ID with passcode fallback. If the device has no passcode
    /// there is nothing to enforce, so the entry opens rather than becoming unreadable.
    static func unlock(reason: String) async -> Bool {
        guard isAvailable else { return true }
        let success = try? await LAContext().evaluatePolicy(
            .deviceOwnerAuthentication,
            localizedReason: reason
        )
        return success ?? false
    }
}
