import LocalAuthentication

/// Device authentication for locked entries.
enum Auth {
    static var isAvailable: Bool {
        var error: NSError?
        return LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }

    /// Face ID / Touch ID with passcode fallback. If the device has no passcode
    /// there is nothing to enforce, so the entry opens rather than becoming unreadable.
    /// Any other reason authentication can't run keeps the entry closed.
    static func unlock(reason: String) async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return opensWithoutAuthentication(error)
        }
        let success = try? await context.evaluatePolicy(
            .deviceOwnerAuthentication,
            localizedReason: reason
        )
        return success ?? false
    }

    static func opensWithoutAuthentication(_ error: NSError?) -> Bool {
        error?.domain == LAError.errorDomain && error?.code == LAError.Code.passcodeNotSet.rawValue
    }
}
