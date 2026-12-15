import XCTest
@testable import NotchIsland

final class PlacementTests: XCTestCase {
    // 用样例屏幕验证坐标。AppKit 的 (0, 0) 在主屏左下角，副屏可能有负坐标。
    private func notchedScreen(x: CGFloat, y: CGFloat) -> IslandPlacement {
        let frame = CGRect(x: x, y: y, width: 1512, height: 982)
        return IslandPlacement(
            screenFrame: frame,
            visibleFrame: CGRect(x: x, y: y + 58, width: 1512, height: 891),
            safeTop: 32,
            leftArea: CGRect(x: x, y: y + 950, width: 663.5, height: 32),
            rightArea: CGRect(x: x + 848.5, y: y + 950, width: 663.5, height: 32)
        )
    }

    func testBuiltInScreenCoversNotchAndLeavesRoomForAnimation() {
        let island = notchedScreen(x: 0, y: 0)
        XCTAssertEqual(island.baseSize.width, 185 + IslandStyle.extraWidth)
        XCTAssertEqual(island.baseSize.height, 32 + IslandStyle.extraHeight)
        XCTAssertEqual(island.frame.midX, 756)
        // 窗口起点若落在半个点上，系统取整后会使整个轮廓偏离屏幕中线。
        XCTAssertEqual(island.frame.minX, island.frame.minX.rounded())
        XCTAssertEqual(island.frame.maxY, 982)
        XCTAssertGreaterThanOrEqual(island.frame.width, island.baseSize.width * IslandStyle.expansionScale)
        XCTAssertGreaterThanOrEqual(island.frame.height, island.baseSize.height + IslandStyle.expansionHeight)
    }

    func testChangingPrimaryDisplayMovesIslandWithTheNotch() {
        let before = notchedScreen(x: 0, y: 0)
        let after = notchedScreen(x: -1512, y: 220)
        XCTAssertEqual(after.frame, before.frame.offsetBy(dx: -1512, dy: 220))
    }

    func testMissingNotchAvoidsTheMenuBar() {
        let screen = CGRect(x: 200, y: -900, width: 1440, height: 900)
        let desktop = CGRect(x: 200, y: -864, width: 1440, height: 840)
        for safeTop: CGFloat in [0, 32] {
            let island = IslandPlacement(screenFrame: screen, visibleFrame: desktop, safeTop: safeTop,
                                         leftArea: nil, rightArea: nil)
            XCTAssertEqual(island.baseSize, IslandStyle.fallbackSize)
            XCTAssertEqual(island.frame.midX, screen.midX)
            XCTAssertLessThanOrEqual(island.frame.maxY, desktop.maxY)
            XCTAssertLessThanOrEqual(island.frame.maxY, screen.maxY - safeTop)
        }
    }

    func testAutoHiddenMenuHasRoomToReappear() {
        let frame = CGRect(x: -1600, y: 0, width: 1600, height: 900)
        let island = IslandPlacement(screenFrame: frame, visibleFrame: frame, safeTop: 0,
                                     leftArea: .zero, rightArea: .zero, menuBarHeight: 24)
        XCTAssertEqual(island.frame.maxY, 876)
    }
}
