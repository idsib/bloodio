import AppKit
import ImageIO

enum Artwork {
    private static let cache: NSCache<NSURL, CGImage> = {
        let value = NSCache<NSURL, CGImage>()
        value.totalCostLimit = 24 * 1024 * 1024
        value.countLimit = 100
        return value
    }()

    static func clear() { cache.removeAllObjects() }

    static func image(_ address: String) async -> CGImage? {
        guard let url = Address.publicURL(address) else { return nil }
        if let value = cache.object(forKey: url as NSURL) { return value }
        guard let data = try? await Client.shared.fetch(url, limit: 5_242_880), !Task.isCancelled,
            let source = CGImageSourceCreateWithData(data as CFData, nil),
            let meta = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
            let w = meta[kCGImagePropertyPixelWidth] as? Int, let h = meta[kCGImagePropertyPixelHeight] as? Int,
            (1...12000).contains(w), (1...12000).contains(h), w * h <= 36_000_000
        else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: 480,
        ]
        guard let result = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
            !Task.isCancelled
        else { return nil }
        cache.setObject(result, forKey: url as NSURL, cost: result.bytesPerRow * result.height)
        return result
    }
}

final class Poster: NSView {
    private var request: Task<Void, Never>?
    private var address: String?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor(hero: Hero.current.button.fill).cgColor
        layer?.borderColor = NSColor(hero: Hero.current.divider).cgColor
        layer?.borderWidth = 0.6
        layer?.cornerRadius = Hero.current.card.radius / 2
        layer?.masksToBounds = true
        layer?.contentsGravity = .resizeAspectFill
    }
    required init?(coder: NSCoder) { nil }

    func show(_ raw: String?) {
        guard raw != address else { return }
        address = raw
        request?.cancel()
        layer?.contents = nil
        guard let raw else { return }
        request = Task { [weak self] in
            let image = await Artwork.image(raw)
            guard !Task.isCancelled, let self else { return }
            guard let image else {
                self.address = nil
                return
            }
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                let fade = CATransition()
                fade.duration = 0.15
                fade.type = .fade
                self.layer?.add(fade, forKey: "poster")
            }
            self.layer?.contents = image
        }
    }

    deinit { request?.cancel() }
}

private final class PosterItem: NSCollectionViewItem {
    static let id = NSUserInterfaceItemIdentifier("Poster")
    let poster = Poster(frame: .zero)
    let titleLabel = label("", 14, weight: .medium)
    let subtitle = label("", 12, secondary: true)
    let progress = NSView()
    let filled = NSView()
    private var progressWidth: NSLayoutConstraint?
    private let placeholder = NSImageView()

    override func loadView() {
        view = NSView()
        let column = stack([poster, titleLabel, subtitle], gap: 4)
        column.setCustomSpacing(10, after: poster)
        view.fill(with: column)
        poster.widthAnchor.constraint(equalTo: column.widthAnchor).isActive = true
        titleLabel.widthAnchor.constraint(equalTo: column.widthAnchor).isActive = true
        subtitle.widthAnchor.constraint(equalTo: column.widthAnchor).isActive = true
        placeholder.image = Hero.icon("film", ink: Hero.current.muted, size: 32)
        placeholder.setAccessibilityElement(false)
        poster.center(placeholder)
        progress.wantsLayer = true
        filled.wantsLayer = true
        progress.layer?.backgroundColor = NSColor(hero: Hero.current.track.fill).cgColor
        filled.layer?.backgroundColor = NSColor(hero: Hero.current.progress.fill).cgColor
        progress.translatesAutoresizingMaskIntoConstraints = false
        filled.translatesAutoresizingMaskIntoConstraints = false
        poster.addSubview(progress)
        progress.addSubview(filled)
        NSLayoutConstraint.activate([
            progress.leadingAnchor.constraint(equalTo: poster.leadingAnchor),
            progress.trailingAnchor.constraint(equalTo: poster.trailingAnchor),
            progress.bottomAnchor.constraint(equalTo: poster.bottomAnchor),
            progress.heightAnchor.constraint(equalToConstant: Hero.current.track.height),
            filled.leadingAnchor.constraint(equalTo: progress.leadingAnchor),
            filled.topAnchor.constraint(equalTo: progress.topAnchor),
            filled.bottomAnchor.constraint(equalTo: progress.bottomAnchor),
        ])
    }

    func apply(_ media: Media, fraction: Double) {
        titleLabel.stringValue = media.name
        subtitle.stringValue =
            fraction > 0 ? "\(Int(fraction * 100))% watched" : media.releaseInfo ?? media.type.capitalized
        progressWidth?.isActive = false
        progress.isHidden = fraction <= 0
        progressWidth = filled.widthAnchor.constraint(equalTo: progress.widthAnchor, multiplier: fraction)
        progressWidth?.isActive = true
        placeholder.isHidden = media.poster != nil
        poster.show(media.poster)
        view.setAccessibilityLabel("\(media.name), \(subtitle.stringValue)")
        view.toolTip = media.name
    }

    override var isSelected: Bool {
        didSet {
            poster.layer?.borderWidth = isSelected ? 3 : 0.6
            poster.layer?.borderColor = NSColor(hero: isSelected ? Hero.current.accent : Hero.current.divider).cgColor
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        poster.show(nil)
    }
}

private final class Cards: NSCollectionView {
    var open: ((Int) -> Void)?

    override func keyDown(with event: NSEvent) {
        if [36, 76, 49].contains(event.keyCode), let index = selectionIndexPaths.first?.item {
            open?(index)
        } else {
            super.keyDown(with: event)
        }
    }
}

final class PosterGrid: NSScrollView, NSCollectionViewDataSource, NSCollectionViewDelegateFlowLayout {
    private let cards = Cards()
    private let flow = NSCollectionViewFlowLayout()
    private var items: [Media] = []
    private var lastWidth: CGFloat = 0
    var open: ((Media) -> Void)?
    var fractions = [String: Double]()
    var compact = false
    var horizontal = false {
        didSet {
            flow.scrollDirection = horizontal ? .horizontal : .vertical
            hasVerticalScroller = !horizontal
            hasHorizontalScroller = horizontal
            flow.sectionInset.bottom = horizontal ? 0 : 20
            flow.minimumLineSpacing = horizontal ? 16 : 24
        }
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        drawsBackground = false
        hasVerticalScroller = true
        autohidesScrollers = true
        flow.minimumInteritemSpacing = 18
        flow.minimumLineSpacing = 24
        flow.sectionInset = NSEdgeInsets(top: 0, left: 0, bottom: 20, right: 0)
        cards.collectionViewLayout = flow
        cards.backgroundColors = [.clear]
        cards.isSelectable = true
        cards.allowsMultipleSelection = false
        cards.register(PosterItem.self, forItemWithIdentifier: PosterItem.id)
        cards.dataSource = self
        cards.delegate = self
        cards.open = { [weak self] index in self?.show(index) }
        cards.setAccessibilityLabel("Titles")
        documentView = cards
    }
    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        if contentSize.width != lastWidth {
            lastWidth = contentSize.width
            flow.invalidateLayout()
        }
    }

    func display(_ media: [Media], reset: Bool = true) {
        let previous = items.count
        items = media
        if reset {
            cards.reloadData()
            cards.scroll(.zero)
        } else {
            cards.insertItems(at: Set((previous..<items.count).map { IndexPath(item: $0, section: 0) }))
        }
    }

    private func show(_ index: Int) {
        guard items.indices.contains(index) else { return }
        open?(items[index])
    }

    func collectionView(_ collectionView: NSCollectionView, numberOfItemsInSection section: Int) -> Int { items.count }

    func collectionView(_ collectionView: NSCollectionView, itemForRepresentedObjectAt path: IndexPath)
        -> NSCollectionViewItem
    {
        let cell = collectionView.makeItem(withIdentifier: PosterItem.id, for: path)
        let media = items[path.item]
        (cell as? PosterItem)?.apply(media, fraction: fractions[media.key] ?? 0)
        return cell
    }

    func collectionView(
        _ collectionView: NSCollectionView, layout collectionViewLayout: NSCollectionViewLayout,
        sizeForItemAt indexPath: IndexPath
    ) -> NSSize {
        if horizontal {
            let height = max(80, contentSize.height - 2)
            return NSSize(width: floor((height - 48) / 1.5), height: height)
        }
        let width = max(contentSize.width, 140)
        let columns = max(floor((width + 18) / (compact ? 136 : 170)), 1)
        let item = floor((width + 18) / columns) - 18
        return NSSize(width: item, height: floor(item * 1.5) + 48)
    }

    func collectionView(_ collectionView: NSCollectionView, didSelectItemsAt paths: Set<IndexPath>) {
        guard let index = paths.first?.item, NSApp.currentEvent?.type != .keyDown else { return }
        collectionView.deselectItems(at: paths)
        show(index)
    }

    func collectionView(
        _ collectionView: NSCollectionView, didEndDisplaying item: NSCollectionViewItem,
        forRepresentedObjectAt path: IndexPath
    ) {
        (item as? PosterItem)?.poster.show(nil)
    }
}
