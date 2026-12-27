import AppKit

@MainActor
func label(_ text: String, _ size: CGFloat? = nil, weight: NSFont.Weight = .regular, secondary: Bool = false)
    -> NSTextField
{
    let field = NSTextField(labelWithString: text)
    field.font = .systemFont(ofSize: size ?? Hero.current.body.font, weight: weight)
    field.textColor = NSColor(hero: secondary ? Hero.current.muted : Hero.current.foreground)
    field.lineBreakMode = .byTruncatingTail
    field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    return field
}

@MainActor
func wrapping(_ text: String, style: Hero.Paint? = nil, weight: NSFont.Weight = .regular) -> NSTextField {
    let field = NSTextField(wrappingLabelWithString: text)
    let paint = style ?? Hero.current.caption
    field.font = .systemFont(ofSize: paint.font, weight: weight)
    field.textColor = NSColor(hero: paint.text)
    field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    field.setContentCompressionResistancePriority(.required, for: .vertical)
    return field
}

@MainActor
func settingRow(_ title: String, _ detail: String, control: NSView) -> NSView {
    var lines: [NSView] = [label(title, weight: .medium)]
    if !detail.isEmpty { lines.append(wrapping(detail)) }
    let info = column(lines, gap: 5)
    info.setContentHuggingPriority(.defaultLow, for: .horizontal)
    control.setContentHuggingPriority(.required, for: .horizontal)
    let row = stack([info, control], horizontal: true, gap: 16)
    row.distribution = .fill
    return row
}

@MainActor
func stack(_ views: [NSView], horizontal: Bool = false, gap: CGFloat = 12) -> NSStackView {
    let box = NSStackView(views: views)
    box.orientation = horizontal ? .horizontal : .vertical
    box.spacing = gap
    box.alignment = horizontal ? .centerY : .leading
    box.detachesHiddenViews = true
    if horizontal {
        for view in views where type(of: view) == NSView.self {
            view.setContentHuggingPriority(.init(1), for: .horizontal)
            view.setContentCompressionResistancePriority(.init(1), for: .horizontal)
        }
    }
    return box
}

@MainActor
func column(_ rows: [NSView], gap: CGFloat = 16) -> NSStackView {
    let group = stack(rows, gap: gap)
    for row in rows { row.widthAnchor.constraint(equalTo: group.widthAnchor).isActive = true }
    return group
}

@MainActor
func searchBox(_ field: NSSearchField, placeholder: String) -> NSView {
    let paint = Hero.current.search
    field.placeholderString = placeholder
    field.setAccessibilityLabel(placeholder)
    field.sendsWholeSearchString = true
    field.isBordered = false
    field.drawsBackground = false
    field.font = .systemFont(ofSize: paint.font)
    field.textColor = NSColor(hero: Hero.current.foreground)
    field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    (field.cell as? NSSearchFieldCell)?.searchButtonCell?.image = Hero.icon("search", ink: paint.text, size: 16)
    let frame = heroCard(field, style: paint, inset: 7)
    let width = frame.widthAnchor.constraint(equalToConstant: 320)
    width.priority = .defaultHigh
    width.isActive = true
    frame.widthAnchor.constraint(greaterThanOrEqualToConstant: 140).isActive = true
    frame.heightAnchor.constraint(equalToConstant: paint.height).isActive = true
    return frame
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
    private let paint: Hero.Paint
    private let leading: Bool
    private var hovered = false
    private var tracking: NSTrackingArea?

    init(
        _ text: String, symbol: String? = nil, primary: Bool = false, style: Hero.Paint? = nil,
        leading: Bool = false, action: @escaping () -> Void
    ) {
        handler = action
        self.leading = leading
        paint = style ?? (primary ? Hero.current.primary : Hero.current.button)
        super.init(frame: .zero)
        title = text
        target = self
        self.action = #selector(invoke)
        setButtonType(.momentaryPushIn)
        isBordered = false
        focusRingType = .exterior
        font = .systemFont(ofSize: paint.font, weight: .medium)
        if let symbol {
            image = Hero.icon(symbol, ink: paint.text, size: leading ? 19 : 16)
            imagePosition = .imageLeading
        }
        setContentCompressionResistancePriority(leading ? .defaultLow : .required, for: .horizontal)
    }

    override var intrinsicContentSize: NSSize {
        let width = (title as NSString).size(withAttributes: [.font: font!]).width
        return NSSize(
            width: ceil(width) + 2 * paint.padding + (image.map { $0.size.width + 8 } ?? 0), height: paint.height)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(
            rect: .zero, options: [.activeInKeyWindow, .mouseEnteredAndExited, .inVisibleRect], owner: self,
            userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }
    override func mouseEntered(with event: NSEvent) {
        hovered = true
        needsDisplay = true
    }
    override func mouseExited(with event: NSEvent) {
        hovered = false
        needsDisplay = true
    }
    override func drawFocusRingMask() {
        NSBezierPath(roundedRect: bounds, xRadius: paint.radius, yRadius: paint.radius).fill()
    }
    override func draw(_ dirtyRect: NSRect) {
        let fill = isHighlighted ? paint.pressed : (hovered && isEnabled ? paint.hover : paint.fill)
        let opacity: CGFloat = isEnabled ? 1 : 0.45
        NSColor(hero: fill).setFill()
        drawFocusRingMask()
        let offset = leading ? 14 : max(0, (bounds.width - intrinsicContentSize.width) / 2 + paint.padding)
        var x = offset
        if let image {
            let rect = NSRect(
                x: x, y: bounds.midY - image.size.height / 2, width: image.size.width, height: image.size.height)
            image.draw(
                in: rect, from: .zero, operation: .sourceOver, fraction: opacity, respectFlipped: true, hints: nil)
            x += rect.width + (leading ? 12 : 8)
        }
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byTruncatingTail
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font!, .foregroundColor: NSColor(hero: paint.text).withAlphaComponent(opacity),
            .paragraphStyle: paragraph,
        ]
        let height = (title as NSString).size(withAttributes: attributes).height
        let box = NSRect(
            x: x, y: (bounds.midY - height / 2).rounded(), width: max(0, bounds.width - x - 3), height: ceil(height))
        (title as NSString).draw(in: box, withAttributes: attributes)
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
