import AppKit
import SwiftUI

struct IslandPlacement: Equatable {
    let baseSize: CGSize
    let frame: CGRect

    init(screenFrame: CGRect, visibleFrame: CGRect, safeTop: CGFloat,
         leftArea: CGRect?, rightArea: CGRect?, menuBarHeight: CGFloat = 0) {
        let centerX: CGFloat
        let top: CGFloat

        // 顶部左右两块可用区域之间的空隙，就是实体刘海。
        if safeTop > 0, let leftArea, let rightArea,
           !leftArea.isEmpty, !rightArea.isEmpty, leftArea.maxX < rightArea.minX {
            let width = rightArea.minX - leftArea.maxX
            baseSize = IslandStyle.baseSize(for: CGSize(width: width, height: safeTop))
            centerX = leftArea.maxX + width / 2
            top = screenFrame.maxY
        } else {
            baseSize = IslandStyle.baseSize(for: nil)
            centerX = screenFrame.midX
            // 即使菜单栏自动隐藏，预留它重新出现时所需的高度。
            top = min(visibleFrame.maxY, screenFrame.maxY - max(safeTop, menuBarHeight))
        }

        // AppKit 的纵坐标向上增加，动画画布从顶边向下展开。
        let canvas = IslandStyle.canvasSize(for: baseSize)
        frame = CGRect(x: centerX - canvas.width / 2, y: top - canvas.height,
                       width: canvas.width, height: canvas.height)
    }
}

@MainActor
final class IslandWindowController: NSObject {
    private let panel: NSPanel = IslandPanel(
        contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered, defer: false
    )

    override init() {
        super.init()
        // 透明画布只够容纳一次放大，轮廓之外没有额外背景。
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.animationBehavior = .none
        NotificationCenter.default.addObserver(
            self, selector: #selector(screenChanged(_:)),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )
    }

    @objc private func screenChanged(_ notification: Notification) {
        show()
    }

    func show() {
        let screens = NSScreen.screens
        let builtIn = screens.first { screen in
            let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")]
            guard let id = number as? CGDirectDisplayID,
                  let left = screen.auxiliaryTopLeftArea,
                  let right = screen.auxiliaryTopRightArea else { return false }
            return CGDisplayIsBuiltin(id) != 0 && screen.safeAreaInsets.top > 0
                && !left.isEmpty && !right.isEmpty && left.maxX < right.minX
        }
        // screens 的第一块是主显示器。外接屏切换期间可能暂时没有屏幕。
        guard let screen = builtIn ?? screens.first else {
            panel.orderOut(nil)
            return
        }

        let placement = IslandPlacement(
            screenFrame: screen.frame, visibleFrame: screen.visibleFrame,
            safeTop: screen.safeAreaInsets.top,
            leftArea: builtIn?.auxiliaryTopLeftArea, rightArea: builtIn?.auxiliaryTopRightArea,
            menuBarHeight: NSStatusBar.system.thickness
        )
        // 屏幕参数通知并不总意味着尺寸变化，尽量保留现有视图和动画状态。
        if let host = panel.contentView as? IslandHostingView {
            if host.rootView.baseSize != placement.baseSize {
                host.rootView = IslandView(baseSize: placement.baseSize)
            }
        } else {
            let host = IslandHostingView(rootView: IslandView(baseSize: placement.baseSize))
            host.sizingOptions = []
            host.safeAreaRegions = []
            panel.contentView = host
        }
        if panel.frame != placement.frame { panel.setFrame(placement.frame, display: true) }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }
}

private final class IslandPanel: NSPanel {
    // 允许面板贴到屏幕物理顶边，避免 AppKit 把它推到菜单栏下面。
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class IslandHostingView: NSHostingView<IslandView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
