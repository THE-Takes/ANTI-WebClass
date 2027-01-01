import AppKit

@MainActor
enum ConfirmationDialog {
    static func present() -> Bool {
        var language: ConfirmationLanguage = Locale.preferredLanguages.first?.hasPrefix("en") == true ? .english : .japanese
        while true {
            let japanese = language == .japanese
            let alert = NSAlert()
            alert.messageText = japanese ? "この補助アプリは非公式です" : "This helper app is unofficial"
            alert.informativeText = japanese
                ? "ANTI-WebClass Reminders は Ignavum が独自に開発した補助アプリです。日本データパシフィック株式会社および神奈川大学による提供・公認・提携はありません。\n\nご本人による手入力が必要です。貼り付けや自動入力による確認は無効です。"
                : "Ignavum developed ANTI-WebClass Reminders independently. Neither Japan Data Pacific nor Kanagawa University provides, endorses or is affiliated with this app.\n\nPlease type the statement yourself. Pasted or automated input is not accepted."
            let confirm = alert.addButton(withTitle: japanese ? "確認して利用する" : "Confirm and continue")
            confirm.isEnabled = false
            alert.addButton(withTitle: japanese ? "キャンセル" : "Cancel").keyEquivalent = "\u{1b}"
            alert.addButton(withTitle: japanese ? "English" : "日本語")
            let width: CGFloat = 440
            let inset: CGFloat = 12
            let example = NSTextField(wrappingLabelWithString: language.phrase)
            example.font = .systemFont(ofSize: 15, weight: .medium)
            let textWidth = width - 2 * inset
            example.preferredMaxLayoutWidth = textWidth
            let textHeight = ceil(example.fittingSize.height)
            let box = NSBox(frame: NSRect(x: 0, y: 160, width: width, height: textHeight + 2 * inset))
            box.boxType = .custom
            box.titlePosition = .noTitle
            box.contentViewMargins = .zero
            box.cornerRadius = 8
            box.borderWidth = 1
            box.borderColor = NSColor.systemBlue.withAlphaComponent(0.65)
            box.fillColor = NSColor.systemBlue.withAlphaComponent(0.10)
            example.frame = NSRect(x: inset, y: inset, width: textWidth, height: textHeight)
            box.contentView?.addSubview(example)

            let panel = NSView(frame: NSRect(x: 0, y: 0, width: width, height: box.frame.maxY + 28))
            let heading = NSTextField(labelWithString: japanese ? "確認文" : "Statement to type")
            heading.font = .boldSystemFont(ofSize: 14)
            heading.frame = NSRect(x: 0, y: box.frame.maxY + 6, width: width, height: 20)
            panel.addSubview(heading)
            panel.addSubview(box)

            let instruction = japanese ? "上の枠内の確認文をそのまま手入力してください。" : "Type the exact text from the box above by hand."
            let label = NSTextField(labelWithString: japanese ? "入力欄" : "Your entry")
            label.font = .boldSystemFont(ofSize: 14)
            label.sizeToFit()
            label.setFrameOrigin(NSPoint(x: 0, y: 126))
            panel.addSubview(label)
            let direction = NSTextField(labelWithString: instruction)
            direction.font = .systemFont(ofSize: 12)
            direction.frame = NSRect(x: label.frame.maxX + 10, y: 126, width: width - label.frame.maxX - 10, height: 17)
            panel.addSubview(direction)
            let scroll = NSScrollView(frame: NSRect(x: 0, y: 40, width: width, height: 80))
            scroll.borderType = .bezelBorder
            scroll.hasVerticalScroller = true
            let entry = ConfirmationTextView(phrase: language.phrase, frame: NSRect(origin: .zero, size: scroll.contentSize))
            entry.setAccessibilityLabel(label.stringValue)
            entry.setAccessibilityHelp(instruction)
            entry.isVerticallyResizable = true
            entry.autoresizingMask = [.width]
            entry.textContainer?.widthTracksTextView = true
            scroll.documentView = entry
            panel.addSubview(scroll)
            let status = NSTextField(wrappingLabelWithString: "")
            status.frame = NSRect(x: 0, y: 0, width: width, height: 34)
            status.textColor = .secondaryLabelColor
            panel.addSubview(status)
            entry.onFeedback = { feedback in
                confirm.isEnabled = feedback == .matched
                status.textColor = .secondaryLabelColor
                switch feedback {
                case .incomplete: status.stringValue = ""
                case .matched:
                    status.textColor = .systemGreen
                    status.stringValue = japanese ? "確認文が一致しました。" : "The text matches."
                case .rejected:
                    status.textColor = .systemRed
                    status.stringValue = japanese ? "入力を受け付けられませんでした。手入力してください。" : "Input rejected. Please type by hand."
                case let .mismatch(index, expected):
                    status.textColor = .systemRed
                    if let expected {
                        status.stringValue = japanese ? "\(index)文字目が違います。お手本は「\(expected)」です。" : "Check character \(index). Expected “\(expected)”."
                    } else {
                        status.stringValue = japanese ? "\(index)文字目以降の余分な文字を削除してください。" : "Remove the extra text starting at character \(index)."
                    }
                }
            }
            alert.accessoryView = panel
            alert.window.initialFirstResponder = entry
            NSApp.activate(ignoringOtherApps: true)
            switch alert.runModal() {
            case .alertFirstButtonReturn: return confirm.isEnabled && entry.matches
            case .alertThirdButtonReturn: language = japanese ? .english : .japanese
            default: return false
            }
        }
    }
}
