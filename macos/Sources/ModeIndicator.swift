// SPDX-License-Identifier: GPL-2.0-or-later

import AppKit

/// Shows briefly which mode the shortcut switched to.
final class ModeIndicator {
    static let shared = ModeIndicator()

    private let size = NSSize(width: 36, height: 28)
    private var hideTimer: Timer?

    private lazy var label: NSTextField = {
        let label = NSTextField(labelWithString: "")
        label.font = .systemFont(ofSize: 15, weight: .semibold)
        label.alignment = .center
        label.frame = NSRect(x: 0, y: 4, width: size.width, height: 20)
        return label
    }()

    private lazy var panel: NSPanel = {
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = background
        return panel
    }()

    private lazy var background: NSView = {
        let frame = NSRect(origin: .zero, size: size)
        if #available(macOS 26.0, *) {
            let content = NSView(frame: frame)
            content.addSubview(label)
            let glass = NSGlassEffectView(frame: frame)
            glass.cornerRadius = 9
            glass.contentView = content
            return glass
        }
        let background = NSVisualEffectView(frame: frame)
        background.material = .hudWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 7
        background.addSubview(label)
        return background
    }()

    func show(vietnamese: Bool, near caret: NSRect) {
        label.stringValue = vietnamese ? "VI" : "EN"
        // Some applications don't report the caret.
        let anchor = caret == .zero ? NSRect(origin: NSEvent.mouseLocation, size: .zero) : caret
        panel.setFrameOrigin(NSPoint(x: anchor.minX, y: anchor.minY - size.height - 6))
        panel.orderFrontRegardless()
        hideTimer?.invalidate()
        hideTimer = .scheduledTimer(withTimeInterval: 0.8, repeats: false) { [panel] _ in
            panel.orderOut(nil)
        }
    }
}
