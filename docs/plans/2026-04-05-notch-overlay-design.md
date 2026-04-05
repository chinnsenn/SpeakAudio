# Notch Overlay Design
> 2026-04-05 | SpeakAudio

## 目标

将现有底部胶囊 Overlay 迁移至 MacBook Pro 顶部刘海区域，
实现 Dynamic Island 风格的展开/收起交互。

---

## 决策记录

| 问题 | 决策 |
|---|---|
| 交互形态 | 纯展开式：idle 时刘海为原始黑色，SessionState 激活时向下展开 |
| 无刘海降级 | DynamicNotchKit 内置 floating 样式（菜单栏下方居中） |
| 展开内容 | 横版 HStack：波形球（左）+ 自适应文字（右），复用现有布局 |
| 展开宽度 | 自适应文字内容，以刘海中心为轴双向扩展，min 320pt / max 600pt |
| 实现方案 | DynamicNotchKit (SPM) + 手写 NSScreen+Notch extension |

---

## 架构

```
AppModel.SessionState          ← 单一真相源，不变
    ↓ render(state:)
NotchOverlayController         ← 新建，取代 OverlayPanelController
    ├── DynamicNotch           ← MrKai77/DynamicNotchKit, MIT
    └── OverlayViewModel       ← 不变，level + text 驱动视图
         ↓
    OverlayRootView            ← 复用，横版 HStack
         ├── SiriWaveformView  ← 复用，动态波形球
         └── Text              ← 复用
```

### 文件变更

| 文件 | 变更 |
|---|---|
| `Overlay/OverlayPanelController.swift` | **删除**，职责由 NotchOverlayController 接管 |
| `Overlay/NotchOverlayController.swift` | **新建**，封装 DynamicNotch 交互 |
| `Support/NSScreen+Notch.swift` | **新建**，多显示器安全的刘海几何扩展 |
| `Overlay/OverlayView.swift` | **不变** |
| `App/AppModel.swift` | **微调**：将 `overlay` 类型从 `OverlayPanelController` 改为 `NotchOverlayController` |
| `Package.swift` | **新增** DynamicNotchKit SPM 依赖 |

---

## 数据流

```
Fn↓  → beginCapture()
      → transition(.recording(text:level:))
      → render() → notchController.show(text:)
      → DynamicNotch.expand()           // spring 弹出，约 0.3s

实时  → update(level:) → OverlayViewModel.level
      → SwiftUI @Observable 驱动波形动画

Fn↑  → endCapture() → ... → transition(.idle)
      → render() → notchController.hide()
      → DynamicNotch.hide()             // 收缩回刘海
```

---

## 视图结构

### expanded 态（SessionState != .idle）

```
        ┌─────────────────────┐
        │      刘海黑区        │  ← 物理刘海，约200pt宽
        └─────────────────────┘
              ↕ spring 动画
┌───────────────────────────────────────┐
│  🌀   正在聆听…                        │  ← min 320pt / max 600pt
└───────────────────────────────────────┘
  ↑ 以刘海中心为轴，左右均等扩展
```

布局复用现有 OverlayRootView：
- 左：SiriWaveformView (32×32pt)
- 右：Text，宽度由 measuredWidth(for:) 计算，padding 20pt

### idle 态

刘海保持原始黑色，不渲染任何内容（DynamicNotchKit 自动处理）。

---

## 多显示器处理

**策略：跟随主显示器（`NSScreen.main`）**

- `NSScreen.main` 是系统设置中用户指定的「主显示器」（含菜单栏的那块屏）
- 主显示器有刘海 → 显示在刘海区域
- 主显示器无刘海（外接 4K / Mac mini）→ DynamicNotchKit 自动降级为 floating（菜单栏下方居中）

这符合用户直觉：用户把哪块屏设为主屏，overlay 就跟着走，而不是强制绑定到内置屏。

```swift
// NSScreen+Notch.swift
// Inspired by NotchDrop © 2024 秋星桥, MIT License
extension NSScreen {
    var notchSize: CGSize {
        guard safeAreaInsets.top > 0 else { return .zero }
        let leftW  = auxiliaryTopLeftArea?.width ?? 0
        let rightW = auxiliaryTopRightArea?.width ?? 0
        guard leftW > 0, rightW > 0 else { return .zero }
        return CGSize(
            width:  frame.width - leftW - rightW,
            height: safeAreaInsets.top
        )
    }

    var hasNotch: Bool { notchSize != .zero }

    // 目标屏：主显示器（用户在系统偏好中设定，含菜单栏）
    // 注意：NSScreen.main 在主显示器切换时会自动更新
    static var target: NSScreen? { NSScreen.main }
}
```

---

## License 合规

| 来源 | License | 使用方式 | 合规动作 |
|---|---|---|---|
| DynamicNotchKit (MrKai77) | MIT | SPM，不修改源码 | Package.resolved 自动保留 copyright |
| NSScreen 几何逻辑 (NotchDrop, Lakr233) | MIT | 参考逻辑手写 NSScreen+Notch.swift | 文件头注明 "Inspired by NotchDrop © 2024 秋星桥, MIT" |

---

## 验证计划

1. 编译通过，无 warning
2. 有刘海 MacBook Pro（单屏）：Fn 按下 → 刘海展开，Fn 松开 → 收缩
3. 无刘海设备（Intel / Mac mini）：floating 样式出现在菜单栏下方居中
4. 外接显示器为「主显示器」时：overlay 显示在外接屏菜单栏下方（floating）
5. 内置屏为「主显示器」+ 外接屏接入：overlay 显示在内置屏刘海区
6. 文字变化时宽度动画正常（animateResize 等效行为）
