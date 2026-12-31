import RippleEngine
import SwiftUI

/// Owns one engine board. The Swift side keeps only the events needed for rendering.
final class Board: ObservableObject {
    struct Reveal {
        let color: Int
        let wave: Int
    }

    let size: Int
    private let handle: UnsafeMutableRawPointer
    @Published private(set) var reveals: [Int: Reveal] = [:]

    init(size: Int, seed: UInt32 = .random(in: .min ... .max)) {
        self.size = size
        guard let handle = ripple_new(UInt32(size), seed) else {
            preconditionFailure("Unsupported board size")
        }
        self.handle = handle
    }

    deinit { ripple_free(handle) }

    func reveal(_ index: Int) -> Bool {
        let count = ripple_reveal(handle, UInt32(index))
        guard count > 0 else { return false }

        // Copy the entire batch before the next click replaces the engine's event buffer.
        var updated = reveals
        for offset in 0..<count {
            let event = ripple_event(handle, offset)
            updated[Int(event & 0xffff)] = Reveal(
                color: Int((event >> 16) & 0xff),
                wave: Int(event >> 24)
            )
        }
        reveals = updated
        return true
    }
}
