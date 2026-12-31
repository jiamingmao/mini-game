import AppKit

// A fixed seed on startup makes this an independent, reproducible UI fixture.
// The test runner links neither the Rust library nor any application source.
private let pink = "粉色", blue = "蓝色", mint = "薄荷绿", gold = "金色", hidden = "未揭开"
private let palette: [String: [CGFloat]] = [
    hidden: [0.38, 0.44, 0.73], pink: [0.96, 0.45, 0.55],
    blue: [0.30, 0.76, 0.99], mint: [0.40, 0.92, 0.74], gold: [0.98, 0.85, 0.34],
]

private func label(_ index: Int, _ size: Int) -> String {
    "第\(index / size + 1)行，第\(index % size + 1)列"
}

extension GameWindow {
    func click(_ index: Int, size: Int = 8) async throws {
        try await control(label(index, size)).press()
    }

    // Check the whole board, including still-hidden cells. AX values change
    // before the animation, so check the rendered center of each button too.
    func check(_ expected: [Int: String] = [:], size: Int = 8) async throws {
        var mismatch = "未找到棋盘"
        do {
            _ = try await waitFor("\(size) × \(size) 棋盘与预期一致") { () async throws -> Bool? in
                let cells = controls.filter { $0.label.contains("行，第") }
                guard cells.count == size * size else {
                    mismatch = "实际有 \(cells.count) 个格子"
                    return nil
                }
                let bounds = try window.frame()
                let image = try await screenshot()
                for (index, cell) in cells.enumerated() {
                    let name = label(index, size)
                    let color = expected[index] ?? hidden
                    guard cell.label == name, cell.value == color else {
                        mismatch = "\(name) 预期\(color)，实际为 \(cell.label) \(cell.value ?? "空")"
                        return nil
                    }
                    let frame = try cell.frame()
                    let x = Int((frame.midX - bounds.minX) * CGFloat(image.pixelsWide) / bounds.width)
                    let y = Int((frame.midY - bounds.minY) * CGFloat(image.pixelsHigh) / bounds.height)
                    guard (0..<image.pixelsWide).contains(x), (0..<image.pixelsHigh).contains(y),
                          let pixel = image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB),
                          let swatch = palette[color] else { throw Failure("\(name) 无法采样") }
                    let rgb = [pixel.redComponent, pixel.greenComponent, pixel.blueComponent]
                    // Leave room for scaling, display color profiles and the glossy highlights.
                    guard zip(rgb, swatch).allSatisfy({ abs($0 - $1) < 0.18 }) else {
                        mismatch = "\(name) 应显示\(color)，实际 RGB 为 \(rgb)"
                        return nil
                    }
                }
                return true
            }
        } catch {
            throw Failure("\(error)（\(mismatch)）")
        }
    }

    func run() async throws {
        try await check()
        try await control("关闭音效").press()
        _ = try await control("开启音效")
        print("✓ 初始 8 × 8 棋盘全部盖住，音效可关闭")

        var expected: [Int: String] = [:]
        try await click(0)
        for i in [0, 1, 8, 9, 10, 17, 18, 25] { expected[i] = pink }
        try await check(expected)
        try await click(9)
        try await check(expected)
        print("✓ 左上角揭开 8 颗粉球，重复点击保持不变")

        try await click(24)
        expected[24] = blue
        try await check(expected)
        try await click(33)
        expected[33] = blue
        expected[34] = blue
        try await check(expected)
        print("✓ 斜向相邻的蓝球需要分别点击")

        try await click(12)
        try await click(27)
        for i in [4, 5, 11, 12, 13, 19, 20, 21, 22] { expected[i] = gold }
        for i in [27, 35, 43, 44, 51, 52, 59] { expected[i] = mint }
        try await check(expected)
        print("✓ 连续点击金色和薄荷绿区域，四向传播互不覆盖")

        try await control("帮助").press()
        try await closeHelp()
        try await control("开启音效").press()
        try await control("关闭音效").press()
        try await check(expected)
        print("✓ 帮助和音效开关保留棋盘")

        let rows = [
            "粉粉蓝蓝金金蓝蓝", "粉粉粉金金金薄薄", "金粉粉金金金金粉", "蓝粉金薄蓝蓝粉粉",
            "金蓝蓝薄蓝蓝蓝粉", "薄金金薄薄蓝薄薄", "金薄金薄薄金粉粉", "薄薄金薄蓝蓝粉粉",
        ]
        for (index, symbol) in rows.joined().enumerated() {
            if expected[index] == nil { try await click(index) }
            expected[index] = palette.keys.first { $0.first == symbol }
        }
        try await check(expected)
        print("✓ 全部揭开后 64 个格子的颜色和位置正确")

        try await control("换一盘").press()
        try await check()
        try await click(0)
        try await control("换一盘").press()
        try await check()
        print("✓ 换盘清空旧棋盘，连续揭开和换盘不会留下旧颜色")

        for side in [6, 10, 8] {
            try await chooseSize(side)
            try await check(size: side)
            let corner = side * side - 1
            try await click(corner, size: side)
            // These boards are random. Check that the corner opens, then
            // compare the rendered board against the announced colors.
            let revealed = try await waitFor("右下角揭开") { () -> [Int: String]? in
                let cells = controls.filter { $0.label.contains("行，第") }
                guard cells.count == side * side, let color = cells[corner].value,
                      color != hidden, palette[color] != nil else { return nil }
                var result: [Int: String] = [:]
                for (index, cell) in cells.enumerated() where cell.value != hidden {
                    result[index] = cell.value
                }
                return result
            }
            try await check(revealed, size: side)
            print("✓ \(side) × \(side) 切换后全部盖住，右下角可揭开")
        }
    }
}

@main
struct RippleE2E {
    @MainActor
    static func main() async {
        do {
            _ = NSApplication.shared
            guard AXIsProcessTrusted(), CGPreflightScreenCaptureAccess() else {
                throw Failure("请为运行测试的终端开启辅助功能和屏幕录制权限")
            }
            let options = NSWorkspace.OpenConfiguration()
            options.createsNewApplicationInstance = true
            options.activates = false
            options.addsToRecentItems = false
            options.arguments = ["-ApplePersistenceIgnoreState", "YES"]
            let url = URL(fileURLWithPath: "target/Ripple.app")
            let app: NSRunningApplication = try await NSWorkspace.shared.openApplication(at: url, configuration: options)
            defer { app.terminate() }
            let game = try await GameWindow.locate(pid: app.processIdentifier)
            do {
                try await game.run()
            } catch {
                if let image = try? await game.screenshot(),
                   let png = image.representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: "target/RippleE2E-failure.png"))
                }
                throw error
            }
        } catch {
            fputs("✗ \(error)\n", stderr)
            exit(1)
        }
    }
}
