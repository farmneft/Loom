import AppKit
import LoomCore

public protocol LoomDocumentTextInput: AnyObject {
    var selection: NSRange { get }
    var markedRange: NSRange { get }
    var markedAttributes: [NSAttributedString.Key] { get }
    var undoManager: UndoManager? { get }
    var accessibility: LoomEditorAccessibility { get }
    func insert(_ text: String, replacing range: NSRange)
    func mark(_ text: String, selecting selection: NSRange, replacing range: NSRange)
    func unmark()
    func substring(in proposedRange: NSRange) -> (text: NSAttributedString, range: NSRange)?
    func rect(for proposedRange: NSRange) -> (rect: NSRect, range: NSRange)?
    func index(at point: NSPoint) -> Int
    func setAccessibilityLabel(_ label: String?)
    func accessibilitySelect(_ range: NSRange)
    func accessibilityRange(at point: NSPoint) -> NSRange
    func accessibilityRect(for range: NSRange) -> NSRect
    func handleKey(_ event: NSEvent) -> Bool
    func allowsCommand(_ action: Selector) -> Bool?
    func validateItem(_ item: NSValidatedUserInterfaceItem) -> Bool?
    var draggedTypes: [NSPasteboard.PasteboardType] { get }
    func dragOperation(_ info: NSDraggingInfo, at point: NSPoint) -> NSDragOperation?
    func performDrop(_ info: NSDraggingInfo, at point: NSPoint) -> Bool?
    func endDrag()
    func acceptsService(sendType: NSPasteboard.PasteboardType?, returnType: NSPasteboard.PasteboardType?) -> Bool
    func writeSelection(to pasteboard: NSPasteboard, types: [NSPasteboard.PasteboardType]) -> Bool
    func readSelection(from pasteboard: NSPasteboard) -> Bool
    func performCommand(_ action: Selector, sender: Any?) -> Bool
    func menu(for event: NSEvent) -> NSMenu?
    func acceptsFirstMouse(_ event: NSEvent?) -> Bool?
}

public extension LoomDocumentTextInput {
    func setAccessibilityLabel(_ label: String?) {}
    var markedAttributes: [NSAttributedString.Key] { [] }
    func handleKey(_ event: NSEvent) -> Bool { false }
    func validateItem(_ item: NSValidatedUserInterfaceItem) -> Bool? { nil }
    var draggedTypes: [NSPasteboard.PasteboardType] { [] }
    func dragOperation(_ info: NSDraggingInfo, at point: NSPoint) -> NSDragOperation? { nil }
    func performDrop(_ info: NSDraggingInfo, at point: NSPoint) -> Bool? { nil }
    func endDrag() {}
    func acceptsService(sendType: NSPasteboard.PasteboardType?, returnType: NSPasteboard.PasteboardType?) -> Bool { false }
    func writeSelection(to pasteboard: NSPasteboard, types: [NSPasteboard.PasteboardType]) -> Bool { false }
    func readSelection(from pasteboard: NSPasteboard) -> Bool { false }
    func menu(for event: NSEvent) -> NSMenu? { nil }
    func acceptsFirstMouse(_ event: NSEvent?) -> Bool? { nil }
}

extension LoomView: NSServicesMenuRequestor {
    public override func validRequestor(forSendType sendType: NSPasteboard.PasteboardType?, returnType: NSPasteboard.PasteboardType?) -> Any? {
        if let documentTextInput, documentTextInput.acceptsService(sendType: sendType, returnType: returnType) { return self }
        return super.validRequestor(forSendType: sendType, returnType: returnType)
    }

    public func writeSelection(to pboard: NSPasteboard, types: [NSPasteboard.PasteboardType]) -> Bool {
        documentTextInput?.writeSelection(to: pboard, types: types) ?? false
    }

    public func readSelection(from pboard: NSPasteboard) -> Bool {
        documentTextInput?.readSelection(from: pboard) ?? false
    }
}

extension LoomView: NSTextInputClient, NSUserInterfaceValidations {
    public override var inputContext: NSTextInputContext? {
        guard documentTextInput != nil else { return nil }
        if let documentInputContext { return documentInputContext }
        let context = NSTextInputContext(client: self)
        documentInputContext = context
        return context
    }

    public override var canBecomeKeyView: Bool {
        documentTextInput == nil ? super.canBecomeKeyView : acceptsFirstResponder
    }

    public override var undoManager: UndoManager? {
        documentTextInput?.undoManager ?? super.undoManager
    }

    public override func menu(for event: NSEvent) -> NSMenu? {
        documentTextInput?.menu(for: event) ?? super.menu(for: event)
    }

    public func insertText(_ string: Any, replacementRange: NSRange) {
        guard let text = Self.inputText(string) else { return }
        documentTextInput?.insert(text, replacing: replacementRange)
    }

    public func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        guard let text = Self.inputText(string) else { return }
        documentTextInput?.mark(text, selecting: selectedRange, replacing: replacementRange)
    }

    private static func inputText(_ raw: Any) -> String? {
        (raw as? String) ?? (raw as? NSAttributedString)?.string
    }

    public func unmarkText() { documentTextInput?.unmark() }
    public func hasMarkedText() -> Bool { markedRange().location != NSNotFound }
    public func markedRange() -> NSRange { documentTextInput?.markedRange ?? NSRange(location: NSNotFound, length: 0) }
    public func selectedRange() -> NSRange { documentTextInput?.selection ?? NSRange(location: NSNotFound, length: 0) }
    public func validAttributesForMarkedText() -> [NSAttributedString.Key] { documentTextInput?.markedAttributes ?? [] }

    public func attributedSubstring(forProposedRange range: NSRange, actualRange: NSRangePointer?) -> NSAttributedString? {
        guard let result = documentTextInput?.substring(in: range) else { return nil }
        actualRange?.pointee = result.range
        return result.text
    }

    public func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect {
        guard let result = documentTextInput?.rect(for: range) else { return .zero }
        actualRange?.pointee = result.range
        return editorScreenRect(result.rect)
    }

    public func characterIndex(for screenPoint: NSPoint) -> Int {
        guard let documentTextInput else { return NSNotFound }
        guard let window else { return documentTextInput.selection.location }
        return documentTextInput.index(at: convert(window.convertPoint(fromScreen: screenPoint), from: nil))
    }

    public override func doCommand(by selector: Selector) {
        if documentTextInput?.performCommand(selector, sender: nil) == true { return }
        super.doCommand(by: selector)
    }

    public override func tryToPerform(_ action: Selector, with object: Any?) -> Bool {
        if documentTextInput?.performCommand(action, sender: object) == true { return true }
        return super.tryToPerform(action, with: object)
    }

    public func validateUserInterfaceItem(_ item: NSValidatedUserInterfaceItem) -> Bool {
        guard let action = item.action else { return false }
        guard let documentTextInput else { return true }
        return LoomDocumentTextInputPolicy.validationResult(documentTextInput.validateItem(item), allows: documentTextInput.allowsCommand(action))
    }

    @objc public func cut(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(cut(_:)), sender: sender) }
    @objc public func paste(_ sender: Any?) { _ = documentTextInput?.performCommand(NSSelectorFromString("paste:"), sender: sender) }
    @objc public func undo(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(undo(_:)), sender: sender) }
    @objc public func redo(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(redo(_:)), sender: sender) }

    static let documentTextInputActions = Set(LoomDocumentTextInputPolicy.requiredActionNames.map(NSSelectorFromString))

    static let documentTextInputOptionalActions = Set(LoomDocumentTextInputPolicy.optionalActionNames.map(NSSelectorFromString))

    @objc(delete:) public func deleteSelection(_ sender: Any?) { _ = documentTextInput?.performCommand(NSSelectorFromString("delete:"), sender: sender) }
    @objc public func pasteAsPlainText(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(pasteAsPlainText(_:)), sender: sender) }
    @objc public func toggleContinuousSpellChecking(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(toggleContinuousSpellChecking(_:)), sender: sender) }
    @objc public func toggleGrammarChecking(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(toggleGrammarChecking(_:)), sender: sender) }
    @objc public func toggleAutomaticSpellingCorrection(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(toggleAutomaticSpellingCorrection(_:)), sender: sender) }
    @objc public func toggleAutomaticQuoteSubstitution(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(toggleAutomaticQuoteSubstitution(_:)), sender: sender) }
    @objc public func toggleAutomaticDashSubstitution(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(toggleAutomaticDashSubstitution(_:)), sender: sender) }
    @objc public func toggleAutomaticTextReplacement(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(toggleAutomaticTextReplacement(_:)), sender: sender) }
    @objc public func checkSpelling(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(checkSpelling(_:)), sender: sender) }
    @objc public func showGuessPanel(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(showGuessPanel(_:)), sender: sender) }
    @objc public func ignoreSpelling(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(ignoreSpelling(_:)), sender: sender) }
    @objc public func changeSpelling(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(changeSpelling(_:)), sender: sender) }
    @objc public func toggleSmartInsertDelete(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(toggleSmartInsertDelete(_:)), sender: sender) }
    @objc public func toggleAutomaticLinkDetection(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(toggleAutomaticLinkDetection(_:)), sender: sender) }
    @objc public func toggleAutomaticDataDetection(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(toggleAutomaticDataDetection(_:)), sender: sender) }
    @objc public func replaceQuotesInSelection(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(replaceQuotesInSelection(_:)), sender: sender) }
    @objc public func replaceDashesInSelection(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(replaceDashesInSelection(_:)), sender: sender) }
    @objc public func replaceTextInSelection(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(replaceTextInSelection(_:)), sender: sender) }
    @objc public func orderFrontSubstitutionsPanel(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(orderFrontSubstitutionsPanel(_:)), sender: sender) }
    @objc public func startSpeaking(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(startSpeaking(_:)), sender: sender) }
    @objc public func stopSpeaking(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(stopSpeaking(_:)), sender: sender) }
    public override func uppercaseWord(_ sender: Any?) {
        if documentTextInput?.performCommand(#selector(uppercaseWord(_:)), sender: sender) == true { return }
        passToNextResponder(#selector(uppercaseWord(_:)), sender: sender)
    }
    public override func lowercaseWord(_ sender: Any?) {
        if documentTextInput?.performCommand(#selector(lowercaseWord(_:)), sender: sender) == true { return }
        passToNextResponder(#selector(lowercaseWord(_:)), sender: sender)
    }
    public override func capitalizeWord(_ sender: Any?) {
        if documentTextInput?.performCommand(#selector(capitalizeWord(_:)), sender: sender) == true { return }
        passToNextResponder(#selector(capitalizeWord(_:)), sender: sender)
    }

    @objc public func toggleBoldface(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(toggleBoldface(_:)), sender: sender) }
    @objc public func toggleItalics(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(toggleItalics(_:)), sender: sender) }
    @objc public func toggleUnderline(_ sender: Any?) { _ = documentTextInput?.performCommand(#selector(toggleUnderline(_:)), sender: sender) }

    private func passToNextResponder(_ action: Selector, sender: Any?) {
        _ = nextResponder?.tryToPerform(action, with: sender)
    }

    public override func selectAll(_ sender: Any?) {
        if documentTextInput?.performCommand(#selector(selectAll(_:)), sender: sender) == true { return }
        passToNextResponder(#selector(selectAll(_:)), sender: sender)
    }

    public override func accessibilityIsIgnored() -> Bool {
        documentTextInput == nil ? super.accessibilityIsIgnored() : false
    }

    public override func accessibilityLabel() -> String? {
        documentTextInput?.accessibility.label ?? super.accessibilityLabel()
    }

    public override func setAccessibilityLabel(_ label: String?) {
        guard let documentTextInput else { super.setAccessibilityLabel(label); return }
        documentTextInput.setAccessibilityLabel(label)
    }

    public override func accessibilityPlaceholderValue() -> String? {
        documentTextInput?.accessibility.placeholder ?? super.accessibilityPlaceholderValue()
    }

    public override func accessibilityValue() -> Any? {
        documentTextInput?.accessibility.value ?? super.accessibilityValue()
    }

    public override func isAccessibilityFocused() -> Bool {
        documentTextInput == nil ? super.isAccessibilityFocused() : window?.firstResponder === self
    }

    public override func setAccessibilityFocused(_ focused: Bool) {
        guard documentTextInput != nil else { super.setAccessibilityFocused(focused); return }
        if focused { window?.makeFirstResponder(self) }
    }

    public override func accessibilityNumberOfCharacters() -> Int {
        documentTextInput?.accessibility.characterCount ?? super.accessibilityNumberOfCharacters()
    }

    public override func accessibilitySelectedTextRange() -> NSRange {
        documentTextInput?.accessibility.selection ?? super.accessibilitySelectedTextRange()
    }

    public override func setAccessibilitySelectedTextRange(_ range: NSRange) {
        guard let documentTextInput else { super.setAccessibilitySelectedTextRange(range); return }
        documentTextInput.accessibilitySelect(range)
    }

    public override func accessibilitySelectedText() -> String? {
        documentTextInput?.accessibility.selectedText ?? super.accessibilitySelectedText()
    }

    public override func accessibilityVisibleCharacterRange() -> NSRange {
        documentTextInput?.accessibility.visibleCharacterRange ?? super.accessibilityVisibleCharacterRange()
    }

    public override func accessibilityInsertionPointLineNumber() -> Int {
        guard let documentTextInput else { return super.accessibilityInsertionPointLineNumber() }
        return accessibilityLine(for: documentTextInput.accessibility.selection.location)
    }

    public override func accessibilityLine(for index: Int) -> Int {
        guard let documentTextInput else { return super.accessibilityLine(for: index) }
        return documentTextInput.accessibility.line(for: index)
    }

    public override func accessibilityRange(forLine line: Int) -> NSRange {
        guard let documentTextInput else { return super.accessibilityRange(forLine: line) }
        return documentTextInput.accessibility.range(forLine: line)
    }

    public override func accessibilityString(for range: NSRange) -> String? {
        guard let documentTextInput else { return super.accessibilityString(for: range) }
        return documentTextInput.accessibility.string(for: range)
    }

    public override func accessibilityAttributedString(for range: NSRange) -> NSAttributedString? {
        guard documentTextInput != nil else { return super.accessibilityAttributedString(for: range) }
        return accessibilityString(for: range).map { NSAttributedString(string: $0) }
    }

    public override func accessibilityRange(for index: Int) -> NSRange {
        guard let documentTextInput else { return super.accessibilityRange(for: index) }
        return documentTextInput.accessibility.characterRange(at: index)
    }

    public override func accessibilityRange(for point: NSPoint) -> NSRange {
        guard let documentTextInput else { return super.accessibilityRange(for: point) }
        guard let window else { return NSRange(location: NSNotFound, length: 0) }
        return documentTextInput.accessibilityRange(at: convert(window.convertPoint(fromScreen: point), from: nil))
    }

    public override func accessibilityFrame(for range: NSRange) -> NSRect {
        guard let documentTextInput else { return super.accessibilityFrame(for: range) }
        guard window != nil else { return .zero }
        return editorScreenRect(documentTextInput.accessibilityRect(for: range))
    }

    private func editorScreenRect(_ rect: NSRect) -> NSRect {
        guard let window else { return rect }
        return window.convertToScreen(convert(rect, to: nil))
    }
}

extension LoomView {
    func observeFocusedField(_ window: NSWindow?) {
        focusedFieldObservation = nil
        guard LoomDocumentEventBindingPolicy.shouldObserveFocusedField(
            hasWindow: window != nil,
            hasFocusedFieldSlot: runtime.document.slot(named: LoomView.focusedFieldSlot) != nil
        ), let window else { return }
        focusedFieldObservation = window.observe(\.firstResponder, options: []) { [weak self] _, _ in
            if Thread.isMainThread { self?.publishFocusedField() } else { DispatchQueue.main.async { self?.publishFocusedField() } }
        }
        publishFocusedField()
    }

    var respondingInputElement: Element? {
        guard let first = window?.firstResponder else { return nil }
        if let field = (first as? LoomKeyFieldResponder)?.field, field.view === self, let e = field.owner { return e }
        let firstView = first as? NSView
        for (id, n) in natives {
            guard let input = n as? LoomNativeTextInput, let e = renderer.controls[id], e.kind == .textField || e.kind.isFieldInput else { continue }
            if input.responder === first || firstView?.isDescendant(of: input.view) == true { return e }
        }
        for (id, field) in fields where field === first || field.currentEditor() === first {
            if let e = renderer.controls[id] { return e }
        }
        return nil
    }
}

extension LoomView: DocumentEventHost {
    public var documentEventTime: Double { CACurrentMediaTime() }

    func removeWindowInputMonitor() {
        if let monitor = windowInputMonitor { NSEvent.removeMonitor(monitor) }
        windowInputMonitor = nil
    }

    func updateWindowInputMonitor() {
        let needed = LoomDocumentEventBindingPolicy.needsWindowInputMonitor(
            hasWindow: window != nil, isAppTrust: runtime.trust == .app,
            hasHandler: runtime.hasHandler(Self.windowInputHandler)
        )
        switch LoomDocumentEventBindingPolicy.monitorTransition(needed: needed, installed: windowInputMonitor != nil) {
        case .keep: return
        case .remove: removeWindowInputMonitor()
        case .install:
            windowInputMonitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel, .leftMouseDown, .rightMouseDown]) { [weak self] event in
                guard let self, let window = self.window, event.window === window, self.runtime.trust == .app else { return event }
                self.reportWindowInput(event, in: window)
                return event
            }
        }
    }

    func reportWindowInput(_ event: NSEvent, in window: NSWindow) {
        let input: DocumentWindowInput
        switch event.type {
        case .scrollWheel:
            input = LoomDocumentEventBindingPolicy.windowInput(
                eventKind: .scroll, dx: Double(event.scrollingDeltaX), dy: Double(event.scrollingDeltaY),
                phase: LoomEventPhase(event.phase), precise: event.hasPreciseScrollingDeltas,
                momentum: !event.momentumPhase.isEmpty
            )
        case .leftMouseDown:
            input = LoomDocumentEventBindingPolicy.windowInput(eventKind: .primaryDown, control: event.modifierFlags.contains(.control))
        default:
            input = LoomDocumentEventBindingPolicy.windowInput(eventKind: .secondaryDown)
        }
        reportWindowInput(input, over: windowInputIsOver(event, in: window))
    }

    private func windowInputIsOver(_ event: NSEvent, in window: NSWindow) -> Bool {
        guard bounds.contains(convert(event.locationInWindow, from: nil)), let content = window.contentView,
              let hit = content.hitTest(content.convert(event.locationInWindow, from: nil)) else { return false }
        return hit.isDescendant(of: self)
    }
}

extension LoomView: LoomGestureHost {
    public var pointerGestureActive: Bool { gestures.isActive }
    package var heldModifiers: LoomModifierFlags { LoomView.input.modifiers }
    package var isInWindow: Bool { window != nil }
    package var tracksPointer: Bool {
        get { renderer.tracking }
        set { renderer.tracking = newValue }
    }

    public func beginDragGesture(at p: CGPoint) {
        gestureMouseDown(p)
    }

    package func dragDidEnd() {
        if LoomDocumentEventBindingPolicy.shouldSettleOffscreenRows(isLiveResizing: isLiveResizing) { settleOffscreenRows() }
    }

    package func monitorPinches(_ handle: @escaping (LoomPinchEvent) -> Bool) -> LoomEventMonitor {
        LoomView.input.monitor([.magnify, .rotate]) { [weak self] event in
            guard let self, let window = self.window, event.eventWindow === window else { return false }
            let kind = LoomDocumentEventBindingPolicy.gestureKind(for: event.eventKind)
            return handle(LoomPinchEvent(kind: kind == .magnify ? .magnify : .rotate, location: self.convert(event.locationInWindow, from: nil),
                                         phase: event.eventPhase, amount: LoomDocumentEventBindingPolicy.gestureAmount(
                                            for: kind, magnification: event.magnification, rotation: event.rotation)))
        }
    }

    func gestureMagnify(_ event: LoomInputEvent, at p: CGPoint) -> Bool {
        gestureMagnify(at: p, phase: event.eventPhase, magnification: event.magnification)
    }

    func gestureRotate(_ event: LoomInputEvent, at p: CGPoint) -> Bool {
        gestureRotate(at: p, phase: event.eventPhase, degrees: CGFloat(event.rotation))
    }

    func gestureScroll(_ event: LoomInputEvent, at p: CGPoint) -> Bool {
        gestureScroll(at: p, phase: event.eventPhase, momentum: event.eventMomentum, dx: event.scrollingDeltaX, dy: event.scrollingDeltaY,
                      timestamp: event.timestamp, precise: event.hasPreciseScrollingDeltas, modifiers: event.eventModifiers, inverted: event.isDirectionInvertedFromDevice)
    }
}

extension LoomView: LoomOpeningPressSource {
    var openingPressWindow: LoomHostWindow? { window }
    var openingPressInput: LoomInputHost { LoomView.input }
}

public extension LoomView {
    static func protectOpeningPress(in window: LoomHostWindow?) {
        LoomOpeningPress.current(in: window)?.protect()
    }

    func routeCapturedPointer(_ event: NSEvent) -> Bool { routeCapturedPointer(event as LoomInputEvent) }
    func capturesGesture(_ event: NSEvent) -> Bool { capturesGesture(event as LoomInputEvent) }
    func deliverCapturedGesture(_ event: NSEvent) { deliverCapturedGesture(event as LoomInputEvent) }
}

@MainActor
final class LoomAllowFilter {
    private var rule = LoomAllowRule()
    private var restoring = false

    var pattern: String {
        get { rule.pattern }
        set { rule.pattern = newValue }
    }

    func willChange(_ textView: NSTextView, _ affectedCharRange: NSRange, _ replacementString: String?) {
        guard !restoring, replacementString != nil, !pattern.isEmpty else { return }
        rule.willChange(textView.string, in: affectedCharRange, marked: textView.hasMarkedText() ? textView.markedRange() : nil)
    }

    func didChange(_ notification: Notification) -> Bool {
        guard !restoring else { return false }
        guard let editor = notification.object as? NSTextView else { return true }
        switch rule.didChange(editor.string, isComposing: editor.hasMarkedText()) {
        case .keep: return true
        case .wait: return false
        case let .restore(text, inserted, selection):
            restoring = true
            defer { restoring = false }
            editor.insertText(text, replacementRange: inserted)
            editor.setSelectedRange(selection)
            return false
        }
    }

    func finishComposition(_ editor: NSText) -> Bool {
        guard let editor = editor as? NSTextView else { return false }
        if editor.hasMarkedText() {
            willChange(editor, editor.markedRange(), "")
            guard rule.isPending else { return false }
            editor.unmarkText()
            editor.inputContext?.discardMarkedText()
        }
        return rule.isPending && didChange(Notification(name: NSText.didChangeNotification, object: editor))
    }
}

private extension NSTextField {
    func joinsLines(_ textView: NSTextView, _ range: NSRange, _ replacement: String?) -> Bool {
        guard cell?.usesSingleLineMode == true, let line = replacement.flatMap(LoomSingleLine.joined) else { return false }
        textView.insertText(line, replacementRange: range)
        return true
    }
}

final class LoomTextInputField: NSTextField, NSTextViewDelegate {
    let filter = LoomAllowFilter()

    func textView(_ textView: NSTextView, shouldChangeTextIn affectedCharRange: NSRange, replacementString: String?) -> Bool {
        if joinsLines(textView, affectedCharRange, replacementString) { return false }
        filter.willChange(textView, affectedCharRange, replacementString)
        return true
    }

    override func textDidChange(_ notification: Notification) {
        if filter.didChange(notification) { super.textDidChange(notification) }
    }

    override func textShouldEndEditing(_ textObject: NSText) -> Bool {
        if filter.finishComposition(textObject) {
            super.textDidChange(Notification(name: NSText.didChangeNotification, object: textObject))
        }
        return super.textShouldEndEditing(textObject)
    }
}

final class LoomSecureTextInputField: NSSecureTextField, NSTextViewDelegate {
    let filter = LoomAllowFilter()

    func textView(_ textView: NSTextView, shouldChangeTextIn affectedCharRange: NSRange, replacementString: String?) -> Bool {
        if joinsLines(textView, affectedCharRange, replacementString) { return false }
        filter.willChange(textView, affectedCharRange, replacementString)
        return true
    }

    override func textDidChange(_ notification: Notification) {
        if filter.didChange(notification) { super.textDidChange(notification) }
    }

    override func textShouldEndEditing(_ textObject: NSText) -> Bool {
        if filter.finishComposition(textObject) {
            super.textDidChange(Notification(name: NSText.didChangeNotification, object: textObject))
        }
        return super.textShouldEndEditing(textObject)
    }
}

extension LoomMultilineField {
    static func lineHeight(_ font: LoomFont) -> CGFloat {
        NSLayoutManager().defaultLineHeight(for: font)
    }

    static func lines(_ text: String, font: LoomFont, width: CGFloat, limit: Int) -> Int {
        guard !text.isEmpty else { return 1 }
        let storage = NSTextStorage(string: text, attributes: [.font: font])
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: max(1, width), height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        manager.ensureLayout(for: container)
        var used = manager.usedRect(for: container).height
        if manager.extraLineFragmentTextContainer != nil { used = max(used, manager.extraLineFragmentRect.maxY) }
        return LoomFieldLines.count(filling: used, lineHeight: lineHeight(font), limit: limit)
    }

    static func configure(_ field: NSTextField, multiline: Bool) {
        field.cell?.usesSingleLineMode = !multiline
        field.cell?.isScrollable = !multiline
        field.cell?.wraps = multiline
        field.lineBreakMode = multiline ? .byWordWrapping : .byClipping
    }

    static func insertsNewline(_ selector: Selector, modifiers: NSEvent.ModifierFlags) -> Bool {
        if selector == #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)) || selector == #selector(NSResponder.insertLineBreak(_:)) { return true }
        return selector == #selector(NSResponder.insertNewline(_:)) && !modifiers.intersection([.shift, .option]).isEmpty
    }
}

extension LoomView {
    func keyFieldResponder(_ e: Element) -> NSResponder? {
        if e.kind == .timePicker, let layer = e.renderObject as? TimePickerLayer {
            layer.view = self
            return layer.responder
        }
        if e.kind == .codeField, let layer = e.renderObject as? CodeFieldLayer {
            layer.view = self
            return layer.responder
        }
        if e.kind == .keyEntry, let layer = e.renderObject as? KeyEntryLayer {
            layer.view = self
            return layer.responder
        }
        return nil
    }

    func keyEntryCursor(at p: CGPoint) -> NSCursor? {
        keyEntry(at: p) != nil ? .iBeam : nil
    }

    func resignKeyFieldFocus() {
        guard let window, let responder = window.firstResponder as? LoomKeyFieldResponder, responder.view === self else { return }
        window.makeFirstResponder(nil)
    }

    func screenRect(_ rect: CGRect, in layer: CALayer) -> CGRect {
        guard let window else { return .zero }
        return window.convertToScreen(convert(content.convert(rect, from: layer), to: nil))
    }
}

class LoomKeyFieldResponder: NSResponder {
    weak var field: LoomKeyFieldLayer?
    var view: LoomView? { field?.view }

    override var nextResponder: NSResponder? {
        get { view }
        set {}
    }

    override var acceptsFirstResponder: Bool { field?.acceptsFocus == true && view?.isPassivePreview != true }

    override func becomeFirstResponder() -> Bool {
        acceptsFirstResponder && field?.becameFocused() == true
    }

    override func resignFirstResponder() -> Bool {
        field?.resignedFocus()
        return true
    }

    override func keyDown(with event: NSEvent) {
        if field?.keyDown(event) != true { super.keyDown(with: event) }
    }
}

extension KeyEntryLayer: LoomKeyFieldLayer {
    func keyDown(_ event: LoomInputEvent) -> Bool {
        switch state.key(event.keyCode, shift: event.eventModifiers.contains(.shift), busy: isBusy) {
        case let .moveFocus(forward): moveFocus(forward: forward)
        case let .send(record): send(record)
        case .interpret:
            if let event = event as? NSEvent { responder.interpretKeyEvents([event]) }
        case .ignored: break
        }
        return true
    }
}

final class LoomKeyEntryResponder: LoomKeyFieldResponder {
    private var entry: KeyEntryLayer? { field as? KeyEntryLayer }

    override func insertText(_ insertString: Any) {
        guard let entry else { return }
        entry.send(entry.state.insert((insertString as? NSAttributedString)?.string ?? (insertString as? String) ?? "", busy: entry.isBusy))
    }

    override func doCommand(by selector: Selector) {
        guard let entry else { return }
        if !entry.perform(entry.state.action(for: NSStringFromSelector(selector), busy: entry.isBusy)) { nextResponder?.doCommand(by: selector) }
    }

    override func selectAll(_ sender: Any?) {
        guard let entry else { return }
        entry.send(entry.state.selectAll(busy: entry.isBusy))
    }

    @objc func copy(_ sender: Any?) {
        guard let selected = entry?.state.entry.selected, !selected.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(selected, forType: .string)
    }

    @objc func cut(_ sender: Any?) {
        guard let entry, let record = entry.state.cut(busy: entry.isBusy) else { return }
        copy(sender)
        entry.send(record)
    }

    @objc func paste(_ sender: Any?) {
        guard let entry else { return }
        entry.send(entry.state.paste(busy: entry.isBusy) { NSPasteboard.general.string(forType: .string) })
    }

    @objc func validateMenuItem(_ item: NSMenuItem) -> Bool {
        guard let entry else { return false }
        return entry.state.validates(item.action.map(NSStringFromSelector), busy: entry.isBusy) { NSPasteboard.general.string(forType: .string) != nil }
    }
}

final class LoomKeyEntryAccessibility: NSAccessibilityElement {
    weak var entry: KeyEntryLayer?

    init(entry: KeyEntryLayer) {
        self.entry = entry
        super.init()
    }

    private var state: LoomKeyEntryState { entry?.state ?? LoomKeyEntryState() }

    func post(_ change: LoomKeyEntryState.Change) {
        if change.text { NSAccessibility.post(element: self, notification: .valueChanged) }
        if change.text || change.selection { NSAccessibility.post(element: self, notification: .selectedTextChanged) }
    }

    override func accessibilityParent() -> Any? { entry?.view }
    override func accessibilityFrame() -> NSRect { entry?.screenFrame ?? .zero }
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .textField }
    override func accessibilityLabel() -> String? { state.accessibilityLabel }
    override func accessibilityValue() -> Any? { state.entry.text }
    override func accessibilityValueDescription() -> String? { state.accessibilityValueDescription }
    override func isAccessibilityEnabled() -> Bool { entry?.state.locked == false }
    override func isAccessibilityFocused() -> Bool { entry?.isFocused ?? false }
    override func accessibilityNumberOfCharacters() -> Int { state.fullRange.length }
    override func accessibilityInsertionPointLineNumber() -> Int { 0 }
    override func accessibilitySelectedTextRange() -> NSRange { state.selectedRange }
    override func accessibilitySelectedText() -> String? { entry?.state.entry.selected }
    override func accessibilityVisibleCharacterRange() -> NSRange { state.fullRange }
    override func accessibilityString(for range: NSRange) -> String? { state.string(in: range) }
    override func accessibilityLine(for index: Int) -> Int { 0 }
    override func accessibilityRange(forLine line: Int) -> NSRange { state.fullRange }

    override func isAccessibilitySelectorAllowed(_ selector: Selector) -> Bool {
        if selector == #selector(setAccessibilityValue(_:)) || selector == #selector(setAccessibilitySelectedTextRange(_:)) { return isAccessibilityEnabled() }
        return super.isAccessibilitySelectorAllowed(selector)
    }

    override func setAccessibilityFocused(_ focused: Bool) {
        guard focused, let entry, !entry.isFocused, entry.responder.acceptsFirstResponder else { return }
        entry.view?.window?.makeFirstResponder(entry.responder)
    }

    override func setAccessibilityValue(_ value: Any?) {
        guard let entry else { return }
        entry.send(entry.state.set((value as? String) ?? (value as? NSAttributedString)?.string ?? "", busy: entry.isBusy))
    }

    override func setAccessibilitySelectedTextRange(_ range: NSRange) {
        guard let entry else { return }
        entry.send(entry.state.select(range, busy: entry.isBusy))
    }

    override func accessibilityPerformConfirm() -> Bool {
        guard let entry, entry.state.accepts(busy: entry.isBusy) else { return false }
        entry.submit()
        return true
    }
}

final class LoomTimePickerAccessibility: NSAccessibilityElement {
    weak var picker: TimePickerLayer?

    init(picker: TimePickerLayer) {
        self.picker = picker
        super.init()
    }

    override func isAccessibilityElement() -> Bool { true }
    override func isAccessibilityEnabled() -> Bool { picker?.isEnabled ?? false }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityLabel() -> String? { picker?.speech.label }
    override func accessibilityValue() -> Any? { picker?.speech.value }
    override func accessibilityChildren() -> [Any]? { picker?.fieldAccessibilityElements }
    override func accessibilityFrame() -> NSRect { picker?.screenFrame ?? .zero }
    override func accessibilityParent() -> Any? { picker?.view }
}

final class LoomTimeFieldElement: NSAccessibilityElement {
    weak var picker: TimePickerLayer?
    let index: Int

    init(picker: TimePickerLayer, index: Int) {
        self.picker = picker
        self.index = index
        super.init()
    }

    func announceFocus() { NSAccessibility.post(element: self, notification: .focusedUIElementChanged) }

    override func accessibilityParent() -> Any? { picker?.accessibilityGroup }
    override func accessibilityRole() -> NSAccessibility.Role? { .incrementor }
    override func isAccessibilityEnabled() -> Bool { picker?.isEnabled == true }
    override func accessibilityLabel() -> String? { picker?.speech.field(index)?.label }
    override func accessibilityValue() -> Any? { picker?.speech.field(index)?.value }
    override func accessibilityFrame() -> NSRect { picker?.fieldFrame(index) ?? .zero }
    override func isAccessibilityFocused() -> Bool { picker?.isFieldFocused(index) ?? false }
    override func setAccessibilityFocused(_ focused: Bool) {
        if focused { picker?.focus(index) }
    }
    override func accessibilityPerformIncrement() -> Bool {
        picker?.adjust(index, up: true) ?? false
    }
    override func accessibilityPerformDecrement() -> Bool {
        picker?.adjust(index, up: false) ?? false
    }
}

final class LoomTimeTextLayer: CALayer {
    private(set) var string = ""
    private(set) var color: CGColor = .black
    private(set) var fill: CGColor?
    var radius: CGFloat = 0
    var inset: CGSize = .zero
    var centered = false
    var font: LoomFont = TimePickerLayer.font

    override init() {
        super.init()
        needsDisplayOnBoundsChange = true
    }

    override init(layer: Any) {
        super.init(layer: layer)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func action(forKey event: String) -> CAAction? { nil }

    func configure(string: String, color: CGColor, fill: CGColor?, scale: CGFloat) {
        guard string != self.string || color != self.color || fill != self.fill || scale != contentsScale else { return }
        self.string = string
        self.color = color
        self.fill = fill
        contentsScale = scale
        setNeedsDisplay()
    }

    private struct Metrics {
        let line: CTLine
        let width: CGFloat
        let size: CGSize
        let baseline: CGFloat
    }

    private var cached: (String, Metrics)?

    private func metrics() -> Metrics {
        if let (s, m) = cached, s == string { return m }
        let font = self.font
        let line = LoomCoreTextBackend.line(string, font: font, fromContext: true)
        let width = LoomTypesetter.lineWidth(line)
        let lineHeight = floor(font.ascender - font.descender)
        let spacing = floor(lineHeight * 0.12)
        let m = Metrics(line: line, width: width, size: CGSize(width: ceil(width), height: ceil(lineHeight + spacing)), baseline: floor(lineHeight - spacing * 2) + LoomTextBaseline.lift(font, lineHeight: lineHeight, spacing: spacing))
        cached = (string, m)
        return m
    }

    func measure() -> CGSize {
        let s = metrics().size
        return CGSize(width: s.width + inset.width, height: s.height + inset.height)
    }

    override func draw(in ctx: CGContext) {
        let m = metrics()
        if !contentsAreFlipped() {
            ctx.translateBy(x: 0, y: bounds.height)
            ctx.scaleBy(x: 1, y: -1)
        }
        if let fill {
            ctx.saveGState()
            ctx.addPath(CGPath(roundedRect: bounds, cornerWidth: radius, cornerHeight: radius, transform: nil))
            ctx.clip()
            ctx.setFillColor(fill)
            ctx.fill(bounds)
            ctx.restoreGState()
        }
        let x = ((bounds.width - m.size.width) / 2).rounded()
        let y = ((bounds.height - m.size.height) / 2).rounded()
        let pen = centered ? (m.size.width - m.width) / 2 : 0
        ctx.setAllowsFontSubpixelPositioning(true)
        ctx.setShouldSubpixelPositionFonts(true)
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)
        ctx.setAllowsFontSmoothing(contentsScale == 1)
        ctx.setShouldSmoothFonts(contentsScale == 1)
        ctx.setFillColor(color)
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        ctx.textPosition = CGPoint(x: x + pen, y: y + m.baseline)
        CTLineDraw(m.line, ctx)
    }
}

final class LoomCodeFieldResponder: LoomKeyFieldResponder {
    @objc func paste(_ sender: Any?) {
        (field as? CodeFieldLayer)?.paste()
    }
}

extension CodeFieldLayer: LoomKeyFieldLayer {
    var cellLayers: [CALayer] { cells.map(\.layer) }

    func keyDown(_ event: LoomInputEvent) -> Bool {
        switch LoomCodeFieldKey(event, locked: locked, busy: isBusy) {
        case let .digit(digit): type(digit)
        case .delete: delete()
        case let .move(right): move(right: right, wrap: true)
        case .submit: invoke()
        case let .leave(forward): view?.moveFocus(from: self, forward: forward)
        case .refuse:
            if let i = focusedCell, i < cells.count { shake(i) }
            NSSound.beep()
        case .ignore: break
        case .pass: return false
        }
        return true
    }

    func paste() {
        guard !locked, !isBusy, let items = NSPasteboard.general.pasteboardItems,
              let digits = LoomCodeEntry.pasted(items.map { $0.string(forType: .string) ?? "" }) else { return }
        insert(digits)
    }
}

final class LoomCodeFieldAccessibility: NSAccessibilityElement {
    weak var field: CodeFieldLayer?

    init(field: CodeFieldLayer) {
        self.field = field
        super.init()
    }

    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityLabel() -> String? {
        guard let label = field?.label, !label.isEmpty else { return nil }
        return label
    }
    override func accessibilityValue() -> Any? { field?.code }
    override func accessibilityChildren() -> [Any]? { field?.accessibilityCells }
    override func accessibilityFrame() -> NSRect { field?.screenFrame ?? .zero }
    override func accessibilityParent() -> Any? { field?.view }
}

final class LoomCodeCellElement: NSAccessibilityElement {
    weak var field: CodeFieldLayer?
    let index: Int

    init(field: CodeFieldLayer, index: Int) {
        self.field = field
        self.index = index
        super.init()
    }

    func announceFocus() { NSAccessibility.post(element: self, notification: .focusedUIElementChanged) }

    override func accessibilityParent() -> Any? { field?.accessibilityGroup }
    override func accessibilityRole() -> NSAccessibility.Role? { .textField }
    override func accessibilityLabel() -> String? {
        field?.cellName(index)
    }
    override func accessibilityValue() -> Any? { field?.cellValue(index) }
    override func accessibilityFrame() -> NSRect { field?.screenFrame(index) ?? .zero }
    override func isAccessibilityFocused() -> Bool { field?.isCellFocused(index) ?? false }
    override func setAccessibilityFocused(_ focused: Bool) {
        if focused { field?.focus(index) }
    }
}
