import AppKit
import ScreenCaptureKit

struct Failure: Error, CustomStringConvertible {
    let description: String
    init(_ message: String) { description = message }
}

// Poll for real state changes rather than assuming how long a sheet, menu,
// or SwiftUI transition takes to settle on a particular Mac.
func waitFor<T>(_ description: String, _ read: () async throws -> T?) async throws -> T {
    let deadline = ContinuousClock.now + .seconds(5)
    repeat {
        if let result = try await read() { return result }
        try await Task.sleep(for: .milliseconds(45))
    } while .now < deadline
    throw Failure("等待超时：\(description)")
}

extension AXUIElement {
    func attribute(_ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(self, name as CFString, &value)
        return value
    }

    var children: [AXUIElement] { attribute(kAXChildrenAttribute) as? [AXUIElement] ?? [] }
    var role: String? { attribute(kAXRoleAttribute) as? String }
    var label: String {
        attribute(kAXDescriptionAttribute) as? String ?? attribute(kAXTitleAttribute) as? String ?? ""
    }
    var value: String? { attribute(kAXValueAttribute) as? String }

    func press() throws {
        let name = label
        let result = AXUIElementPerformAction(self, kAXPressAction as CFString)
        // Closing a native sheet can invalidate the button during AXPress.
        // The caller still checks that the sheet actually disappears.
        if result == .attributeUnsupported && name == "知道了" { return }
        guard result == .success else { throw Failure("无法点击「\(name)」：AXError \(result.rawValue)") }
    }

    func frame() throws -> CGRect {
        guard let position = attribute(kAXPositionAttribute), let size = attribute(kAXSizeAttribute),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID()
        else { throw Failure("无法获取「\(label)」的坐标") }
        var rect = CGRect.zero
        guard AXValueGetValue(position as! AXValue, .cgPoint, &rect.origin),
              AXValueGetValue(size as! AXValue, .cgSize, &rect.size), !rect.isEmpty
        else { throw Failure("「\(label)」的尺寸无效") }
        return rect
    }
}

struct GameWindow {
    let window: AXUIElement
    let filter: SCContentFilter
    let config: SCStreamConfiguration

    static func locate(pid: pid_t) async throws -> Self {
        let root = AXUIElementCreateApplication(pid)
        let window = try await waitFor("Ripple 主窗口") {
            (root.attribute(kAXWindowsAttribute) as? [AXUIElement])?.first { $0.label == "Ripple" }
        }
        let target = try await waitFor("测试进程的可见窗口") {
            let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
            return content.windows.first { $0.owningApplication?.processID == pid && $0.title == "Ripple" }
        }
        let config = SCStreamConfiguration()
        config.width = Int(target.frame.width)
        config.height = Int(target.frame.height)
        config.ignoreShadowsSingleWindow = true
        config.showsCursor = false
        return Self(window: window, filter: SCContentFilter(desktopIndependentWindow: target), config: config)
    }

    var controls: [AXUIElement] {
        window.children.first { $0.role == kAXGroupRole }?.children ?? []
    }

    func control(_ name: String) async throws -> AXUIElement {
        try await waitFor("控件「\(name)」") { controls.first { $0.label == name } }
    }

    func chooseSize(_ size: Int) async throws {
        let menu = try await control("棋盘大小")
        try menu.press()
        let name = "\(size) × \(size)"
        let option = try await waitFor("尺寸选项「\(name)」") {
            menu.children.flatMap(\.children).first { $0.label == name }
        }
        try option.press()
    }

    func closeHelp() async throws {
        let sheet = try await waitFor("玩法说明") { window.children.first { $0.role == kAXSheetRole } }
        guard sheet.children.contains(where: { $0.value == "怎么玩" }),
              let ok = sheet.children.first(where: { $0.label == "知道了" })
        else { throw Failure("帮助弹窗内容不完整") }
        try ok.press()
        _ = try await waitFor("帮助弹窗关闭") {
            window.children.contains { $0.role == kAXSheetRole } ? nil : true
        }
    }

    func screenshot() async throws -> NSBitmapImageRep {
        let image: CGImage = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
        return NSBitmapImageRep(cgImage: image)
    }
}
