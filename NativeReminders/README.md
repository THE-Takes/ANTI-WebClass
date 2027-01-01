# ANTI-WebClass Reminders

[Build from source](BUILD_FROM_SOURCE.md) · [ソースからビルドする（日本語）](BUILD_FROM_SOURCE.ja.md) · [日本語の更新手順（バックアップ）](README.ja.md)

Ignavum develops this unofficial companion app independently of the WebClass provider and Kanagawa University. It syncs assignments from WebClass with Apple Reminders. The default list name remains `WebClass`. The installer registers the new executable path directly. The helper uses new registration IDs and stores its data under `~/Library/Application Support/ANTI-WebClass/Reminders/`. It does not migrate earlier registrations or data.

macOS 14+ / Google Chrome, Dia, or Firefox. The extension remains cross-platform. This host is only used when Apple Reminders is selected and the user grants the optional `nativeMessaging` permission. Chrome, Dia, and Firefox use separately identified helper apps and may coexist on one Mac.

## Build and install on your Mac

Use the ANTI-WebClass Reminders installer from [GitHub releases](https://github.com/THE-Takes/ANTI-WebClass/releases) when available. Use the installer for your extension version. You can also build the helper locally from the public source using [Build from source](BUILD_FROM_SOURCE.md) or the [Japanese guide](BUILD_FROM_SOURCE.ja.md). A local self-build does not require an Apple Developer membership, Developer ID certificate, or notarization credentials.

On first launch, type the Japanese or English statement by hand and select “Confirm and continue”. This confirmation is separate from the browser extension and shared across browsers for the current macOS user. If you installed from source, use Connect in settings to complete it before syncing. Cancelling still allows uninstallation.

The installer removes only the selected browser helper and registration when uninstalling. Uninstalling keeps the selected Reminders list and metadata files. During installation, the extension ID is written only to the selected browser's local native messaging manifest; installing another browser leaves the first registration in place.

When connecting, choose an existing list or click “新しいリストを作成…” to enter a custom name and choose a local or CalDAV account (including iCloud). “作成して接続” saves the new list and links it immediately. “戻る” returns to existing-list selection without creating a list. Empty names and save failures keep the creation dialog open for correction. Creation is available even when there are no existing writable lists, provided a supported account is available.

## Development setup

From the repository root on macOS, with Xcode Command Line Tools installed:

```sh
bash NativeReminders/scripts/build.sh
bash NativeReminders/scripts/install.sh <chrome|dia|firefox> <extension-ID>
```

The install script writes one extension ID to the selected browser's native messaging manifest (`allowed_origins` for Chrome/Dia with a 32-character ID, or `allowed_extensions` for Firefox with its Gecko ID such as `anti-webclass@ignavum.com`) and preserves the other supported browsers. The build script creates Universal 2 `.app` bundles (arm64 + x86_64) and ad-hoc signs them for local development. At launch each host verifies its own browser registration, executable path, bundle ID, and requesting origin/arguments.

The installer copies the app to `~/Applications/ANTI-WebClass Reminders Google Chrome.app`, `~/Applications/ANTI-WebClass Reminders Dia.app`, or `~/Applications/ANTI-WebClass Reminders Firefox.app` and registers the corresponding location:

```text
Google Chrome: ~/Library/Application Support/Google/Chrome/NativeMessagingHosts/com.ignavum.anti_webclass.reminders.chrome.json
Dia:           ~/Library/Application Support/Google/Chrome/NativeMessagingHosts/com.ignavum.anti_webclass.reminders.dia.json
Firefox:       ~/Library/Application Support/Mozilla/NativeMessagingHosts/com.ignavum.anti_webclass.reminders.firefox.json
```

Dia reads Chrome's native messaging directory. The browser-specific filenames keep both registrations separate. Reinstalling the Dia helper removes its old registration under `Dia/NativeMessagingHosts`; installing or uninstalling either helper preserves the other browser's registration. A build does not install or launch the EventKit host.

In the browser selected during installation, enable external ToDo integration in extension settings, choose Apple Reminders and click Connect. Accept the browser's native permission and macOS's reminder permission. The helper enumerates writable Reminders lists and asks the user to choose one. A list already linked to another extension cannot be selected. Connecting does not retrieve WebClass pages or export tasks; the existing home synchronization flow does that.

## Behavior and ownership

- The extension's existing synchronization engine is shared with TickTick. Remote title, deadline and completion are imported; a local mutation takes priority for that target. Trash forces remote completion. Missing active tasks are recreated during full sync.
- Only reminders bearing a valid `WC_SYNC_ID` in the managed list are read or modified. Removing that metadata makes a reminder unmanaged; the next full sync can recreate the task. Never remove metadata as a way to stop synchronization; disconnect or use WebClass's trash instead.
- ID matching prefers fallback URL, then source URL; remote item IDs are stored separately from assignments so the WebClass scraper does not need changing. EventKit IDs may change during full account sync; embedded sync IDs are used for recovery.
- Original metadata and current deadline follow TickTick's format. Apple-exported links are normalized to remove known session parameters. No task data goes to a custom server; Apple may sync the selected account through its normal service.
- Failed local edits are retained in a local pending queue so the next full sync does not pull stale remote data over them. Reads must complete before writes start. Calls are sequential; a per-extension process lock prevents concurrent writes by the same extension while allowing the two browser helpers to run together.
- Runtime connection, list IDs, pending edits and status are excluded from settings backup. They are local to this browser installation. The selected provider is a normal setting. Importing Apple settings on Windows does not fall back silently to TickTick.
- As with the current TickTick integration, a browser assignment store is intended for one WebClass account. This feature adds no account-switching or scraping behavior.

## Update / removal

Disable synchronization and close extension settings before rebuilding and reinstalling for the same extension ID. To remove the host:

```sh
bash NativeReminders/scripts/uninstall.sh <chrome|dia|firefox>
```

The uninstall script removes only the host registration and installed app. Reminders and list ownership preferences are retained to allow reconnection. Rebuilding with a different signature can require granting macOS permission again. If a selected list has been deleted, reconnect and choose an existing writable list; scheduled sync fails until then.

Keep a private backup of the Reminders data folder alongside the extension settings. The settings backup does not include the local metadata files.
