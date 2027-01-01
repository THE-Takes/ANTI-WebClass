# ANTI-WebClass Privacy Policy

This policy applies to the GitHub, Chrome Web Store and Firefox Add-ons releases. You can also open it from About in Settings.

Use of information obtained through this extension complies with the Chrome Web Store User Data Policy, including its Limited Use requirements.

Ignavum independently develops ANTI-WebClass. Neither Japan Data Pacific nor Kanagawa University provides, endorses or is affiliated with this unofficial extension.

**Auto-saving readings and exams, saving videos, automatic sign-in and syncing tasks with external services are optional and off by default.** We use your information to provide the features below. We do not sell it, use it for advertising or send it elsewhere for behavioral analytics.

## Update checks in the GitHub release

When automatic update checks are enabled, the GitHub release retrieves the latest release metadata from the GitHub API and compares versions on your device. The check sends no course data or login credentials. The two store releases do not make this request.

## What the extension reads and where it stores data

On Kanagawa University’s WebClass site (`https://kulms.kanagawa-u.ac.jp/webclass/`), the extension reads the active tab’s URL and page content. It uses your signed-in session to update your timetable and assignments and to display and save materials. Store versions do not run in private or incognito windows.

- To display Home and courses and manage tasks, the extension reads user and course identifiers, timetables, assignment titles, deadlines and submission status, messages and unread status, attendance and grades.
- The extension records your acknowledgment of its unofficial status and consent to data use only in this browser profile. It neither stores nor sends the text you type to confirm or the timing of keystrokes. It does not send the confirmation status elsewhere or include it in settings backups.
- Extension storage in this browser profile holds display preferences including the WebClass language, your icon, retrieved assignments, personal tasks and notes, and information needed for sync. Some display and navigation data is also kept in WebClass site storage.
- You can enable auto-save separately for readings and exams. For each enabled type the extension records the titles, URLs, availability dates, course names and user identifiers for time-limited materials on course lists. Within your storage limits it saves the contents of materials you open, including attachments, exam questions and your answers. Video saving requires a separate setting and connects to the streaming service specified by the material. Save only content you have permission to keep.
- Saved content remains after its availability period ends. Turning off auto-save stops new list and content saves for that type. Each tab also handles session information needed to display saved content and identify the user.
- Archive data, answers and files are encrypted on your device using AES-256-GCM. Older archives migrate progressively on first access. The key is in the same browser profile. People sharing your signed-in device may be able to view your data on screen. This archive encryption does not cover display settings, regular tasks or notes.

## Automatic sign-in

The user ID and password you enter under Settings → Advanced → Automatic sign-in are encrypted and stored in this browser. The extension fills in and submits them on Kanagawa University’s login page (`https://kulms.kanagawa-u.ac.jp/webclass/login.php`). It does not send them to the developer or task sync providers. **Do not use this feature on a shared device.**

## External sync

If you connect a service under Settings → ToDo, sync also runs in the background while the browser is running. This includes tasks you create manually. The extension exchanges task and course names, deadlines, links, sync IDs and completion status with the service.

### TickTick

When you grant read and write access on TickTick, the developer’s authentication server (`auth.ignavum.com`, Cloudflare Workers) receives the authorization code and returns a TickTick access token to the extension. The extension encrypts the token and stores it in the browser.

The server handles the return address and authentication verification data and uses IP addresses for rate limiting. Authentication cookies last up to 10 minutes and temporary token exchange tickets last 60 seconds. The server does not receive your WebClass credentials, course materials or task content.

The extension sends tasks directly to TickTick (`api.ticktick.com`). It uses a project named WebClass and creates it if needed. Even with shortened display names, notes include the full course name, original assignment title and deadline.

### Apple Reminders on macOS

The companion app stores confirmation status locally for each Mac user and shares that status across browsers used by the same user. It does not store or send the confirmation text or typing intervals.

Once you authorize the connection and access, the separately installed ANTI-WebClass Reminders app reads and writes the selected list, such as WebClass. Sync information including original titles and deadlines is also stored under `~/Library/Application Support/ANTI-WebClass/Reminders/` on your Mac. Your account settings may sync reminders to other devices through iCloud or another service.

### Additional lists and sharing

When you choose lists the extension retrieves list names and IDs. For lists added to Home it reads titles, notes, deadlines and completion status and syncs changes such as marking tasks complete. Members of shared lists may see assignment titles and links. Check sharing permissions before connecting.

## Consent and permissions

Before use, acknowledge the extension’s unofficial status and review data use on Home. Choose Use WebClass only to skip using the extension on that page. If an update requires renewed confirmation, automatic sign-in and external sync resume after you confirm. Select the types of material to save again.

Firefox discloses access to WebClass page content and website addresses at installation. Sending credentials and personal identifiers requires separate permission in the relevant settings. Revoking permissions in Firefox Add-ons stops the corresponding transfers. Stored data remains.

## Stopping storage and deleting data

- **Automatic sign-in** retains saved data when you turn it off. Delete the saved password and clear the user ID first.
- **Materials** can be set to stop saving under Settings → Materials → Auto-save and backup. Delete individual saved items or use Delete all in Archive on Home.
- **External sync** can be disconnected under Settings → ToDo. If TickTick authorization could not be revoked, revoke it in TickTick. Synced tasks and Mac companion app sync data remain. Delete them separately after disconnecting if no longer needed.
- **Tasks** can be removed from the extension using Delete all tasks in Settings → ToDo. External tasks remain. WebClass assignments reappear on the next refresh.
- **Uninstalling the extension** removes extension storage and archive data. Clear WebClass site data separately in browser settings. This may also sign you out.

Manage downloads, exported backups and clipboard contents separately. Settings backups exclude automatic sign-in credentials and TickTick authentication information but may include tasks if selected. Exported settings and material backups are unencrypted. Material backups include your answers. Keep backups private and delete them when no longer needed.

## Contact

Contact Ignavum through [GitHub Issues](https://github.com/THE-Takes/ANTI-WebClass/issues). Posts are public. Do not post passwords, student numbers, authentication data, materials, answers, or screenshots and logs containing personal information.
