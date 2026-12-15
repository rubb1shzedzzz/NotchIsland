import AppKit
import SwiftUI

// 外观参数集中在这里，尺寸使用 pt，动画时长使用秒。
enum IslandStyle {
    static let extraWidth: CGFloat = 0
    static let extraHeight: CGFloat = 0
    static let fallbackSize = CGSize(width: 84, height: 12)
    static let bottomCornerRadius: CGFloat = 14
    static let topTransition: CGFloat = 2
    static let expansionScale: CGFloat = 1.08
    static let expansionHeight: CGFloat = 4
    static let expansionDuration: Double = 0.15
    static let recoveryDuration: Double = 0.25

    static func baseSize(for notch: CGSize?) -> CGSize {
        guard let notch else { return fallbackSize }
        return CGSize(
            width: notch.width + extraWidth,
            height: notch.height + extraHeight
        )
    }

    static func canvasSize(for baseSize: CGSize) -> CGSize {
        CGSize(
            // 偶数宽画布能避免居中时面板被系统向一侧取整。
            width: ceil(baseSize.width * expansionScale / 2) * 2,
            height: baseSize.height + expansionHeight
        )
    }
}

@MainActor
struct IslandView: View {
    let baseSize: CGSize

    @State private var isExpanded = false
    @State private var recoveryTask: Task<Void, Never>?

    private var visibleSize: CGSize {
        CGSize(
            width: baseSize.width * (isExpanded ? IslandStyle.expansionScale : 1),
            height: baseSize.height + (isExpanded ? IslandStyle.expansionHeight : 0)
        )
    }

    var body: some View {
        let canvas = IslandStyle.canvasSize(for: baseSize)

        IslandOutline()
            .fill(.black)
            .frame(width: visibleSize.width, height: visibleSize.height)
            // 手势和菜单只属于轮廓内部，圆角外与画布透明处均不可点击。
            .contentShape(IslandOutline())
            .onTapGesture { playFeedback() }
            .contextMenu {
                Button("退出 NotchIsland") {
                    NSApp.terminate(nil)
                }
            }
            .accessibilityLabel("NotchIsland")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { playFeedback() }
            // 固定画布使两侧对称展开，顶部始终贴着屏幕边缘。
            .frame(width: canvas.width, height: canvas.height, alignment: .top)
            .onChange(of: baseSize) { _, _ in resetFeedback() }
            .onDisappear { resetFeedback() }
    }

    private func playFeedback() {
        // 连点只重排一次回弹，不累计尺寸；中途反向仍由 SwiftUI 平滑衔接。
        recoveryTask?.cancel()
        withAnimation(.easeOut(duration: IslandStyle.expansionDuration)) {
            isExpanded = true
        }

        recoveryTask = Task { @MainActor in
            do {
                try await Task.sleep(for: .seconds(IslandStyle.expansionDuration))
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: IslandStyle.recoveryDuration)) {
                isExpanded = false
            }
            recoveryTask = nil
        }
    }

    private func resetFeedback() {
        recoveryTask?.cancel()
        recoveryTask = nil
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            isExpanded = false
        }
    }
}

// 顶端两侧微微内收，底部圆润；整条路径始终位于给定尺寸内。
private struct IslandOutline: Shape {
    func path(in rect: CGRect) -> Path {
        let shoulder = min(IslandStyle.topTransition, rect.height / 2)
        let left = rect.minX + shoulder
        let right = rect.maxX - shoulder
        let radius = min(
            IslandStyle.bottomCornerRadius,
            max(0, (right - left) / 2),
            max(0, rect.height - shoulder)
        )

        return Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addQuadCurve(
                to: CGPoint(x: right, y: rect.minY + shoulder),
                control: CGPoint(x: right, y: rect.minY)
            )
            path.addLine(to: CGPoint(x: right, y: rect.maxY - radius))
            path.addQuadCurve(
                to: CGPoint(x: right - radius, y: rect.maxY),
                control: CGPoint(x: right, y: rect.maxY)
            )
            path.addLine(to: CGPoint(x: left + radius, y: rect.maxY))
            path.addQuadCurve(
                to: CGPoint(x: left, y: rect.maxY - radius),
                control: CGPoint(x: left, y: rect.maxY)
            )
            path.addLine(to: CGPoint(x: left, y: rect.minY + shoulder))
            path.addQuadCurve(
                to: CGPoint(x: rect.minX, y: rect.minY),
                control: CGPoint(x: left, y: rect.minY)
            )
            path.closeSubpath()
        }
    }
}
