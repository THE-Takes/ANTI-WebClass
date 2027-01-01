import AppKit
import Darwin
import Foundation

@main
struct RemindersHost {
    @MainActor
    static func main() async {
        let arguments = CommandLine.arguments
        guard let caller = NativeHostRegistration.resolveCaller(arguments: arguments) else {
            FileHandle.standardError.write(Data("Unregistered extension origin. Install the host for this extension ID.\n".utf8))
            return
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        do {
            let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                .appendingPathComponent("ANTI-WebClass/Reminders", isDirectory: true)
            try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
            let appID = Bundle.main.bundleIdentifier ?? "unknown"
            let lockName = "host-\(appID)-\(caller.lockIdentifier).lock"
            let lock = open(support.appendingPathComponent(lockName).path, O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
            guard lock >= 0 else { throw HostError(.storageIOError, "Cannot open native host lock.") }
            defer { close(lock) }
            // Serialize each extension while allowing different browser helpers to sync separate lists.
            let locked = flock(lock, LOCK_EX | LOCK_NB) == 0
            defer { if locked { flock(lock, LOCK_UN) } }
            let store = try ReminderStore(origin: caller.origin, metadataDirectory: support)
            // Keep AppKit's main run loop alive while EventKit displays its permission prompt.
            // Blocking native-messaging input on the main actor prevents that prompt from appearing.
            Task.detached {
                await processMessages(store: store, locked: locked)
            }
            app.run()
        } catch {
            FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
        }
    }

    private static func processMessages(store: ReminderStore, locked: Bool) async {
        do {
            try await NativeSessionRunner.run(input: .standardInput, output: .standardOutput, locked: locked, handler: store.handle)
        } catch {
            FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
        }
        await MainActor.run {
            NSApplication.shared.terminate(nil)
        }
    }
}
