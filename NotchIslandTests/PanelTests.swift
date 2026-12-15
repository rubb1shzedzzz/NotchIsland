import AppKit
import SwiftUI
import XCTest
@testable import NotchIsland

final class PanelTests: XCTestCase {
    @MainActor
    private var panels: [NSPanel] {
        NSApp.windows.compactMap { $0 as? NSPanel }.filter {
            $0.isVisible && $0.contentView is NSHostingView<IslandView>
        }
    }

    @MainActor
    func testPanelPlacementAndScreenRefresh() throws {
        let panel = try XCTUnwrap(panels.first)
        let screen = try XCTUnwrap(panel.screen)
        let host = try XCTUnwrap(panel.contentView as? NSHostingView<IslandView>)
        XCTAssertEqual(panels.count, 1)
        XCTAssertFalse(panel.canBecomeKey)
        XCTAssertFalse(panel.canBecomeMain)
        XCTAssertFalse(panel.hasShadow)
        XCTAssertFalse(panel.isOpaque)
        XCTAssertTrue(panel.styleMask.contains(.nonactivatingPanel))
        XCTAssertTrue(panel.collectionBehavior.contains([.canJoinAllSpaces, .fullScreenAuxiliary]))
        XCTAssertTrue(host.acceptsFirstMouse(for: nil))
        print("Screen \(screen.frame)  panel \(panel.frame)  base \(host.rootView.baseSize)")
        if screen.safeAreaInsets.top > 0, let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea, left.maxX < right.minX {
            XCTAssertEqual(panel.frame.midX, (left.maxX + right.minX) / 2, accuracy: 0.5)
            XCTAssertEqual(panel.frame.maxY, screen.frame.maxY, accuracy: 0.5)
            XCTAssertGreaterThan(host.rootView.baseSize.width, right.minX - left.maxX)
        } else {
            XCTAssertLessThanOrEqual(panel.frame.maxY, screen.visibleFrame.maxY + 0.5)
        }
        let initial = panel.frame
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: NSApp)
        XCTAssertEqual(panels.count, 1)
        XCTAssertTrue(panels.first === panel)
        XCTAssertTrue(panel.contentView === host)
        XCTAssertEqual(panel.frame, initial)
    }

    // 只向被测面板发送事件，不移动用户的鼠标，也不需要辅助功能权限。
    @MainActor
    private func mouseEvent(_ type: NSEvent.EventType, in panel: NSPanel, at point: CGPoint) throws -> NSEvent {
        try XCTUnwrap(NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: panel.windowNumber, context: nil, eventNumber: 0,
            clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1
        ))
    }

    @MainActor
    func testRightClickOffersQuit() throws {
        let panel = try XCTUnwrap(panels.first)
        let host = try XCTUnwrap(panel.contentView as? NSHostingView<IslandView>)
        let x = (panel.frame.width - host.rootView.baseSize.width) / 2 + 8
        let point = CGPoint(x: x, y: panel.frame.height * 0.6)
        let event = try mouseEvent(.rightMouseDown, in: panel, at: point)
        let view = try XCTUnwrap(host.hitTest(point))
        let menu = try XCTUnwrap(view.menu(for: event))
        menu.update()
        let item = try XCTUnwrap(menu.item(withTitle: "退出 NotchIsland"))
        XCTAssertTrue(item.isEnabled)
        XCTAssertNotNil(item.action)
    }

    // 直接等到窗口命中范围变化，给系统合成首帧和完成动画留出余量。
    @MainActor
    private func waitUntil(_ condition: () -> Bool, file: StaticString = #filePath, line: UInt = #line) async throws {
        let deadline = ContinuousClock.now + .seconds(1)
        while !condition() {
            guard ContinuousClock.now < deadline else {
                XCTFail("未等到预期的窗口命中范围，请确认没有另一份灵动岛遮挡测试面板。", file: file, line: line)
                return
            }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    @MainActor
    func testClickAndRapidClicksReturnToRest() async throws {
        let panel = try XCTUnwrap(panels.first)
        let host = try XCTUnwrap(panel.contentView as? NSHostingView<IslandView>)
        let frame = panel.frame
        let size = host.rootView.baseSize
        let margin = (frame.width - size.width) / 2
        let side = CGPoint(x: margin + 8, y: frame.height * 0.6)
        let lowerEdge = CGPoint(x: frame.width / 2, y: (frame.height - size.height) / 2)
        let extraPerSide = size.width * (IslandStyle.expansionScale - 1) / 2
        let left = CGPoint(x: margin + IslandStyle.topTransition - extraPerSide / 2,
                           y: frame.height - min(6, size.height / 4))
        let right = CGPoint(x: frame.width - left.x, y: left.y)
        let outside = CGPoint(x: 1, y: 1)
        // 询问窗口服务器，模拟鼠标按下时这个位置会命中哪一个窗口。
        func hitsIsland(_ point: CGPoint) -> Bool {
            let position = panel.convertPoint(toScreen: point)
            return NSWindow.windowNumber(at: position, belowWindowWithWindowNumber: 0) == panel.windowNumber
        }
        let edges = [left, right, lowerEdge]
        try await waitUntil { hitsIsland(side) }
        XCTAssertFalse(edges.contains(where: hitsIsland))
        XCTAssertFalse(hitsIsland(outside))
        for repetitions in [1, 10, 1] {
            for _ in 0..<repetitions {
                for type: NSEvent.EventType in [.leftMouseDown, .leftMouseUp] {
                    NSApp.postEvent(try mouseEvent(type, in: panel, at: side), atStart: false)
                }
                try await Task.sleep(for: .milliseconds(20))
            }
            try await waitUntil { edges.allSatisfy(hitsIsland) }
            XCTAssertFalse(hitsIsland(outside))
            try await waitUntil { !edges.contains(where: hitsIsland) }
            XCTAssertEqual(frame, panel.frame)
            XCTAssertTrue(hitsIsland(side))
            XCTAssertFalse(panel.isKeyWindow)
        }
    }
}
