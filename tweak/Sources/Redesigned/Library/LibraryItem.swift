import UIKit

@objc(SGRLibraryItem)
final class SGRLibraryItem: NSObject {
    private static func stock(_ url: URL) -> Bool {
        url.host == "misc.scdn.co" && url.path.hasPrefix("/liked-songs/liked-songs-") && url.pathExtension == "png"
    }

    @objc(stockPlaylistIn:artwork:grid:)
    static func stockPlaylist(in cell: UIView, artwork: UIView, grid: Bool) -> URL? {
        // A reused cell's rendered source may not yet agree with the binder.
        let rendered: URL?
        if grid {
            rendered = SGStoredField.contentURL(on: artwork) as URL?
        } else {
            guard let image = SGStoredField.child(artwork, "imageView") else { return nil }
            rendered = SGStoredField.child(image, "previousURL") as? URL
        }
        guard let rendered, stock(rendered), let cell = cell as? UICollectionViewCell else { return nil }
        var parent = cell.superview
        while let view = parent, !(view is UICollectionView) { parent = view.superview }
        guard let list = parent as? UICollectionView, let index = list.indexPath(for: cell),
              let source = list.dataSource, let model = SGStoredField.child(source, "model"),
              let current = Mirror(reflecting: model).children.first?.value,
              let content = SGStoredField.child(current, "content"),
              let sections = SGStoredField.child(content, "sections") as? any RandomAccessCollection,
              let section = element(sections, at: index.section),
              let window = SGStoredField.child(section, "items"),
              let range = SGStoredField.child(window, "range") as? ClosedRange<Int>,
              range.contains(index.item),
              let items = SGStoredField.child(window, "items") as? any RandomAccessCollection,
              let item = element(items, at: index.item - range.lowerBound),
              let entry = Mirror(reflecting: item).children.first, entry.label == "contentItem",
              let entity = SGStoredField.child(entry.value, "data"),
              let kind = SGStoredField.child(entity, "entityType"),
              Mirror(reflecting: kind).children.first?.label == "playlist",
              let info = SGStoredField.child(entity, "entityInfo"),
              let image = SGStoredField.child(info, "imageURI") as? URL, stock(image)
        else { return nil }
        return SGStoredField.child(info, "uri") as? URL
    }

    private static func element<C: RandomAccessCollection>(_ items: C, at offset: Int) -> Any? {
        guard offset >= 0 && offset < items.count else { return nil }
        return items[items.index(items.startIndex, offsetBy: offset)]
    }
}
