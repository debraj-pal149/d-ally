import Foundation

/// Soft App Store update prompt. Compares this install to the live listing.
/// Not now hides that store version until a newer one ships.
enum AppStoreUpdateService {
    private static let lastCheckedKey = "appStoreUpdate.lastCheckedAt"
    private static let dismissedVersionKey = "appStoreUpdate.dismissedStoreVersion"
    private static let minimumCheckInterval: TimeInterval = 12 * 60 * 60

    static var installedVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    /// UI tests pass `-dally.fakeStoreVersion 9.9.9` (or `1.0.0`) to skip the network.
    static var fakeStoreVersionOverride: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-dally.fakeStoreVersion"),
              args.indices.contains(index + 1) else { return nil }
        let value = args[index + 1]
        return value.isEmpty ? nil : value
    }

    static func isStoreVersionNewer(_ store: String, than installed: String) -> Bool {
        let storeParts = numericParts(store)
        let installedParts = numericParts(installed)
        let count = max(storeParts.count, installedParts.count)
        for index in 0..<count {
            let storePart = index < storeParts.count ? storeParts[index] : 0
            let installedPart = index < installedParts.count ? installedParts[index] : 0
            if storePart != installedPart { return storePart > installedPart }
        }
        return false
    }

    static func shouldOffer(storeVersion: String, installed: String, dismissed: String?) -> Bool {
        guard isStoreVersionNewer(storeVersion, than: installed) else { return false }
        if let dismissed, !isStoreVersionNewer(storeVersion, than: dismissed) {
            return false
        }
        return true
    }

    static func rememberDismissed(storeVersion: String) {
        UserDefaults.standard.set(storeVersion, forKey: dismissedVersionKey)
    }

    /// Returns the store version when it is newer than this install and not dismissed.
    static func availableStoreVersion(now: Date = Date(), session: URLSession = .shared) async -> String? {
        let storeVersion: String
        if let fake = fakeStoreVersionOverride {
            storeVersion = fake
        } else {
            if let last = UserDefaults.standard.object(forKey: lastCheckedKey) as? Date,
               now.timeIntervalSince(last) < minimumCheckInterval {
                return nil
            }
            UserDefaults.standard.set(now, forKey: lastCheckedKey)

            var request = URLRequest(url: AppLinks.appStoreLookup)
            request.timeoutInterval = 12
            request.cachePolicy = .reloadIgnoringLocalCacheData
            guard let (data, response) = try? await session.data(for: request),
                  let http = response as? HTTPURLResponse,
                  http.statusCode == 200,
                  let parsed = parseStoreVersion(fromLookupData: data)
            else {
                return nil
            }
            storeVersion = parsed
        }

        let dismissed = UserDefaults.standard.string(forKey: dismissedVersionKey)
        guard shouldOffer(storeVersion: storeVersion, installed: installedVersion, dismissed: dismissed) else {
            return nil
        }
        return storeVersion
    }

    static func parseStoreVersion(fromLookupData data: Data) -> String? {
        guard let lookup = try? JSONDecoder().decode(Lookup.self, from: data),
              let version = lookup.results.first?.version,
              !version.isEmpty else { return nil }
        return version
    }

    private static func numericParts(_ version: String) -> [Int] {
        version.split(separator: ".").map { Int($0) ?? 0 }
    }

    private struct Lookup: Decodable {
        struct Result: Decodable {
            var version: String?
        }
        var results: [Result]
    }
}
