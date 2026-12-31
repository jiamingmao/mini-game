// Exercise the same Swift model used by the buttons, without launching a window.
import Foundation

@main struct NativeTrace {
    static func main() throws {
        let cases = try JSONDecoder().decode([[UInt32]].self, from: FileHandle.standardInput.readDataToEndOfFile())
        let traces = cases.map { input -> [[[Int]]] in
            let size = Int(input[0])
            let board = Board(size: size, seed: input[1])
            return (0..<(size * size)).map { index -> [[Int]] in
                let previous = board.reveals
                guard board.reveal(index) else { return [] }
                return board.reveals.keys.sorted().compactMap { i in
                    guard previous[i] == nil, let event = board.reveals[i] else { return nil }
                    return [i, event.color, event.wave]
                }
            }
        }
        FileHandle.standardOutput.write(try JSONEncoder().encode(traces))
    }
}
