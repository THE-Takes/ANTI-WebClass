import AppKit

@MainActor
final class ConfirmationTextView: NSTextView {
    var onFeedback: ((ConfirmationInput.Feedback) -> Void)?
    private var input = ConfirmationInput(phrase: "")
    private var accepted = ""
    private var editingComposition = false
    private var keyDownInProgress = false
    private var lastKey: TimeInterval?
    private var pendingEdit = false

    convenience init(phrase: String, frame: NSRect) {
        self.init(frame: frame)
        input = ConfirmationInput(phrase: phrase)
        isRichText = false
        allowsUndo = false
        isAutomaticTextReplacementEnabled = false
        isAutomaticSpellingCorrectionEnabled = false
        isContinuousSpellCheckingEnabled = false
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextCompletionEnabled = false
        textContainerInset = NSSize(width: 6, height: 6)
        font = .systemFont(ofSize: 14)
        unregisterDraggedTypes()
    }

    var matches: Bool {
        !hasMarkedText() && string == accepted && input.compare(accepted) == .matched
    }

    private func reject() {
        pendingEdit = false
        if string != accepted { string = accepted }
        onFeedback?(matches ? .matched : .rejected)
    }

    override func paste(_ sender: Any?) { reject() }
    override func pasteAsPlainText(_ sender: Any?) { reject() }
    override func pasteAsRichText(_ sender: Any?) { reject() }
    override func readSelection(from pboard: NSPasteboard, type: NSPasteboard.PasteboardType) -> Bool {
        reject()
        return false
    }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        reject()
        return false
    }

    override func keyDown(with event: NSEvent) {
        if let source = event.cgEvent,
           source.getIntegerValueField(.eventSourceStateID) == Int64(CGEventSourceStateID.privateState.rawValue),
           source.getIntegerValueField(.eventSourceUnixProcessID) > 0 {
            reject()
            return
        }
        keyDownInProgress = !event.isARepeat
        if keyDownInProgress { lastKey = ProcessInfo.processInfo.systemUptime }
        defer { keyDownInProgress = false }
        super.keyDown(with: event)
    }

    // AppKit may commit an entire Japanese conversion at once, after keyDown returns.
    override func setMarkedText(_ text: Any, selectedRange: NSRange, replacementRange: NSRange) {
        guard hasMarkedText() || lastKey.map({ ProcessInfo.processInfo.systemUptime - $0 < 1 }) == true else {
            reject()
            return
        }
        editingComposition = true
        defer { editingComposition = false }
        super.setMarkedText(text, selectedRange: selectedRange, replacementRange: replacementRange)
        refresh()
    }

    override func insertText(_ text: Any, replacementRange: NSRange) {
        editingComposition = hasMarkedText()
        defer { editingComposition = false }
        super.insertText(text, replacementRange: replacementRange)
    }

    override func unmarkText() {
        super.unmarkText()
        refresh()
    }

    override func shouldChangeText(in affectedCharRange: NSRange, replacementString: String?) -> Bool {
        guard let replacementString, string == accepted else { reject(); return false }
        guard input.permits(replacementString, composing: editingComposition || hasMarkedText(),
                            keyboard: keyDownInProgress, time: ProcessInfo.processInfo.systemUptime) else {
            reject()
            return false
        }
        pendingEdit = super.shouldChangeText(in: affectedCharRange, replacementString: replacementString)
        return pendingEdit
    }

    override func didChangeText() {
        guard pendingEdit else { reject(); return }
        pendingEdit = false
        super.didChangeText()
        accepted = string
        refresh()
    }

    private func refresh() {
        onFeedback?(hasMarkedText() ? .incomplete : input.compare(accepted))
    }
}
