import Foundation

struct ResolvedNativeCaller: Equatable {
    let origin: String
    let lockIdentifier: String
}

enum NativeHostRegistration {
    static func install(for browser: BrowserTarget, executableURL: URL, extensionID: String,
                        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) throws {
        var manifest: [String: Any] = [
            "name": browser.nativeHostName,
            "description": "ANTI-WebClass Reminders (unofficial helper by Ignavum)",
            "path": executableURL.path,
            "type": "stdio",
        ]
        if browser.usesAllowedExtensions {
            manifest["allowed_extensions"] = [extensionID]
        } else {
            manifest["allowed_origins"] = ["chrome-extension://\(extensionID)/"]
        }
        let data = try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys])
        let url = browser.manifestURL(hostName: browser.nativeHostName, homeDirectory: homeDirectory)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
        try removeManifests(at: browser.obsoleteManifestURLs(homeDirectory: homeDirectory))
    }

    static func uninstall(for browser: BrowserTarget,
                          homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) throws {
        let current = browser.manifestURL(hostName: browser.nativeHostName, homeDirectory: homeDirectory)
        try removeManifests(at: [current] + browser.obsoleteManifestURLs(homeDirectory: homeDirectory))
    }

    private static func removeManifests(at urls: [URL]) throws {
        for url in urls where FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    static func resolveCaller(arguments: [String],
                              bundleIdentifier: String? = Bundle.main.bundleIdentifier,
                              executablePath: String? = Bundle.main.executableURL?.path,
                              homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) -> ResolvedNativeCaller? {
        guard let registration = loadOwnManifest(bundleIdentifier: bundleIdentifier, homeDirectory: homeDirectory),
              registration.manifest["name"] as? String == registration.browser.nativeHostName,
              bundleIdentifier == registration.browser.bundleIdentifier,
              let executablePath,
              registration.manifest["path"] as? String == executablePath else {
            return nil
        }

        if registration.browser.usesAllowedExtensions {
            // Firefox launches native hosts with [executable, manifestPath, extensionID].
            guard arguments.count >= 3 else { return nil }
            let passedManifestURL = URL(fileURLWithPath: arguments[1]).standardizedFileURL.resolvingSymlinksInPath()
            let expectedManifestURL = registration.browser.manifestURL(
                hostName: registration.browser.nativeHostName,
                homeDirectory: homeDirectory
            ).standardizedFileURL.resolvingSymlinksInPath()
            guard passedManifestURL == expectedManifestURL else { return nil }
            let extensionID = arguments[2]
            guard registration.browser.isValidExtensionID(extensionID),
                  let allowedExtensions = registration.manifest["allowed_extensions"] as? [String],
                  allowedExtensions == [extensionID] else {
                return nil
            }
            let lockIdentifier = Data(extensionID.utf8).map { String(format: "%02x", $0) }.joined()
            return ResolvedNativeCaller(
                origin: "firefox-extension://\(extensionID)/",
                lockIdentifier: lockIdentifier
            )
        }

        guard arguments.count >= 2 else { return nil }
        let origin = arguments[1]
        guard origin.range(of: #"^chrome-extension://[a-p]{32}/$"#, options: .regularExpression) != nil,
              let allowedOrigins = registration.manifest["allowed_origins"] as? [String],
              allowedOrigins == [origin],
              let host = URL(string: origin)?.host else {
            return nil
        }
        return ResolvedNativeCaller(origin: origin, lockIdentifier: host)
    }

    static func allows(origin: String,
                       bundleIdentifier: String? = Bundle.main.bundleIdentifier,
                       executablePath: String? = Bundle.main.executableURL?.path,
                       homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) -> Bool {
        resolveCaller(
            arguments: ["", origin],
            bundleIdentifier: bundleIdentifier,
            executablePath: executablePath,
            homeDirectory: homeDirectory
        ) != nil
    }

    private static func loadOwnManifest(bundleIdentifier: String?,
                                        homeDirectory: URL) -> (browser: BrowserTarget, manifest: [String: Any])? {
        for browser in BrowserTarget.allCases where bundleIdentifier == browser.bundleIdentifier {
            let url = browser.manifestURL(hostName: browser.nativeHostName, homeDirectory: homeDirectory)
            guard let data = try? Data(contentsOf: url),
                  let manifest = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return nil
            }
            return (browser, manifest)
        }
        return nil
    }
}
