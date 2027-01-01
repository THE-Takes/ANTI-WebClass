import EventKit
import Foundation

@MainActor
final class EventKitReminderBackend: ReminderBackend {
    private let store = EKEventStore()

    var isAuthorized: Bool {
        EKEventStore.authorizationStatus(for: .reminder) == .fullAccess
    }

    var authorizationStatusRawValue: Int {
        EKEventStore.authorizationStatus(for: .reminder).rawValue
    }

    func requestFullAccess() async throws -> Bool {
        try await store.requestFullAccessToReminders()
    }

    func list(withIdentifier id: String) -> ReminderListInfo? {
        guard let calendar = store.calendar(withIdentifier: id) else { return nil }
        return listInfo(from: calendar)
    }

    func availableLists() -> [ReminderListInfo] {
        store.calendars(for: .reminder)
            .filter(\.allowsContentModifications)
            .sorted { $0.source.title == $1.source.title ? $0.title < $1.title : $0.source.title < $1.source.title }
            .map(listInfo(from:))
    }

    func availableSourceIDs() -> [String] {
        writableSources().map(\.sourceIdentifier)
    }

    func defaultSourceIdentifier() -> String? {
        store.defaultCalendarForNewReminders()?.source.sourceIdentifier
    }

    func chooseList(from lists: [ReminderListInfo], selectedID: String?, preferredSourceID: String?) throws -> ReminderListInfo {
        let calendars = lists.compactMap { store.calendar(withIdentifier: $0.id) }
        let sources = writableSources()
        let chosen = try ListPicker.choose(from: calendars, selectedID: selectedID, canCreate: !sources.isEmpty) {
            ListCreation.create(in: store, sources: sources, preferredSourceID: preferredSourceID)
        }
        return listInfo(from: chosen)
    }

    func fetchReminders(inListID listID: String) async throws -> [StoredReminderItem] {
        guard let list = store.calendar(withIdentifier: listID) else {
            throw HostError(.listUnavailable, "同期先リストが見つかりません。設定画面で再接続してください。")
        }
        let predicate = store.predicateForReminders(in: [list])
        let reminders = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[EKReminder], Error>) in
            store.fetchReminders(matching: predicate) { items in
                guard let items else {
                    continuation.resume(throwing: HostError(.storageIOError, "リマインダーの取得に失敗しました。再接続してください。"))
                    return
                }
                continuation.resume(returning: items)
            }
        }
        return reminders.map(item(from:))
    }

    func findReminder(withIdentifier id: String) -> StoredReminderItem? {
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else { return nil }
        return item(from: reminder)
    }

    func saveLegacyMigration(id: String, notes: String, url: URL?) throws -> StoredReminderItem {
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else {
            throw HostError(.reminderNotFound, "同期対象のリマインダーが見つかりません。再同期してください。")
        }
        reminder.notes = notes
        if let url { reminder.url = url }
        try store.save(reminder, commit: true)
        return item(from: reminder)
    }

    func createReminder(inListID listID: String, mutation: ReminderMutation) throws -> StoredReminderItem {
        guard let list = store.calendar(withIdentifier: listID) else {
            throw HostError(.listUnavailable, "同期先リストが見つかりません。設定画面で再接続してください。")
        }
        let reminder = EKReminder(eventStore: store)
        reminder.calendar = list
        apply(mutation, to: reminder)
        try store.save(reminder, commit: true)
        return item(from: reminder)
    }

    func updateReminder(id: String, mutation: ReminderMutation) throws -> StoredReminderItem {
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else {
            throw HostError(.reminderNotFound, "同期対象のリマインダーが見つかりません。再同期してください。")
        }
        apply(mutation, to: reminder)
        try store.save(reminder, commit: true)
        return item(from: reminder)
    }

    func completeReminder(id: String) throws -> StoredReminderItem {
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else {
            throw HostError(.reminderNotFound, "同期対象のリマインダーが見つかりません。再同期してください。")
        }
        reminder.isCompleted = true
        try store.save(reminder, commit: true)
        return item(from: reminder)
    }

    func removeReminder(id: String) throws {
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else {
            throw HostError(.reminderNotFound, "同期対象のリマインダーが見つかりません。再同期してください。")
        }
        try store.remove(reminder, commit: true)
    }

    private func writableSources() -> [EKSource] {
        store.sources
            .filter { $0.sourceType == .local || $0.sourceType == .calDAV }
            .sorted { $0.title < $1.title }
    }

    private func listInfo(from calendar: EKCalendar) -> ReminderListInfo {
        ReminderListInfo(
            id: calendar.calendarIdentifier,
            title: calendar.title,
            sourceID: calendar.source.sourceIdentifier,
            sourceTitle: calendar.source.title,
            allowsContentModifications: calendar.allowsContentModifications
        )
    }

    private func item(from reminder: EKReminder) -> StoredReminderItem {
        var dueDate: Date?
        if let components = reminder.dueDateComponents {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = components.timeZone ?? TimeZone(identifier: "Asia/Tokyo")!
            dueDate = calendar.date(from: components)
        }
        return StoredReminderItem(
            id: reminder.calendarItemIdentifier,
            listID: reminder.calendar.calendarIdentifier,
            title: reminder.title ?? "",
            notes: reminder.notes ?? "",
            url: reminder.url,
            dueDate: dueDate,
            isCompleted: reminder.isCompleted,
            lastModifiedDate: reminder.lastModifiedDate,
            completionDate: reminder.completionDate
        )
    }

    private func apply(_ mutation: ReminderMutation, to reminder: EKReminder) {
        if let title = mutation.title { reminder.title = title }
        if let notes = mutation.notes { reminder.notes = notes }
        if let url = mutation.url { reminder.url = url }
        switch mutation.dueDate {
        case .unchanged:
            break
        case .clear:
            reminder.dueDateComponents = nil
        case .set(let date):
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
            reminder.dueDateComponents = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second, .timeZone], from: date)
        }
        if let isCompleted = mutation.isCompleted { reminder.isCompleted = isCompleted }
    }
}

@MainActor
final class ReminderStore {
    private let service: ReminderService
    private let confirmation: HelperConfirmation

    init(origin: String, metadataDirectory: URL) throws {
        guard let extensionID = URL(string: origin)?.host,
              let browser = BrowserTarget.allCases.first(where: { $0.bundleIdentifier == Bundle.main.bundleIdentifier }) else {
            throw HostError(.unregisteredOrigin, "Invalid extension origin or helper identity.")
        }
        let metadataFile = metadataDirectory.appendingPathComponent("metadata-\(browser.nativeHostName)-\(extensionID).json")
        let oldMetadataFile = metadataDirectory.appendingPathComponent("metadata-\(extensionID).json")
        try ReminderMetadataStore.migrateLegacyFileIfNeeded(from: oldMetadataFile, to: metadataFile)
        let metadata = try ReminderMetadataStore(file: metadataFile)
        let selection = ListSelection(directory: metadataDirectory, origin: browser.bundleIdentifier + "|" + origin)
        let legacyListID = UserDefaults(suiteName: "com.ignavum.anti-webclass.reminders")?.string(forKey: "managedList." + origin)
        confirmation = HelperConfirmation(directory: metadataDirectory)
        self.service = ReminderService(
            backend: EventKitReminderBackend(),
            metadata: metadata,
            selection: selection,
            legacyListID: legacyListID
        )
    }

    func handle(_ request: NativeRequest) async throws -> [String: Any] {
        // Only an explicit connection may open a window. Background requests fail closed.
        let confirmed: Bool
        do {
            confirmed = try confirmation.require(interactive: request.command == .connect,
                                                 prompt: ConfirmationDialog.present)
        } catch {
            throw HostError(.storageIOError, "補助アプリの確認を保存できませんでした。")
        }
        guard confirmed else {
            throw HostError(request.command == .connect ? .userCancelled : .permissionDenied,
                            "補助アプリの手入力確認が必要です。設定からAppleリマインダーに再接続してください。")
        }
        return try await service.handle(request)
    }
}
