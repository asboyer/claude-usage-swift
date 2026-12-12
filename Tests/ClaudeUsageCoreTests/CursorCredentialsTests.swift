import Foundation
import Testing

@testable import ClaudeUsageCore

/// Builds an unsigned JWT-shaped token with the given expiry; the signature is never checked.
private func fakeJWT(exp: Double?, tag: String = "a") -> String {
    var claims: [String: Any] = ["sub": "user-\(tag)"]
    if let exp { claims["exp"] = exp }
    let payload = try! JSONSerialization.data(withJSONObject: claims).base64EncodedString()
        .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
    return "eyJhbGciOiJub25lIn0.\(payload).sig"
}

struct CursorCredentialsTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func readsKeyFromGrokBuildAuthFile() {
        let json = #"{"cursor::session":{"key":" tok ","refresh_token":"r","auth_mode":"oidc"}}"#
        #expect(grokBuildCursorToken(authJSON: Data(json.utf8)) == "tok")
    }

    @Test func toleratesMissingOrMalformedAuthFile() {
        #expect(grokBuildCursorToken(authJSON: Data("{}".utf8)) == nil)
        #expect(grokBuildCursorToken(authJSON: Data(#"{"cursor::session":{"key":null}}"#.utf8)) == nil)
        #expect(grokBuildCursorToken(authJSON: Data(#"{"cursor::session":{"key":""}}"#.utf8)) == nil)
        #expect(grokBuildCursorToken(authJSON: Data("not json".utf8)) == nil)
    }

    @Test func readsJWTExpiry() {
        #expect(jwtExpiry(fakeJWT(exp: 1_800_000_123)) == Date(timeIntervalSince1970: 1_800_000_123))
        #expect(jwtExpiry(fakeJWT(exp: nil)) == nil)
        #expect(jwtExpiry("opaque-token") == nil)
    }

    @Test func dropsExpiredTokenAndPrefersLatestExpiry() {
        let expiredKeychain = fakeJWT(exp: now.timeIntervalSince1970 - 60, tag: "k")
        let soon = fakeJWT(exp: now.timeIntervalSince1970 + 60, tag: "s")
        let later = fakeJWT(exp: now.timeIntervalSince1970 + 86400, tag: "g")
        #expect(orderedCursorTokens([expiredKeychain, soon, later], now: now) == [later, soon])
    }

    @Test func keepsTokensWithUnknownExpiryAfterKnownOnes() {
        let live = fakeJWT(exp: now.timeIntervalSince1970 + 60)
        #expect(orderedCursorTokens(["opaque", live, "opaque"], now: now) == [live, "opaque"])
    }

    @Test func returnsNothingWhenEveryTokenExpired() {
        #expect(orderedCursorTokens([fakeJWT(exp: now.timeIntervalSince1970 - 1)], now: now).isEmpty)
    }
}
