import SwiftUI

@main
struct RippleApp: App {
    var body: some Scene {
        Window("Ripple", id: "ripple") {
            RippleView()
                .frame(minWidth: 360, minHeight: 540)
                .preferredColorScheme(.dark)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1040, height: 820)
    }
}

struct RippleView: View {
    @State private var board = Board(size: 8, seed: 4)
    @State private var sound = true
    @State private var showHelp = false

    var body: some View {
        GeometryReader { bounds in
            let side = min(600, bounds.size.width - 40, (bounds.size.height - 44) / 1.39)
            VStack(spacing: side * 0.038) {
                header(side: side)
                BoardView(board: board, sound: sound)
                    .id(ObjectIdentifier(board))
                    .frame(width: side, height: side)
                    .shadow(color: .black.opacity(0.4), radius: 22, y: 12)
                controls(side: side)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(.white)
            .background {
                artwork("space").scaledToFill().ignoresSafeArea()
            }
        }
        .alert("怎么玩", isPresented: $showHelp) {
            Button("知道了") {}
        } message: {
            Text("点击任意未揭开的小球。上下左右相连的同色球会依次亮起，斜角不相连。点击「换一盘」可以重新生成棋盘。")
        }
    }

    private func header(side: CGFloat) -> some View {
        VStack(spacing: side * 0.01) {
            HStack {
                Button { sound.toggle() } label: {
                    Image(systemName: sound ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .frame(width: max(32, side * 0.083), height: max(32, side * 0.083))
                }
                .accessibilityLabel(sound ? "关闭音效" : "开启音效")
                Spacer()
                artwork("logo")
                    .frame(width: side * 0.465, height: side * 0.155)
                    .accessibilityLabel("Ripple")
                Spacer()
                Button { showHelp = true } label: {
                    Image(systemName: "questionmark")
                        .frame(width: max(32, side * 0.083), height: max(32, side * 0.083))
                }
                .accessibilityLabel("帮助")
            }
            .frame(width: side)
            .font(.system(size: side * 0.034, weight: .bold))
            .buttonStyle(GameButton())
            Text("点击小球，揭开上下左右相连的同色球")
                .font(.system(size: max(13, side * 0.029), weight: .medium))
                .tracking(1)
                .foregroundStyle(Color(red: 0.82, green: 0.85, blue: 1))
        }
    }

    private func controls(side: CGFloat) -> some View {
        HStack(spacing: side * 0.04) {
            Menu {
                ForEach([6, 8, 10], id: \.self) { size in
                    Button {
                        if board.size != size { board = Board(size: size) }
                    } label: {
                        if board.size == size {
                            Label("\(size) × \(size)", systemImage: "checkmark")
                        } else {
                            Text("\(size) × \(size)")
                        }
                    }
                }
            } label: {
                HStack {
                    Image(systemName: "square.grid.3x3.fill")
                    Text("\(board.size) × \(board.size)")
                    Image(systemName: "chevron.down").imageScale(.small)
                }
                .frame(width: side * 0.35, height: side * 0.1)
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(GameButton())
            .accessibilityLabel("棋盘大小")
            Button {
                board = Board(size: board.size)
            } label: {
                Label("换一盘", systemImage: "shuffle")
                    .frame(width: side * 0.35, height: side * 0.1)
            }
            .buttonStyle(GameButton(primary: true))
        }
        .font(.system(size: max(13, side * 0.035), weight: .bold, design: .rounded))
    }
}

private struct GameButton: ButtonStyle {
    var primary = false
    func makeBody(configuration: Configuration) -> some View {
        let top = primary ? Color(red: 0.66, green: 0.48, blue: 1) : Color(red: 0.23, green: 0.25, blue: 0.53)
        let bottom = primary ? Color(red: 0.42, green: 0.23, blue: 0.88) : Color(red: 0.12, green: 0.14, blue: 0.35)
        configuration.label
            .contentShape(Capsule())
            .background(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom), in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.24), lineWidth: 1.5))
            .shadow(color: bottom.opacity(0.55), radius: 6, y: 4)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
    }
}

private struct BoardView: View {
    @ObservedObject var board: Board
    let sound: Bool

    var body: some View {
        GeometryReader { bounds in
            let cellSide = bounds.size.width * 0.94 / CGFloat(board.size)
            ZStack {
                artwork("board")
                VStack(spacing: 0) {
                    ForEach(0..<board.size, id: \.self) { row in
                        HStack(spacing: 0) {
                            ForEach(0..<board.size, id: \.self) { column in
                                let index = row * board.size + column
                                Button {
                                    if board.reveal(index), sound {
                                        let pop = NSSound(named: "Pop")
                                        pop?.volume = 0.25
                                        pop?.stop()
                                        pop?.play()
                                    }
                                } label: {
                                    Ball(reveal: board.reveals[index])
                                        .frame(width: cellSide, height: cellSide)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("第\(row + 1)行，第\(column + 1)列")
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct Ball: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let reveal: Board.Reveal?

    var body: some View {
        ZStack {
            if let reveal {
                artwork("ball\(reveal.color)")
                    .transition(.scale(scale: 0.65).combined(with: .opacity))
            } else {
                artwork("ball0")
                    .transition(.opacity)
            }
        }
        .animation(
            reduceMotion ? nil : .spring(response: 0.33, dampingFraction: 0.62)
                .delay(Double(reveal?.wave ?? 0) * 0.085),
            value: reveal?.color
        )
        .accessibilityValue(["未揭开", "粉色", "蓝色", "薄荷绿", "金色"][reveal?.color ?? 0])
    }
}

// The two clients share plain PNGs, outside an Xcode asset catalog.
private func artwork(_ name: String) -> Image {
    guard let image = NSImage(named: name) else {
        preconditionFailure("Missing bundled image: \(name).png")
    }
    return Image(nsImage: image).resizable().interpolation(.high)
}
