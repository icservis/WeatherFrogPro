import Foundation
import Observation
import WeatherFrogKit

/// The pinned and recent places, the same in every window.
@MainActor @Observable
final class PlacesModel {
    private(set) var book = PlaceBook()
    /// Before this an empty book means nothing, so the first-start screen must not show.
    private(set) var isLoaded = false

    /// Told of the book as it is in the file, after reading it and after every write.
    @ObservationIgnored var onStored: ((PlaceBook) -> Void)?

    @ObservationIgnored private let store: PlaceStore
    @ObservationIgnored private var isDirty = false
    @ObservationIgnored private var saver: Task<Void, Never>?

    /// - Parameter sample: a made-up book that replaces whatever the file holds.
    init(store: PlaceStore, sample: PlaceBook? = nil) {
        self.store = store
        if let sample {
            book = sample
            isLoaded = true
            save()
        } else {
            Task {
                let stored = await store.load()
                let isRead = await !store.hasUnreadFile
                var found = stored
                found.forgetOld(at: .now)
                book = found
                isLoaded = true
                if isRead { onStored?(stored) }
            }
        }
    }

    var all: [Place] { book.pinned + book.recent.map(\.place) + [book.here?.place].compactMap(\.self) }

    /// What a window shows when the place it had is gone.
    var fallback: Place? { book.pinned.first ?? book.recent.first?.place ?? book.here?.place }

    func locate(_ place: Place) {
        change { $0.locate(place, at: .now) }
    }

    func forgetHere() {
        guard book.here != nil else { return }
        change { $0.forgetHere() }
    }

    func use(_ place: Place) {
        change { $0.use(place, at: .now) }
    }

    func pin(_ place: Place) {
        change { $0.pin(place) }
    }

    func unpin(_ place: Place) {
        change { $0.unpin(place, at: .now) }
    }

    func remove(_ place: Place) {
        change { $0.remove(place) }
    }

    /// Brings back a place that was removed, to where it was in the book of then.
    func restore(_ place: Place, from old: PlaceBook) {
        guard book.place(withID: place.id) == nil else { return }
        change { book in
            if let index = old.pinned.firstIndex(where: { $0.id == place.id }) {
                book.pin(place)
                book.movePinned(fromOffsets: [book.pinned.count - 1], toOffset: min(index, book.pinned.count - 1))
            } else if let entry = old.recent.first(where: { $0.place.id == place.id }) {
                book.use(place, at: entry.lastUsed)
            }
        }
    }

    func movePinned(fromOffsets offsets: IndexSet, toOffset destination: Int) {
        change { $0.movePinned(fromOffsets: offsets, toOffset: destination) }
    }

    func rename(pin id: UUID, to name: String) {
        change { $0.rename(pin: id, to: name) }
    }

    /// The file may have been out of reach at launch, as on a locked device.
    func reloadIfUnread() {
        guard isLoaded else { return }
        Task {
            if await store.hasUnreadFile { save() }
        }
    }

    private func change(_ edit: (inout PlaceBook) -> Void) {
        guard isLoaded else { return }
        var changed = book
        edit(&changed)
        changed.forgetOld(at: .now)
        book = changed
        save()
    }

    /// One writer at a time, which takes the newest book each round, so saves never overlap and the last one wins.
    private func save() {
        isDirty = true
        guard saver == nil else { return }
        saver = Task {
            while isDirty {
                isDirty = false
                await write()
            }
            saver = nil
        }
    }

    private func write() async {
        // The store refuses to write over a file it has not read, so read it first and keep both.
        if await store.hasUnreadFile {
            var found = await store.load()
            if await !store.hasUnreadFile {
                found.add(book)
                found.forgetOld(at: .now)
                book = found
            }
        }
        // When it cannot be written the book stays in memory, and the next change tries again.
        let written = book
        guard (try? await store.save(written)) != nil else { return }
        onStored?(written)
    }
}
