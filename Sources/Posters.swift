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
        layer?.backgroundColor = NSColor.black.cgColor
        layer?.borderColor = NSColor.separatorColor.cgColor
        layer?.borderWidth = 0.6
        layer?.cornerRadius = 9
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

    override func loadView() {
        view = NSView()
        let column = stack([poster, titleLabel, subtitle], gap: 4)
        column.setCustomSpacing(10, after: poster)
        view.fill(with: column)
        poster.widthAnchor.constraint(equalTo: column.widthAnchor).isActive = true
        titleLabel.widthAnchor.constraint(equalTo: column.widthAnchor).isActive = true
        subtitle.widthAnchor.constraint(equalTo: column.widthAnchor).isActive = true
    }

    func apply(_ media: Media) {
        titleLabel.stringValue = media.name
        subtitle.stringValue = media.releaseInfo ?? media.type.capitalized
        poster.show(media.poster)
        view.setAccessibilityLabel("\(media.name), \(subtitle.stringValue)")
        view.toolTip = media.name
    }

    override var isSelected: Bool {
        didSet {
            poster.layer?.borderWidth = isSelected ? 3 : 0.6
            poster.layer?.borderColor = (isSelected ? NSColor.cherry : .separatorColor).cgColor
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

    override init(frame: NSRect) {
        super.init(frame: frame)
        drawsBackground = false
        hasVerticalScroller = true
        autohidesScrollers = true
        flow.minimumInteritemSpacing = 18
        flow.minimumLineSpacing = 24
        flow.sectionInset = NSEdgeInsets(top: 0, left: 0, bottom: 20, right: 0)
        cards.collectionViewLayout = flow
        cards.backgroundColors = [.black]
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
        (cell as? PosterItem)?.apply(items[path.item])
        return cell
    }

    func collectionView(
        _ collectionView: NSCollectionView, layout collectionViewLayout: NSCollectionViewLayout,
        sizeForItemAt indexPath: IndexPath
    ) -> NSSize {
        let width = max(contentSize.width, 140)
        let columns = max(floor((width + 18) / 176), 1)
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
