import AppKit

extension NSColor {
    static let cherry = NSColor(srgbRed: 220 / 255, green: 31 / 255, blue: 58 / 255, alpha: 1)
}

@MainActor
func label(_ text: String, _ size: CGFloat = 14, weight: NSFont.Weight = .regular, secondary: Bool = false)
    -> NSTextField
{
    let field = NSTextField(labelWithString: text)
    field.font = .systemFont(ofSize: size, weight: weight)
    field.textColor = secondary ? .secondaryLabelColor : .white
    field.lineBreakMode = .byTruncatingTail
    field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    return field
}

@MainActor
func stack(_ views: [NSView], horizontal: Bool = false, gap: CGFloat = 12) -> NSStackView {
    let box = NSStackView(views: views)
    box.orientation = horizontal ? .horizontal : .vertical
    box.spacing = gap
    box.alignment = horizontal ? .centerY : .leading
    box.detachesHiddenViews = true
    return box
}

private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}

@MainActor
func scrolling(_ content: NSView) -> NSScrollView {
    let scroll = NSScrollView()
    let document = FlippedView()
    scroll.drawsBackground = false
    scroll.hasVerticalScroller = true
    scroll.autohidesScrollers = true
    scroll.documentView = document
    document.translatesAutoresizingMaskIntoConstraints = false
    document.fill(with: content, inset: 4)
    document.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor).isActive = true
    return scroll
}

extension NSView {
    func fill(with child: NSView, inset: CGFloat = 0) {
        child.translatesAutoresizingMaskIntoConstraints = false
        addSubview(child)
        NSLayoutConstraint.activate([
            child.leadingAnchor.constraint(equalTo: leadingAnchor, constant: inset),
            child.topAnchor.constraint(equalTo: topAnchor, constant: inset),
            child.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -inset),
            child.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -inset),
        ])
    }

    func center(_ child: NSView) {
        child.translatesAutoresizingMaskIntoConstraints = false
        addSubview(child)
        NSLayoutConstraint.activate([
            child.centerXAnchor.constraint(equalTo: centerXAnchor),
            child.centerYAnchor.constraint(equalTo: centerYAnchor),
            child.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -32),
        ])
    }
}

final class ActionButton: NSButton {
    private let handler: () -> Void

    init(_ text: String, symbol: String? = nil, primary: Bool = false, action: @escaping () -> Void) {
        handler = action
        super.init(frame: .zero)
        title = text
        target = self
        self.action = #selector(invoke)
        setButtonType(.momentaryPushIn)
        bezelStyle = .rounded
        controlSize = .large
        font = .systemFont(ofSize: 13, weight: .medium)
        if primary {
            isBordered = false
            wantsLayer = true
            layer?.cornerRadius = 7
            layer?.backgroundColor = NSColor.cherry.cgColor
            contentTintColor = .white
        }
        if let symbol {
            image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            imagePosition = .imageLeading
        }
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    override var intrinsicContentSize: NSSize {
        let size = super.intrinsicContentSize
        return isBordered ? size : NSSize(width: size.width + 26, height: 30)
    }

    required init?(coder: NSCoder) { nil }
    @objc private func invoke() { handler() }
}

final class Picker: NSPopUpButton {
    private let choose: (Int) -> Void

    init(_ name: String, items: [String], selected: Int = 0, choose: @escaping (Int) -> Void) {
        self.choose = choose
        super.init(frame: .zero, pullsDown: false)
        setAccessibilityLabel(name)
        for title in items { menu?.addItem(withTitle: title, action: nil, keyEquivalent: "") }
        if items.indices.contains(selected) { selectItem(at: selected) }
        target = self
        action = #selector(change)
        controlSize = .large
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        widthAnchor.constraint(lessThanOrEqualToConstant: 320).isActive = true
    }

    required init?(coder: NSCoder) { nil }
    @objc private func change() {
        if indexOfSelectedItem >= 0 { choose(indexOfSelectedItem) }
    }
}

@MainActor
func brand(_ width: CGFloat) -> NSImageView {
    let view = NSImageView()
    view.image = NSImage(named: "logo")
    view.imageScaling = .scaleProportionallyUpOrDown
    view.widthAnchor.constraint(equalToConstant: width).isActive = true
    view.heightAnchor.constraint(equalToConstant: (width * 148 / 822).rounded()).isActive = true
    view.setAccessibilityLabel("Bloodio")
    return view
}

@MainActor
func alert(_ window: NSWindow, title: String, detail: String) {
    let box = NSAlert()
    box.messageText = title
    box.informativeText = detail
    box.beginSheetModal(for: window)
}
