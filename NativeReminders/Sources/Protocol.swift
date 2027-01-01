import Foundation

enum NativeProtocol {
    static let version = 1
    static let maxMessageBytes = 900_000
    static let maxRequestIDBytes = 100
    static let snapshotPageSize = 10
    static let allowedTaskFields: Set<String> = [
        "id",
        "projectId",
        "title",
        "content",
        "dueDate",
        "hasDue",
        "status",
        "isAllDay",
        "timeZone",
        "displayCourse",
    ]
}

enum NativeCommand: String, CaseIterable {
    case status
    case connect
    case snapshot
    case create
    case patch
    case complete
    case delete
    case listCalendars = "list_calendars"
    case listTasks = "list_tasks"
    case createExternalTask = "create_external_task"
    case toggleExternalTask = "toggle_external_task"
}

struct NativeRequest {
    let requestId: String
    let command: NativeCommand
    let fields: [String: Any]

    static func extractValidRequestID(from data: Data) -> String? {
        guard let fields = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let requestId = fields["requestId"] as? String,
              !requestId.isEmpty,
              requestId.utf8.count <= NativeProtocol.maxRequestIDBytes else {
            return nil
        }
        return requestId
    }

    init(_ data: Data) throws {
        guard let fields = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw HostError(.invalidRequest, "Unsupported native protocol or command.")
        }
        guard fields["version"] as? Int == NativeProtocol.version else {
            throw HostError(.unsupportedProtocol, "Unsupported native protocol or command.")
        }
        guard let requestId = fields["requestId"] as? String,
              !requestId.isEmpty,
              requestId.utf8.count <= NativeProtocol.maxRequestIDBytes,
              let commandName = fields["command"] as? String,
              let command = NativeCommand(rawValue: commandName) else {
            throw HostError(.invalidRequest, "Unsupported native protocol or command.")
        }
        self.requestId = requestId
        self.command = command
        self.fields = fields
    }
}

enum NativeResponse {
    static func success(requestId: String, result: [String: Any]) -> [String: Any] {
        [
            "version": NativeProtocol.version,
            "requestId": requestId,
            "success": true,
            "result": result,
        ]
    }

    static func failure(requestId: String, error: Error) -> [String: Any] {
        let code = (error as? HostError)?.code ?? .internalError
        return [
            "version": NativeProtocol.version,
            "requestId": requestId,
            "success": false,
            "error": error.localizedDescription,
            "errorCode": code.rawValue,
        ]
    }
}

enum NativeFraming {
    static let maxBytes = NativeProtocol.maxMessageBytes

    static func readExactly(_ count: Int, from input: FileHandle) throws -> Data {
        var result = Data()
        while result.count < count {
            guard let chunk = try input.read(upToCount: count - result.count), !chunk.isEmpty else { break }
            result.append(chunk)
        }
        return result
    }

    static func read(from input: FileHandle) throws -> Data? {
        let prefix = try readExactly(4, from: input)
        if prefix.isEmpty { return nil }
        guard prefix.count == 4 else { throw HostError(.framingError, "Truncated native message header.") }
        let length = prefix.enumerated().reduce(UInt32(0)) { $0 | UInt32($1.element) << UInt32($1.offset * 8) }
        guard length > 0, length <= maxBytes else { throw HostError(.framingError, "Native message exceeds size limit.") }
        let body = try readExactly(Int(length), from: input)
        guard body.count == length else { throw HostError(.framingError, "Truncated native message body.") }
        return body
    }

    static func write(_ object: [String: Any], to output: FileHandle) throws {
        let body = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
        guard body.count <= maxBytes else { throw HostError(.framingError, "Native response exceeds size limit.") }
        var length = UInt32(body.count).littleEndian
        let header = withUnsafeBytes(of: &length) { Data($0) }
        try output.write(contentsOf: header + body)
    }
}

func syncIdentity(in content: String) -> String? {
    let lines = content.components(separatedBy: .newlines)
    for line in lines {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("WC_SYNC_ID:") {
            let value = String(trimmed.dropFirst("WC_SYNC_ID:".count))
            if value.range(of: "^wc_v1_[0-9a-f]{16}$", options: .regularExpression) != nil { return value }
        }
    }
    return nil
}

func validateTask(_ task: [String: Any], creating: Bool) throws {
    guard Set(task.keys).isSubset(of: NativeProtocol.allowedTaskFields) else {
        throw HostError(.invalidPayload, "Unsupported reminder fields.")
    }
    for key in ["title", "content", "displayCourse"] {
        if let value = task[key] {
            guard let text = value as? String, text.utf8.count <= (key == "title" ? 4096 : 64000) else {
                throw HostError(.invalidPayload, "Invalid reminder text.")
            }
        }
    }
    if let value = task["status"], let status = value as? Int, status != 0 && status != 2 {
        throw HostError(.invalidPayload, "Invalid completion status.")
    }
    if task["status"] != nil && !(task["status"] is Int) {
        throw HostError(.invalidPayload, "Invalid completion status.")
    }
    if let due = task["dueDate"], !(due is NSNull) {
        guard let text = due as? String, text.isEmpty || ReminderDates.parse(text) != nil else {
            throw HostError(.invalidPayload, "Invalid reminder deadline.")
        }
    }
    if creating {
        guard let title = task["title"] as? String, !title.isEmpty,
              let content = task["content"] as? String, syncIdentity(in: content) != nil else {
            throw HostError(.invalidPayload, "A task title and WebClass sync identity are required.")
        }
    }
}

enum ReminderDates {
    static func parse(_ text: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssZ"
        formatter.isLenient = false
        return formatter.date(from: text)
    }

    static func format(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Tokyo")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssZ"
        return formatter.string(from: date)
    }
}
