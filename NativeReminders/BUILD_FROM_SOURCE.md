# Build ANTI-WebClass Reminders on macOS

Use macOS 14 or later and Xcode Command Line Tools. Run `xcode-select --install` if the tools are missing. To reproduce a published version, check out its matching tag before building.

```sh
git clone https://github.com/THE-Takes/ANTI-WebClass.git
cd ANTI-WebClass
bash NativeReminders/scripts/package-release.sh
(cd NativeReminders/dist && shasum -a 256 -c "ANTI-WebClass-Reminders-v$(cat ../VERSION).zip.sha256")
open "NativeReminders/dist/build/Install ANTI-WebClass Reminders.app"
```

The package includes universal Apple silicon and Intel apps. Local builds use ad hoc signing by default, without Developer ID signing or notarization. To build only the helpers, run `bash NativeReminders/scripts/build.sh`. Building does not register the helpers or access Reminders. [Follow the installation guide](README.md) to register your browser and extension ID.

Starting with 0.5.0, release the helper and the extension together with the same version on every release. Keep VERSION, Info.plist and Installer-Info.plist in sync with the extension manifest. Verify the installer and each embedded helper, then attach the ZIP and its SHA-256 checksum to the same release.
