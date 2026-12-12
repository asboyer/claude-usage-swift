import Foundation

// MARK: - Cursor usage (Cursor dashboard API)

/// The two included-usage buckets Cursor meters separately, plus the billing cycle they reset on.
struct CursorUsage {
    let cursorModelsPercent: Double
    let otherModelsPercent: Double
    let cycleEndsAt: Date?
    let cycleSeconds: TimeInterval

    /// Weekly-cycle plans have a single Cursor-models pool; third-party models are billed separately.
    /// Legacy plans bill monthly, so an unknown cycle length keeps the bucket.
    var hasOtherModelsBucket: Bool {
        return cycleSeconds == 0 || cycleSeconds > 14 * 86400
    }

    /// The bucket closest to its limit, which is the one worth putting in the menu bar.
    var highestPercent: Double {
        return hasOtherModelsBucket ? max(cursorModelsPercent, otherModelsPercent) : cursorModelsPercent
    }
}

/// Shape returned by `POST /aiserver.v1.DashboardService/GetCurrentPeriodUsage`.
/// Connect encodes 64-bit fields as strings, so the cycle bounds arrive as decimal milliseconds.
private struct CursorAPIUsageResponse: Codable {
    let billingCycleStart: String?
    let billingCycleEnd: String?
    let planUsage: PlanUsage?

    struct PlanUsage: Codable {
        let autoPercentUsed: Double?
        let apiPercentUsed: Double?
    }
}

/// Last Cursor request/response for Debug Mode copy.
var lastCursorRequestForDebug: String?
var lastCursorResponseForDebug: String?

private let cursorKeychainAccount = "cursor-user"
private let cursorKeychainService = "cursor-access-token"

/// Every Cursor access token on this Mac, best first: the Cursor CLI keeps one in the login keychain,
/// and Grok Build (Cursor's rebranded client and CLI) keeps one in `~/.grok/auth.json`.
/// Either login can go stale while the other stays fresh, so both are read on every refresh.
func getCursorAccessTokens() -> [String] {
    var candidates: [String] = []
    if let token = keychainPassword(service: cursorKeychainService, account: cursorKeychainAccount) {
        candidates.append(token)
    }
    let grokAuth = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(grokBuildAuthRelativePath)
    if let data = try? Data(contentsOf: grokAuth), let token = grokBuildCursorToken(authJSON: data) {
        candidates.append(token)
    }
    return orderedCursorTokens(candidates)
}

private func date(fromMilliseconds string: String?) -> Date? {
    guard let string, let milliseconds = Double(string) else { return nil }
    return Date(timeIntervalSince1970: milliseconds / 1000)
}

private func usage(from response: CursorAPIUsageResponse) -> CursorUsage? {
    guard let planUsage = response.planUsage else { return nil }
    let cycleStart = date(fromMilliseconds: response.billingCycleStart)
    let cycleEnd = date(fromMilliseconds: response.billingCycleEnd)
    let cycleSeconds =
        (cycleStart != nil && cycleEnd != nil)
        ? cycleEnd!.timeIntervalSince(cycleStart!)
        : 0

    // A bucket with no spend this cycle is omitted from the response rather than sent as zero.
    return CursorUsage(
        cursorModelsPercent: planUsage.autoPercentUsed ?? 0,
        otherModelsPercent: planUsage.apiPercentUsed ?? 0,
        cycleEndsAt: cycleEnd,
        cycleSeconds: cycleSeconds
    )
}

/// Fetches Cursor usage from the same dashboard endpoint the Cursor client uses.
/// Cursor records no usage snapshot on disk, so there is no offline fallback.
func fetchCursorUsage(completion: @escaping (CursorUsage?) -> Void) {
    let tokens = getCursorAccessTokens()
    if tokens.isEmpty {
        lastCursorResponseForDebug =
            "No live Grok token: sign in with Grok Build (`grok`) or the Cursor CLI (`cursor-agent login`)."
    }
    fetchCursorUsage(tokens: tokens[...], completion: completion)
}

/// Tries each token in turn, moving to the next only when Cursor rejects the current one.
private func fetchCursorUsage(tokens: ArraySlice<String>, completion: @escaping (CursorUsage?) -> Void) {
    guard
        let token = tokens.first,
        let url = URL(string: "https://api2.cursor.sh/aiserver.v1.DashboardService/GetCurrentPeriodUsage")
    else {
        completion(nil)
        return
    }

    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("1", forHTTPHeaderField: "connect-protocol-version")
    request.httpBody = Data("{}".utf8)

    let requestDict: [String: Any] = [
        "url": url.absoluteString,
        "method": "POST",
        "headers": [
            "Authorization": "Bearer ***",
            "Content-Type": "application/json",
            "connect-protocol-version": "1",
        ],
        "body": "{}",
    ]
    if let requestData = try? JSONSerialization.data(withJSONObject: requestDict, options: [.prettyPrinted]) {
        lastCursorRequestForDebug = String(data: requestData, encoding: .utf8)
    }

    URLSession(configuration: .ephemeral).dataTask(with: request) { data, response, _ in
        guard let data, let httpResponse = response as? HTTPURLResponse else {
            completion(nil)
            return
        }

        if let jsonObject = try? JSONSerialization.jsonObject(with: data),
            let prettyData = try? JSONSerialization.data(withJSONObject: jsonObject, options: .prettyPrinted)
        {
            lastCursorResponseForDebug = String(data: prettyData, encoding: .utf8)
        } else {
            lastCursorResponseForDebug = String(data: data, encoding: .utf8)
        }

        if httpResponse.statusCode == 401 || httpResponse.statusCode == 403, tokens.count > 1 {
            fetchCursorUsage(tokens: tokens.dropFirst(), completion: completion)
            return
        }

        guard
            (200..<300).contains(httpResponse.statusCode),
            let decoded = try? JSONDecoder().decode(CursorAPIUsageResponse.self, from: data)
        else {
            completion(nil)
            return
        }
        completion(usage(from: decoded))
    }.resume()
}
