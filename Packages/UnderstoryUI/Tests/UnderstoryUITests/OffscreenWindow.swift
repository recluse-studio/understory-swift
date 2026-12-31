// Opens real views in a window nobody sees, and works them by accessibility or by keyboard.
import AppKit
import SwiftUI
import Testing

@MainActor
final class OffscreenWindow {
    private let window: KeyWindow
    private let host: NSHostingView<AnyView>

    init(_ view: some View, size: CGSize = CGSize(width: 1100, height: 800)) {
        _ = NSApplication.shared
        NSApplication.shared.setActivationPolicy(.prohibited)
        window = KeyWindow(
            contentRect: NSRect(origin: CGPoint(x: -20_000, y: -20_000), size: size), styleMask: [.titled],
            backing: .buffered,
            defer: false)
        window.isReleasedWhenClosed = false
        host = NSHostingView(rootView: AnyView(view.environment(\.accessibilityEnabled, true)))
        host.sizingOptions = []
        window.contentView = host
        window.orderBack(nil)
        host.layoutSubtreeIfNeeded()
    }

    func close() {
        window.contentView = nil
        window.close()
    }

    // MARK: Looking

    struct Element {
        let object: NSObject
        let role: String
        let name: String
        let value: String
    }

    var elements: [Element] {
        host.layoutSubtreeIfNeeded()
        var found: [Element] = []
        var seen: Set<ObjectIdentifier> = []
        func visit(_ object: NSObject) {
            guard seen.insert(ObjectIdentifier(object)).inserted else { return }
            let element = Self.read(object)
            if !element.role.isEmpty { found.append(element) }
            for child in Self.children(object) { visit(child) }
        }
        visit(host)
        // SwiftUI names what is inside a scrolling area only when asked what is at a point.
        for area in found.compactMap({ $0.object as? NSScrollView }) {
            let frame = area.convert(area.bounds, to: host)
            for y in stride(from: frame.minY + 6, to: frame.maxY, by: 14) {
                for x in stride(from: frame.minX + 40, to: frame.maxX, by: 90) {
                    if let object = hit(CGPoint(x: x, y: y), in: area), object !== host { visit(object) }
                }
            }
        }
        return found
    }

    /// A picture of the window, for looking into a failure.
    func picture() -> Data? {
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return nil }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        return bitmap.representation(using: .png, properties: [:])
    }

    /// What is drawn at a point, from the top left. A pane of a split view answers only for itself.
    private func hit(_ point: CGPoint, in area: NSView) -> NSObject? {
        let place = window.convertPoint(toScreen: host.convert(point, to: nil))
        var view: NSView? = area
        while let asked = view {
            if let object = asked.accessibilityHitTest(place) as? NSObject, !(object is NSView) { return object }
            view = asked.superview
        }
        return nil
    }

    func shows(_ text: String) -> Bool { elements.contains { $0.name.contains(text) || $0.value.contains(text) } }

    func wait(_ what: String, until isTrue: () -> Bool) async throws {
        for _ in 0..<200 {
            if isTrue() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        Issue.record(
            "Never happened: \(what). On screen: \(elements.map { "\($0.role) \($0.name)|\($0.value.prefix(40))" })")
        throw CocoaError(.userCancelled)
    }

    // MARK: Buttons

    func press(_ name: String) async throws {
        try await wait("a button called \(name)") { button(name) != nil }
        guard let button = button(name) else { return }
        _ = button.object.perform(NSSelectorFromString("accessibilityPerformPress"))
        try await Task.sleep(for: .milliseconds(30))
    }

    private func button(_ name: String) -> Element? {
        elements.first {
            $0.name == name && ["AXButton", "AXMenuButton", "AXPopUpButton"].contains($0.role)
                && Self.isEnabled($0.object)
        }
    }

    /// Puts words in a field by its name, as dictation or a paste would.
    func write(_ words: String, in field: String) async throws {
        try await focus(field)
        editor?.insertText(words, replacementRange: NSRange(location: NSNotFound, length: 0))
        try await Task.sleep(for: .milliseconds(30))
    }

    func focus(_ field: String) async throws {
        let isField = { (element: Element) in
            element.name.hasPrefix(field) && ["AXTextField", "AXTextArea"].contains(element.role)
        }
        try await wait("a field called \(field)") { elements.contains(where: isField) }
        window.makeFirstResponder((elements.first(where: isField)?.object as? NSCell)?.controlView)
        try await wait("\(field) to take typing") { editor != nil }
    }

    // MARK: Keyboard

    private var editor: NSTextView? { window.firstResponder as? NSTextView }

    func type(_ words: String) async throws {
        try await wait("a field to type in") { editor != nil }
        for letter in words { try await key(String(letter)) }
    }

    func key(_ letters: String, code: UInt16 = 0, _ modifiers: NSEvent.ModifierFlags = []) async throws {
        for kind in [NSEvent.EventType.keyDown, .keyUp] {
            guard
                let event = NSEvent.keyEvent(
                    with: kind, location: .zero, modifierFlags: modifiers,
                    timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, characters: letters,
                    charactersIgnoringModifiers: letters, isARepeat: false, keyCode: code)
            else { continue }
            if kind == .keyDown, modifiers.contains(.command), window.performKeyEquivalent(with: event) { break }
            window.sendEvent(event)
        }
        try await Task.sleep(for: .milliseconds(4))
    }

    func pressReturn() async throws { try await key("\r", code: 36) }

    // MARK: Accessibility

    private static func read(_ object: NSObject) -> Element {
        func text(_ key: String) -> String {
            object.responds(to: NSSelectorFromString(key)) ? Self.words(object.value(forKey: key)) : ""
        }
        let name =
            ["accessibilityLabel", "accessibilityTitle", "accessibilityPlaceholderValue"].map(text).first {
                !$0.isEmpty
            } ?? ""
        return Element(object: object, role: text("accessibilityRole"), name: name, value: text("accessibilityValue"))
    }

    private static func words(_ value: Any?) -> String {
        value as? String ?? (value as? NSAttributedString)?.string ?? ""
    }

    private static func isEnabled(_ object: NSObject) -> Bool {
        let selector = NSSelectorFromString("isAccessibilityEnabled")
        return !object.responds(to: selector) || object.value(forKey: "accessibilityEnabled") as? Bool ?? true
    }

    private static func children(_ object: NSObject) -> [NSObject] {
        let area = (object as? NSScrollView)?.documentView
        let selector = NSSelectorFromString("accessibilityChildren")
        let named =
            object.responds(to: selector) ? object.value(forKey: "accessibilityChildren") as? [NSObject] ?? [] : []
        return named + [area].compactMap(\.self)
    }
}

/// Believes it is in front, so typing and focus work without taking them from anyone.
private final class KeyWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
}
