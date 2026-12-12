import Foundation

// MARK: - Cursor access tokens

/// Where Grok Build (Cursor's rebranded client) keeps its Cursor session, relative to the home folder.
/// It stores `{"cursor::session": {"key": "<access JWT>", ...}}` here instead of the login keychain.
let grokBuildAuthRelativePath = ".grok/auth.json"

/// Reads the Cursor access token out of Grok Build's `auth.json`. Never touches the refresh token.
func grokBuildCursorToken(authJSON: Data) -> String? {
    guard
        let root = try? JSONSerialization.jsonObject(with: authJSON) as? [String: Any],
        let session = root["cursor::session"] as? [String: Any],
        let key = session["key"] as? String
    else { return nil }
    let token = key.trimmingCharacters(in: .whitespacesAndNewlines)
    return token.isEmpty ? nil : token
}

/// The `exp` claim of a JWT, or nil when the token is not a JWT or carries no expiry.
func jwtExpiry(_ token: String) -> Date? {
    let parts = token.split(separator: ".", omittingEmptySubsequences: false)
    guard parts.count == 3 else { return nil }
    var payload = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
    payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
    guard
        let data = Data(base64Encoded: payload),
        let claims = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
        let exp = claims["exp"] as? Double
    else { return nil }
    return Date(timeIntervalSince1970: exp)
}

/// Orders the Cursor tokens found on this Mac (Cursor CLI keychain item, Grok Build's auth file)
/// so the one most likely to work is tried first: expired tokens are dropped, duplicates removed,
/// and the rest sorted by latest expiry. A token whose expiry cannot be read is kept, after the others.
func orderedCursorTokens(_ candidates: [String], now: Date = Date()) -> [String] {
    var seen = Set<String>()
    let unique = candidates.filter { seen.insert($0).inserted }
    let live = unique.compactMap { token -> (token: String, expiry: Date?)? in
        let expiry = jwtExpiry(token)
        if let expiry, expiry <= now { return nil }
        return (token, expiry)
    }
    return live.enumerated().sorted { lhs, rhs in
        switch (lhs.element.expiry, rhs.element.expiry) {
        case (let left?, let right?): return left != right ? left > right : lhs.offset < rhs.offset
        case (.some, nil): return true
        case (nil, .some): return false
        case (nil, nil): return lhs.offset < rhs.offset
        }
    }.map(\.element.token)
}
