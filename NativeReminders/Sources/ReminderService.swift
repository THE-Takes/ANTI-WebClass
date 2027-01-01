import Foundation

struct ReminderListInfo: Equatable {
    let id: String
    let title: String
    let sourceID: String
    let sourceTitle: String
    let allowsContentModifications: Bool
}

struct StoredReminderItem: Equatable {
    let id: String
    let listID: String
    var title: String
    var notes: String
    var url: URL?
    var dueDate: Date?
    var isCompleted: Bool
    var lastModifiedDate: Date?
    var completionDate: Date?
}

enum ReminderDueDateUpdate: Equatable {
    case unchanged
    case clear
    case set(Date)
}

struct ReminderMutation: Equatable {
    var title: String?
    var notes: String?
    var url: URL?
    var dueDate: ReminderDueDateUpdate = .unchanged
    var isCompleted: Bool?
}

@MainActor
protocol ReminderBackend: AnyObject {
    var isAuthorized: Bool { get }
    var authorizationStatusRawValue: Int { get }
    func requestFullAccess() async throws -> Bool
    func list(withIdentifier id: String) -> ReminderListInfo?
    func availableLists() -> [ReminderListInfo]
    func availableSourceIDs() -> [String]
    func defaultSourceIdentifier() -> String?
    func chooseList(from lists: [ReminderListInfo], selectedID: String?, preferredSourceID: String?) throws -> ReminderListInfo
    func fetchReminders(inListID listID: String) async throws -> [StoredReminderItem]
    func findReminder(withIdentifier id: String) -> StoredReminderItem?
    func saveLegacyMigration(id: String, notes: String, url: URL?) throws -> StoredReminderItem
    func createReminder(inListID listID: String, mutation: ReminderMutation) throws -> StoredReminderItem
    func updateReminder(id: String, mutation: ReminderMutation) throws -> StoredReminderItem
    func completeReminder(id: String) throws -> StoredReminderItem
    func removeReminder(id: String) throws
}

@MainActor
final class ReminderService {
    private let backend: ReminderBackend
    private let metadata: ReminderMetadataStore
    private let selection: ListSelection
    private let legacyListID: String?
    private let hostVersion: String
    private var snapshot: [[String: Any]]?

    init(backend: ReminderBackend,
         metadata: ReminderMetadataStore,
         selection: ListSelection,
         legacyListID: String? = nil,
         hostVersion: String = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown") {
        self.backend = backend
        self.metadata = metadata
        self.selection = selection
        self.legacyListID = legacyListID
        self.hostVersion = hostVersion
    }

    private func managedList() throws -> ReminderListInfo? {
        guard let id = try selection.selectedID() else { return nil }
        return backend.list(withIdentifier: id)
    }

    private func status() throws -> [String: Any] {
        let authorized = backend.isAuthorized
        let list = authorized ? try managedList() : nil
        return [
            "authorized": authorized,
            "listId": list?.id ?? "",
            "listName": list?.title ?? "",
            "hostVersion": hostVersion,
            "compactNotes": true,
            "authorizationStatus": backend.authorizationStatusRawValue,
            "protocolVersion": NativeProtocol.version,
        ]
    }

    private func connect() async throws -> [String: Any] {
        if !backend.isAuthorized {
            guard try await backend.requestFullAccess() else {
                throw HostError(.permissionDenied, "リマインダーへのアクセスを許可してください。システム設定のプライバシーとセキュリティから変更できます。")
            }
        }
        let lists = backend.availableLists()
        let sources = backend.availableSourceIDs()
        guard !lists.isEmpty || !sources.isEmpty else {
            throw HostError(.listUnavailable, "利用可能なリマインダーリストや保存先がありません。リマインダーアプリでアカウントを設定してください。")
        }
        let currentID = try selection.selectedID() ?? legacyListID
        let preferredSourceID = lists.first(where: { $0.id == currentID })?.sourceID
            ?? backend.defaultSourceIdentifier()
        let chosen = try backend.chooseList(from: lists, selectedID: currentID, preferredSourceID: preferredSourceID)
        try selection.select(chosen.id)
        return try status()
    }

    private func parsedSourceURL(from content: String) -> URL? {
        let value = ReminderNoteFormat.labeled("WC_SOURCE_URL", in: content)
        guard let url = URL(string: value), ["https", "http"].contains(url.scheme ?? "") else {
            return nil
        }
        return url
    }

    private func buildMutation(from task: [String: Any], listID: String) throws -> ReminderMutation {
        var mutation = ReminderMutation()
        if let title = task["title"] as? String {
            mutation.title = title
        }
        if let content = task["content"] as? String {
            guard let identity = syncIdentity(in: content) else {
                throw HostError(.invalidPayload, "WebClass metadata is required.")
            }
            let record = ReminderNoteFormat.record(content: content, displayCourse: task["displayCourse"] as? String)
            try metadata.save(record, listID: listID, identity: identity)
            mutation.notes = ReminderNoteFormat.compact(course: record.course, identity: identity)
            mutation.url = parsedSourceURL(from: content)
        }
        if let due = task["dueDate"] {
            if let text = due as? String, !text.isEmpty, let date = ReminderDates.parse(text) {
                mutation.dueDate = .set(date)
            } else {
                mutation.dueDate = .clear
            }
        }
        if let value = task["status"] as? Int {
            mutation.isCompleted = (value == 2)
        }
        return mutation
    }

    private func serialize(_ item: StoredReminderItem) throws -> [String: Any] {
        var current = item
        guard let identity = syncIdentity(in: current.notes) else {
            throw HostError(.invalidPayload, "Missing sync identity.")
        }
        let listID = current.listID
        let originalModified = current.lastModifiedDate
        if ReminderNoteFormat.isLegacy(current.notes) {
            let record = ReminderNoteFormat.record(content: current.notes)
            try metadata.save(record, listID: listID, identity: identity)
            let compactNotes = ReminderNoteFormat.compact(course: record.course, identity: identity)
            let sourceURL = parsedSourceURL(from: current.notes)
            current = try backend.saveLegacyMigration(id: current.id, notes: compactNotes, url: sourceURL)
        }
        let content = ReminderNoteFormat.restoredContent(
            notes: current.notes,
            record: metadata.get(listID: listID, identity: identity),
            sourceURL: current.url?.absoluteString
        )
        var result: [String: Any] = [
            "id": current.id,
            "projectId": current.listID,
            "title": current.title,
            "content": content,
            "status": current.isCompleted ? 2 : 0,
            "isAllDay": false,
            "timeZone": "Asia/Tokyo",
            "dueDate": "",
        ]
        if let dueDate = current.dueDate {
            result["dueDate"] = ReminderDates.format(dueDate)
        }
        if let date = originalModified {
            result["modifiedTime"] = ReminderDates.format(date)
        }
        if let date = current.completionDate {
            result["completedTime"] = ReminderDates.format(date)
        }
        return result
    }

    private func serializeExternal(_ item: StoredReminderItem) -> [String: Any] {
        var result: [String: Any] = [
            "id": item.id,
            "projectId": item.listID,
            "title": item.title,
            "content": item.notes,
            "status": item.isCompleted ? 2 : 0,
            "isAllDay": false,
            "timeZone": "Asia/Tokyo",
            "dueDate": "",
        ]
        if let dueDate = item.dueDate {
            result["dueDate"] = ReminderDates.format(dueDate)
        }
        if let date = item.lastModifiedDate {
            result["modifiedTime"] = ReminderDates.format(date)
        }
        if let date = item.completionDate {
            result["completedTime"] = ReminderDates.format(date)
        }
        return result
    }

    private func handleExternalListCommand(_ request: NativeRequest) async throws -> [String: Any] {
        switch request.command {
        case .listCalendars:
            let managedId = (try? selection.selectedID()) ?? ""
            let lists: [[String: Any]] = backend.availableLists().map { list in
                [
                    "id": list.id,
                    "name": list.title,
                    "sourceTitle": list.sourceTitle,
                    "allowsContentModifications": list.allowsContentModifications,
                    "isPrimary": list.id == managedId,
                ]
            }
            return ["lists": lists]
        case .listTasks:
            guard let listId = request.fields["listId"] as? String, !listId.isEmpty,
                  let targetList = backend.list(withIdentifier: listId) else {
                throw HostError(.listUnavailable, "指定されたリマインダーリストが見つかりません。")
            }
            let items = try await backend.fetchReminders(inListID: targetList.id)
            let offset = request.fields["offset"] as? Int ?? 0
            let serialized = items.map(serializeExternal)
            guard offset >= 0, offset <= serialized.count else {
                throw HostError(.invalidRequest, "Invalid list_tasks cursor.")
            }
            return [
                "tasks": Array(serialized.dropFirst(offset).prefix(NativeProtocol.snapshotPageSize)),
                "total": serialized.count,
                "listId": targetList.id,
                "listName": targetList.title,
            ]
        case .createExternalTask:
            guard let listId = request.fields["listId"] as? String, !listId.isEmpty,
                  let targetList = backend.list(withIdentifier: listId),
                  targetList.allowsContentModifications else {
                throw HostError(.listUnavailable, "指定されたリマインダーリストに書き込めません。")
            }
            guard let task = request.fields["task"] as? [String: Any],
                  let rawTitle = task["title"] as? String else {
                throw HostError(.invalidPayload, "タスクのタイトルが必要です。")
            }
            let title = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else {
                throw HostError(.invalidPayload, "タスクのタイトルが必要です。")
            }
            var mutation = ReminderMutation()
            mutation.title = title
            if let notes = task["content"] as? String, !notes.isEmpty {
                mutation.notes = notes
            }
            if let due = task["dueDate"] as? String, !due.isEmpty, let date = ReminderDates.parse(due) {
                mutation.dueDate = .set(date)
            }
            let created = try backend.createReminder(inListID: targetList.id, mutation: mutation)
            return serializeExternal(created)
        case .toggleExternalTask:
            guard let listId = request.fields["listId"] as? String, !listId.isEmpty,
                  let targetList = backend.list(withIdentifier: listId),
                  targetList.allowsContentModifications,
                  let id = request.fields["id"] as? String,
                  let existing = backend.findReminder(withIdentifier: id),
                  existing.listID == targetList.id else {
                throw HostError(.reminderNotFound, "対象のリマインダーが見つかりません。")
            }
            let task = request.fields["task"] as? [String: Any]
            let nextCompleted = (task?["status"] as? Int) == 2
            var mutation = ReminderMutation()
            mutation.isCompleted = nextCompleted
            let updated = try backend.updateReminder(id: id, mutation: mutation)
            return serializeExternal(updated)
        default:
            throw HostError(.invalidRequest, "Unsupported operation.")
        }
    }

    func handle(_ request: NativeRequest) async throws -> [String: Any] {
        if request.command == .status { return try status() }
        if request.command == .connect { return try await connect() }
        guard backend.isAuthorized else {
            throw HostError(.permissionDenied, "リマインダーのアクセス権限がありません。設定画面で再接続してください。")
        }
        switch request.command {
        case .listCalendars, .listTasks, .createExternalTask, .toggleExternalTask:
            return try await handleExternalListCommand(request)
        default:
            break
        }
        guard let list = try managedList(),
              list.allowsContentModifications,
              request.fields["listId"] as? String == list.id else {
            throw HostError(.listUnavailable, "同期先リストが見つかりません。設定画面で再接続してください。")
        }
        switch request.command {
        case .status, .connect, .listCalendars, .listTasks, .createExternalTask, .toggleExternalTask:
            return [:]
        case .snapshot:
            let offset = request.fields["offset"] as? Int ?? 0
            if offset == 0 {
                snapshot = try await backend.fetchReminders(inListID: list.id)
                    .filter { syncIdentity(in: $0.notes) != nil }
                    .map(serialize)
            }
            guard let snapshot, offset >= 0, offset <= snapshot.count else {
                throw HostError(.invalidRequest, "Invalid snapshot cursor.")
            }
            return [
                "tasks": Array(snapshot.dropFirst(offset).prefix(NativeProtocol.snapshotPageSize)),
                "total": snapshot.count,
            ]
        case .create:
            guard let task = request.fields["task"] as? [String: Any] else {
                throw HostError(.invalidPayload, "Missing task.")
            }
            try validateTask(task, creating: true)
            let identity = syncIdentity(in: task["content"] as? String ?? "")!
            // Recover a successful write whose response was lost, even if EventKit changed the local ID.
            if let existing = try await backend.fetchReminders(inListID: list.id)
                .first(where: { syncIdentity(in: $0.notes) == identity }) {
                return try serialize(existing)
            }
            let mutation = try buildMutation(from: task, listID: list.id)
            let created = try backend.createReminder(inListID: list.id, mutation: mutation)
            return try serialize(created)
        case .patch, .complete, .delete:
            guard let id = request.fields["id"] as? String,
                  let existing = backend.findReminder(withIdentifier: id),
                  existing.listID == list.id,
                  syncIdentity(in: existing.notes) != nil else {
                throw HostError(.reminderNotFound, "同期対象のリマインダーが見つかりません。再同期してください。")
            }
            switch request.command {
            case .patch:
                guard let task = request.fields["task"] as? [String: Any] else {
                    throw HostError(.invalidPayload, "Missing task patch.")
                }
                try validateTask(task, creating: false)
                let mutation = try buildMutation(from: task, listID: list.id)
                let updated = try backend.updateReminder(id: id, mutation: mutation)
                return try serialize(updated)
            case .complete:
                let updated = try backend.completeReminder(id: id)
                return try serialize(updated)
            case .delete:
                // Only uncompleted managed duplicates may be removed by the shared engine.
                guard !existing.isCompleted else {
                    throw HostError(.completedDeleteForbidden, "Completed reminders cannot be deleted by sync.")
                }
                try backend.removeReminder(id: id)
                return [:]
            default:
                throw HostError(.invalidRequest, "Unsupported operation.")
            }
        }
    }
}

enum NativeSessionRunner {
    static func run(input: FileHandle,
                    output: FileHandle,
                    locked: Bool,
                    handler: @MainActor (NativeRequest) async throws -> [String: Any]) async throws {
        while let body = try NativeFraming.read(from: input) {
            let requestId = NativeRequest.extractValidRequestID(from: body) ?? ""
            do {
                let request = try NativeRequest(body)
                guard locked else {
                    throw HostError(.hostBusy, "別の同期が実行中です。少し待ってから再試行してください。")
                }
                let result = try await handler(request)
                try NativeFraming.write(NativeResponse.success(requestId: request.requestId, result: result), to: output)
            } catch {
                try NativeFraming.write(NativeResponse.failure(requestId: requestId, error: error), to: output)
            }
        }
    }
}
