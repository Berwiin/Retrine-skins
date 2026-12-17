import UIKit

private enum SectionItemIdentifier: Hashable {
    case playlistTrack(track: URL, rowId: String)
    case sectionElement(id: String, position: Int)
}

private struct Sections {
    let allIdentifiers: [SectionItemIdentifier]
}

private final class Coordinator {
    let currentSections: Sections?
    init(_ urls: [URL]) {
        let rows = urls.enumerated().map { SectionItemIdentifier.playlistTrack(track: $0.element, rowId: String($0.offset)) }
        currentSections = Sections(allIdentifiers: [.sectionElement(id: "header", position: 0)] + rows +
                                    [.sectionElement(id: "spotify:track:9999999999999999999999", position: 1)])
    }
}

@objc(PlaylistPageFixture)
final class PlaylistPageFixture: NSObject {
    private let cellProviderCoordinator: Coordinator
    private let playlistViewModel: NSObject

    @objc(initWithModel:urls:)
    init(model: NSObject, urls: [URL]) {
        cellProviderCoordinator = Coordinator(urls)
        playlistViewModel = model
    }

    @MainActor @objc(dataSourceFor:)
    func dataSource(for list: UICollectionView) -> NSObject {
        let source = UICollectionViewDiffableDataSource<Int, SectionItemIdentifier>(collectionView: list) { _, _, _ in nil }
        var snapshot = NSDiffableDataSourceSnapshot<Int, SectionItemIdentifier>()
        snapshot.appendSections([0])
        snapshot.appendItems(cellProviderCoordinator.currentSections!.allIdentifiers)
        source.applySnapshotUsingReloadData(snapshot)
        return source
    }
}

private struct Track {
    let url: URL
    let isRecommendation: Bool
    let contextURL = URL(string: "spotify:artist:fixture")!
}

private struct Model {
    struct Button { let isShuffling = false }
    struct State { let list = "playing" }
    let playButtonState = Button()
    let playState = State()
    let tracks: [Track]
}

@objc(LikedFixture)
final class LikedFixture: NSObject {
    private let model: Model?
    private let items: [Track]

    @objc(initWithURLs:)
    init(urls: [URL]) {
        items = urls.map { Track(url: $0, isRecommendation: false) } +
            [Track(url: URL(string: "spotify:track:9999999999999999999999")!, isRecommendation: true)]
        model = Model(tracks: Array(items.dropLast()))
    }
}

@objc(SectionFixture)
final class SectionFixture: NSObject {
    private struct Section { let items: [Any] }
    private let sections: [Section]

    @objc(initWithURLs:)
    init(urls: [URL]) {
        let tracks = urls.map { Track(url: $0, isRecommendation: false) }
        sections = [Section(items: ["header"]), Section(items: Array(tracks.prefix(2))),
                    Section(items: [Track(url: URL(string: "spotify:track:9999999999999999999999")!,
                                          isRecommendation: true), "separator"] + Array(tracks.dropFirst(2)))]
    }
}
