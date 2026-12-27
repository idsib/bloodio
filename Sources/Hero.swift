import AppKit

// Blood resolves component geometry and colors. AppKit owns focus, input and accessibility.
struct Hero: Decodable {
    struct Paint: Decodable {
        let fill, hover, pressed, text, border: UInt32
        let stroke, radius, font, padding, width, height: CGFloat
    }

    let background, surface, foreground, muted, accent, divider: UInt32
    let button, primary, ghost, remove, selected, tab, card, search, heading, section: Paint
    let title, body, caption: Paint
    let chip, chipText, key, keyText, on, off, thumb, track, progress: Paint

    static let dark: Hero = resolve("dark")
    static let light: Hero = resolve("light")
    @MainActor static var current = dark
    @MainActor private static var icons = [String: NSImage]()

    private static func resolve(_ name: String) -> Hero {
        guard let theme: Hero = Engine.decode(Data(name.utf8), using: bloodio_hero) else {
            preconditionFailure("BloodHeroUI component declarations did not match the host")
        }
        return theme
    }

    @MainActor static func icon(_ name: String, ink: UInt32, size: CGFloat = 18) -> NSImage? {
        let key = "\(name):\(ink):\(size)"
        if let image = icons[key] { return image }
        guard let svg: String = Engine.decode(Data(name.utf8), using: bloodio_hero) else { return nil }
        let data = svg.replacingOccurrences(of: "currentColor", with: String(format: "#%06X", ink >> 8))
        guard let image = NSImage(data: Data(data.utf8)) else { return nil }
        image.size = NSSize(width: size, height: size)
        icons[key] = image
        return image
    }
}

extension NSColor {
    convenience init(hero rgba: UInt32) {
        self.init(
            srgbRed: CGFloat(rgba >> 24) / 255, green: CGFloat(rgba >> 16 & 255) / 255,
            blue: CGFloat(rgba >> 8 & 255) / 255, alpha: CGFloat(rgba & 255) / 255)
    }
}

@MainActor
func heading(_ text: String, section: Bool = false) -> NSTextField {
    let paint = section ? Hero.current.section : Hero.current.heading
    let field = label(text, paint.font, weight: .semibold)
    field.setAccessibilityRole(NSAccessibility.Role(rawValue: "AXHeading"))
    return field
}

@MainActor
func heroCard(_ content: NSView, style: Hero.Paint? = nil, inset: CGFloat? = nil) -> NSView {
    let p = style ?? Hero.current.card
    let view = NSView()
    view.wantsLayer = true
    view.layer?.cornerRadius = p.radius
    view.layer?.backgroundColor = NSColor(hero: p.fill).cgColor
    view.layer?.borderColor = NSColor(hero: p.border).cgColor
    view.layer?.borderWidth = p.stroke
    view.fill(with: content, inset: inset ?? p.padding)
    return view
}

@MainActor
func chip(_ text: String, key: Bool = false) -> NSView {
    let box = key ? Hero.current.key : Hero.current.chip
    let paint = key ? Hero.current.keyText : Hero.current.chipText
    let field = label(text, paint.font, weight: .medium)
    field.textColor = NSColor(hero: paint.text)
    let view = NSView()
    view.wantsLayer = true
    view.layer?.cornerRadius = key ? box.radius : box.height / 2
    view.layer?.backgroundColor = NSColor(hero: box.fill).cgColor
    field.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(field)
    NSLayoutConstraint.activate([
        field.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        field.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: box.padding),
        field.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -box.padding),
        view.heightAnchor.constraint(equalToConstant: box.height),
    ])
    return view
}

final class HeroSwitch: NSButton {
    private let change: (Bool) -> Void

    init(_ name: String, on: Bool, change: @escaping (Bool) -> Void) {
        self.change = change
        super.init(frame: .zero)
        setButtonType(.switch)
        state = on ? .on : .off
        title = name
        setAccessibilityLabel(name)
        isBordered = false
        target = self
        action = #selector(toggle)
        setContentHuggingPriority(.required, for: .horizontal)
        setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    required init?(coder: NSCoder) { nil }
    @objc private func toggle() { change(state == .on) }
    override var intrinsicContentSize: NSSize {
        NSSize(width: Hero.current.on.width, height: Hero.current.on.height)
    }
    override func draw(_ dirtyRect: NSRect) {
        let theme = Hero.current
        if !isEnabled { NSGraphicsContext.current?.cgContext.setAlpha(0.45) }
        let track = state == .on ? theme.on : theme.off
        let path = NSBezierPath(roundedRect: bounds, xRadius: track.radius, yRadius: track.radius)
        NSColor(hero: track.fill).setFill()
        path.fill()
        if track.stroke > 0 {
            NSColor(hero: track.border).setStroke()
            path.lineWidth = track.stroke
            path.stroke()
        }
        let thumb = theme.thumb
        let inset = (bounds.height - thumb.height) / 2
        let x = state == .on ? bounds.width - thumb.width - inset : inset
        let rect = NSRect(x: x, y: inset, width: thumb.width, height: thumb.height)
        NSColor(hero: thumb.fill).withAlphaComponent(isHighlighted ? 0.8 : 1).setFill()
        NSBezierPath(roundedRect: rect, xRadius: inset * 2, yRadius: inset * 2).fill()
    }
}
