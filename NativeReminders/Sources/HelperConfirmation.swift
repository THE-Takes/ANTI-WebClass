import Foundation

struct HelperConfirmation {
    private let file: URL
    private static let marker = Data("confirmed-v1".utf8)

    init(directory: URL) {
        file = directory.appendingPathComponent("manual-confirmation-v1")
    }

    static func currentUser() throws -> HelperConfirmation {
        let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                  appropriateFor: nil, create: true)
        return HelperConfirmation(directory: support.appendingPathComponent("ANTI-WebClass/Reminders", isDirectory: true))
    }

    var isConfirmed: Bool {
        (try? Data(contentsOf: file)) == Self.marker
    }

    func require(interactive: Bool, prompt: () -> Bool) throws -> Bool {
        if isConfirmed { return true }
        guard interactive, prompt() else { return false }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Self.marker.write(to: file, options: .atomic)
        return isConfirmed
    }
}

enum ConfirmationLanguage {
    case japanese, english

    var phrase: String {
        switch self {
        case .japanese:
            return "私は、この補助アプリが公式ではないことを確認し、WebClassの商標権者とは無関係であることを理解したうえで使用します。"
        case .english:
            return "I use this helper app knowing that it is unofficial and has no affiliation with the owner of the WebClass trademark."
        }
    }
}

struct ConfirmationInput {
    enum Feedback: Equatable {
        case incomplete, matched, mismatch(Int, Character?), rejected
    }

    private let target: [Character]
    private var lastInsert: TimeInterval?
    private var burst = 0

    init(phrase: String) {
        target = Self.normalize(phrase)
    }

    private static func normalize(_ value: String) -> [Character] {
        Array(value.precomposedStringWithCompatibilityMapping
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " "))
    }

    func compare(_ value: String) -> Feedback {
        let text = Self.normalize(value)
        for (index, character) in text.enumerated() {
            guard index < target.count else { return .mismatch(index + 1, nil) }
            if character != target[index] { return .mismatch(index + 1, target[index]) }
        }
        return text.count == target.count ? .matched : .incomplete
    }

    mutating func permits(_ text: String, composing: Bool, keyboard: Bool, time: TimeInterval) -> Bool {
        if composing || text.isEmpty {
            burst = 0
            lastInsert = nil
            return true
        }
        guard keyboard, text.count == 1, !text.contains(where: { $0.isNewline }) else { return false }
        burst = lastInsert.map { time - $0 < 0.04 } == true ? burst + 1 : 1
        lastInsert = time
        return burst < 8
    }
}
