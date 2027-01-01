# Mac で補助アプリをビルドする

macOS 14 以降と Xcode Command Line Tools が必要です。Apple シリコンと Intel の両方に対応するインストーラーを作成します。コマンドラインツールがない場合は `xcode-select --install` でインストールしてください。

```sh
git clone https://github.com/THE-Takes/ANTI-WebClass.git
cd ANTI-WebClass
bash NativeReminders/scripts/package-release.sh
(cd NativeReminders/dist && shasum -a 256 -c "ANTI-WebClass-Reminders-v$(cat ../VERSION).zip.sha256")
open "NativeReminders/dist/build/Install ANTI-WebClass Reminders.app"
```

公開済みの版を再現する場合は、ビルド前に対応するタグを選びます。例えば 0.5.0 のタグ公開後は `git checkout ver.0.5.0` が使えます。ビルドのみなら `bash NativeReminders/scripts/build.sh` を実行します。ビルド時にはリマインダーへのアクセスやブラウザへの登録は行いません。

通常のローカルビルドはアドホック署名を使います。Apple の Developer ID 署名や公証は含まれません。インストーラーが開いたら、[導入手順](README.public.ja.md) に従ってブラウザと拡張機能 ID を指定してください。

## リリース時のバージョン管理

0.5.0 以降、補助アプリは変更の有無にかかわらず本体と同じバージョンで配布します。本体の更新ごとに `NativeReminders/VERSION` と両方の Info.plist（`Info.plist`、`Installer-Info.plist`）のバージョンを揃えます。拡張機能の manifest.json、インストーラー、各ブラウザ用アプリ、ZIP 名の一致を確認し、同じリリースに ZIP と SHA-256 を掲載します。
