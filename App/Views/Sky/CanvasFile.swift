import Foundation

/// The bytes of a canvas in a file without a name instead of in memory.
///
/// iOS stops a widget that takes more than 30 MB. While it draws, more than 20 of them are gone, and to paint the sky
/// of a large widget took another 20. What lies in a file does not count.
final class CanvasFile {
    let bytes: UnsafeMutableRawPointer
    private let length: Int

    /// `nil` where the disk has no room for it, or is locked.
    init?(length: Int, in folder: URL = .temporaryDirectory) {
        let path = folder.appending(path: UUID().uuidString).path
        let file = open(path, O_RDWR | O_CREAT | O_EXCL, 0o600)
        guard file >= 0 else { return nil }
        // It lives on for as long as its bytes are in use, and goes with them, also when the widget is stopped.
        unlink(path)
        defer { close(file) }
        // Or a full disk would show only when the bytes are written, and stop the widget.
        var room = fstore_t(
            fst_flags: UInt32(F_ALLOCATEALL), fst_posmode: F_PEOFPOSMODE, fst_offset: 0, fst_length: off_t(length),
            fst_bytesalloc: 0)
        guard fcntl(file, F_PREALLOCATE, &room) != -1, ftruncate(file, off_t(length)) == 0,
              let bytes = mmap(nil, length, PROT_READ | PROT_WRITE, MAP_SHARED, file, 0), bytes != MAP_FAILED
        else { return nil }
        self.bytes = bytes
        self.length = length
    }

    deinit { munmap(bytes, length) }
}
