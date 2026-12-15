# NotchIsland V1

在屏幕顶端，实体刘海两边各多出一小段黑色。单击它，轮廓会向两侧和下方轻轻放大，再回到原位。鼠标只经过时，轮廓保持不动。V1 只做这个交互，暂时没有倒计时和媒体控制。

## 第一次体验

1. 在 Finder 中打开「桌面 → NotchIsland → dist」，双击 **NotchIsland.app**。启动后直接看屏幕顶部。应用没有普通窗口、Dock 图标或额外的菜单栏图标。
2. 点击**实体刘海左侧或右侧的黑色延伸部分**，也可以点击下沿。摄像头所在的实体部分没有可显示的像素。系统没有提供刘海信息时，点击主屏菜单栏下方的黑色小标签。
3. 在同一处点右键，选择 **退出 NotchIsland**。触控板可用双指点按。若找不到退出入口，可在「活动监视器」搜索 `NotchIsland`，选中进程后点停止并选择「退出」。

应用目标系统为 macOS 14 及以上。它只在本机运行，无第三方依赖，不上传数据，也无需开启辅助功能、屏幕录制、摄像头或通知权限。

## 用 Xcode 试改一个数字

先退出从 Finder 启动的版本，避免两个面板重叠。按键中的 `⌘` 是 Command 键。

1. 双击 [NotchIsland.xcodeproj](NotchIsland.xcodeproj)，在工具栏选择 `NotchIsland` 和 `My Mac`。按 `⌘R` 编译并运行，先观察默认宽度。
2. 回到 Xcode，按 `⌘.` 停止运行。打开 [IslandView.swift](NotchIsland/IslandView.swift)，找到第 6 行的 `static let extraWidth: CGFloat = 32`，把 `32` 改为 `48`。
3. 按 `⌘R` 再运行。在本机 185 pt 宽的刘海上，默认宽度会从 217 变成 233 pt，左右各多出 8 pt。试完可按 `⌘.`，把数值改回 `32` 并保存。
4. 按 `⌘U` 运行测试，在 Xcode 的测试导航器中查看结果。测试会短暂显示一个真实面板，期间请保持桌面解锁，避免用其他窗口覆盖刘海。

`⌘R` 运行 Xcode 新编译的调试版。要把修改带到 Finder 中的 `dist/NotchIsland.app`，请执行下方的本地打包步骤。

## 按一次点击的顺序读代码

| 文件 | 先看哪里 | 负责什么 |
| --- | --- | --- |
| [NotchIslandApp.swift](NotchIsland/NotchIslandApp.swift) | 第 18 行 `applicationDidFinishLaunching` | 启动时让窗口控制器显示灵动岛。 |
| [IslandWindowController.swift](NotchIsland/IslandWindowController.swift) | 第 62 行 `show()`，再看第 4 行 `IslandPlacement` | 选择内建刘海屏，计算顶部位置，屏幕变化时复用同一个面板。 |
| [IslandView.swift](NotchIsland/IslandView.swift) | 第 55 行 `onTapGesture`、第 70 行 `playFeedback()` | SwiftUI 绘制纯黑轮廓并处理点击。第 56 行的 `contextMenu` 提供右键退出。 |

AppKit 的 `NSScreen` 提供刘海左右可用区域和顶部安全区。`NSPanel` 让窗口能贴住物理顶边，并能在别的应用处于前台时响应点击。`NSHostingView` 把 SwiftUI 画出的轮廓放进这个面板。整个项目只有三个应用源码文件。

本机的中央间隙为 185 × 32 pt，默认轮廓为 217 × 38 pt。点击后约为 234.36 × 42 pt，顶部与中心保持不动。外层透明画布为 236 × 42 pt，给动画留出空间。连点会重新安排恢复时间，尺寸始终从默认值计算。

## 外观参数

[IslandView.swift](NotchIsland/IslandView.swift) 顶部的 `IslandStyle` 集中了参数。尺寸单位是 macOS 的逻辑点（pt），时间单位是秒。一次完整的动画约 0.40 秒。

| 行 | 参数 | 默认值 | 效果 |
| --- | --- | --- | --- |
| 6 | `extraWidth` | 32 | 左右合计增加的宽度，每边 16 pt |
| 7 | `extraHeight` | 6 | 刘海下方多出的高度 |
| 8 | `fallbackSize` | 84 × 12 | 没有刘海信息时的小标签尺寸 |
| 9 | `bottomCornerRadius` | 14 | 下方两个角的圆润程度 |
| 10 | `topTransition` | 2 | 顶部两侧向内过渡的距离 |
| 11 | `expansionScale` | 1.08 | 点击后宽度增加 8% |
| 12 | `expansionHeight` | 4 | 点击后向下增加的高度 |
| 13 | `expansionDuration` | 0.15 | 放大用时 |
| 14 | `recoveryDuration` | 0.25 | 恢复用时 |

## 用终端测试和打包

以下命令适用于本机的 Apple 芯片 Mac，需安装完整的 Xcode。运行前先退出已有的 NotchIsland。构建缓存放在 Xcode 的 DerivedData 目录，避免桌面的文件同步服务给构建产物附加 Finder 信息。

在「终端」中执行以下命令运行测试，看到 `TEST SUCCEEDED` 表示测试通过。

```sh
cd ~/Desktop/NotchIsland
xcodebuild -project NotchIsland.xcodeproj -scheme NotchIsland \
  -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath ~/Library/Developer/Xcode/DerivedData/NotchIslandLocal \
  -parallel-testing-enabled NO test
```

要更新可独立运行的应用，先构建 Release 版。看到 `BUILD SUCCEEDED` 后，在同一个终端中继续。

```sh
cd ~/Desktop/NotchIsland
xcodebuild -project NotchIsland.xcodeproj -scheme NotchIsland \
  -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath ~/Library/Developer/Xcode/DerivedData/NotchIslandLocal \
  -configuration Release build
```

先对原始构建做严格校验。看到 `valid on disk` 和 `satisfies its Designated Requirement` 后再打包。

```sh
islandApp=~/Library/Developer/Xcode/DerivedData/NotchIslandLocal/Build/Products/Release/NotchIsland.app
codesign --verify --deep --strict --verbose=2 "$islandApp"
```

把应用和压缩包放进 `dist`，校验桌面副本并启动：

```sh
mkdir -p dist
ditto --norsrc --noextattr "$islandApp" dist/NotchIsland.app
ditto -c -k --norsrc --noextattr --keepParent "$islandApp" dist/NotchIsland.zip
codesign --verify --deep --verbose=2 dist/NotchIsland.app
open dist/NotchIsland.app
```

此机的桌面会重新附加 `com.apple.FinderInfo`，因此对桌面副本加 `--strict` 会报错。要独立复查 ZIP，可在同一终端中执行：

```sh
islandCheckDir=$(mktemp -d)
ditto -x -k dist/NotchIsland.zip "$islandCheckDir"
codesign --verify --deep --strict --verbose=2 "$islandCheckDir/NotchIsland.app"
```

工程采用本地临时签名（ad hoc），适合在这台 Mac 上运行。`codesign` 校验应用包的签名完整性。本版没有使用 Developer ID 签名或提交 Apple 公证，复制到其他 Mac 可能受到系统拦截。可以在目标 Mac 上用源码重新构建。

## 如何验收

[PlacementTests.swift](NotchIslandTests/PlacementTests.swift) 用屏幕样例检查布局。[PanelTests.swift](NotchIslandTests/PanelTests.swift) 在应用内发送鼠标事件，检查系统识别到的可点击范围、面板位置和退出菜单。实测结果和需要亲自操作的项目见[验收记录](验收记录.md)。
