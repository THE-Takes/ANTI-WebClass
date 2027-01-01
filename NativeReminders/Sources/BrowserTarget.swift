import Foundation

enum BrowserTarget: Int, CaseIterable {
    case googleChrome = 1
    case dia = 2
    case firefox = 3

    var displayName: String {
        switch self {
        case .googleChrome: return "Google Chrome"
        case .dia: return "Dia"
        case .firefox: return "Firefox"
        }
    }

    var extensionsPageURL: String {
        switch self {
        case .googleChrome: return "chrome://extensions"
        case .dia: return "dia://extensions"
        case .firefox: return "about:debugging#/runtime/this-firefox"
        }
    }

    var nativeHostName: String {
        switch self {
        case .googleChrome: return "com.ignavum.anti_webclass.reminders.chrome"
        case .dia: return "com.ignavum.anti_webclass.reminders.dia"
        case .firefox: return "com.ignavum.anti_webclass.reminders.firefox"
        }
    }

    // Native Messaging validates the original installation path independently of the app's display name.
    var appName: String {
        "ANTI-WebClass Reminders \(displayName).app"
    }

    var bundleIdentifier: String {
        switch self {
        case .googleChrome: return "com.ignavum.anti-webclass.reminders.chrome"
        case .dia: return "com.ignavum.anti-webclass.reminders.dia"
        case .firefox: return "com.ignavum.anti-webclass.reminders.firefox"
        }
    }

    var usesAllowedExtensions: Bool {
        self == .firefox
    }

    var defaultExtensionID: String? {
        switch self {
        case .googleChrome, .dia: return nil
        case .firefox: return "anti-webclass@ignavum.com"
        }
    }

    func isValidExtensionID(_ extensionID: String) -> Bool {
        switch self {
        case .googleChrome, .dia:
            return extensionID.range(of: #"^[a-p]{32}$"#, options: .regularExpression) != nil
        case .firefox:
            let emailFormat = extensionID.range(of: #"^[A-Za-z0-9._-]+@[A-Za-z0-9._-]+$"#, options: .regularExpression) != nil
            let uuidFormat = extensionID.range(of: #"^\{[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\}$"#, options: .regularExpression) != nil
            return emailFormat || uuidFormat
        }
    }

    func manifestURL(hostName: String, homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL {
        switch self {
        case .googleChrome, .dia:
            // Dia reads Chrome's native-host directory; distinct host names keep registrations separate.
            return homeDirectory
                .appendingPathComponent("Library/Application Support/Google/Chrome/NativeMessagingHosts", isDirectory: true)
                .appendingPathComponent("\(hostName).json")
        case .firefox:
            return homeDirectory
                .appendingPathComponent("Library/Application Support/Mozilla/NativeMessagingHosts", isDirectory: true)
                .appendingPathComponent("\(hostName).json")
        }
    }

    func obsoleteManifestURLs(homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) -> [URL] {
        switch self {
        case .googleChrome:
            return [manifestURL(hostName: "com.ignavum.anti_webclass.reminders", homeDirectory: homeDirectory)]
        case .dia:
            let legacyDirectory = homeDirectory.appendingPathComponent("Library/Application Support/Dia/NativeMessagingHosts", isDirectory: true)
            return [nativeHostName, "com.ignavum.anti_webclass.reminders"].map {
                legacyDirectory.appendingPathComponent("\($0).json")
            }
        case .firefox:
            return []
        }
    }
}
