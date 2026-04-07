# SpeakAudio

**SpeakAudio** 是一款专为 macOS 设计的极简、高效的“按住说话”语音输入增强工具。按下热键开始录音，松开立即停止，识别结果可直接注入当前输入框；如果启用 LLM，还会在插入前做一轮轻量语义纠错与术语清洗，适合写代码、写命令和高频文本输入。

---

## 核心特性

- **全系统热键触发**：支持组合键、自定义独立热键，以及原生 `Fn` / `Globe` 键；按下即录，松开即停。
- **屏幕感知的刘海 Overlay**：不再依赖 `DynamicNotchKit`，当前使用自研 `NotchWindowController + NotchGeometry` 渲染顶部 Overlay；在刘海屏默认贴合物理刘海宽度，文本变长时先横向扩展，再逐步增高；当外接屏被设为系统主显示器时，Overlay 会跟随显示在外接屏的中上方。
- **实时语音识别**：基于 Apple `Speech` + `AVFoundation`，支持流式转写、实时电平波形，以及 Voice Processing 音频前处理。
- **稳定的识别会话**：录音、停止、取词快照与文本注入已经拆成更清晰的原子步骤，降低热键抖动和状态串扰。
- **多供应商 LLM 校正**：支持 OpenAI、Anthropic、Ollama、LM Studio 等端点配置，可切换服务并在插入前做文本润色。
- **直接注入当前输入框**：借助辅助功能权限，将最终结果直接粘贴到当前焦点位置。

## 技术架构

项目遵循 **GEB (Godel, Escher, Bach) 分形文档系统协议**，确保代码结构与语义文档的绝对同构。

- **L1 项目宪法** ([CLAUDE.md](CLAUDE.md)): 全局架构设计原则与技术栈地图。
- **L2 模块地图** ([Sources/SpeakAudio/CLAUDE.md](Sources/SpeakAudio/CLAUDE.md)): 各子模块间职责边界与接口契约。
- **L3 文件契约**: 每一处源代码头部的 `[INPUT] / [OUTPUT] / [POS]` 声明。

### 模块职责
- `App/`: 驱动“线性原子会话”状态机、AppKit 菜单栏与窗口调度。
- `Audio/`: `AVFoundation` 实时采样及 `Speech` 引擎驱动，含平滑音量电平渲染逻辑。
- `Input/`: `Carbon` 事件监听器、组合热键拦截（Hotkey Monitor）与全系统文字注入。
- `LLM/`: 统一的服务合成接口，包含各家 API 协议适配与 Vibe Coding 提示词模板。
- `Overlay/`: 基于 `AppKit + SwiftUI` 的顶部视觉反馈层，使用自定义窗口、屏幕几何与 Canvas 动画实现刘海贴边效果。
- `Settings/`: 基于 `SwiftUI` 的多维度配置面板，支持热键自定义录制与 LLM 认证管理。
- `Support/`: 提供 `Observation` 驱动的配置持久化、热键模型、屏幕刘海几何与权限分析。

## 最近更新

以下内容根据最近 15 个提交整理，已经反映到当前代码：

- **Overlay 重构**：移除 `DynamicNotchKit`，改为自定义 `NotchWindow`、`NotchWindowController` 和 `NotchGeometry`，提升刘海区域的几何精度、屏幕切换适配与顶部贴边表现。
- **主屏跟随修复**：Overlay 现在优先绑定系统主显示器；外接屏被设为主屏后，顶部窗口会正确显示到外接屏而不是继续停留在内建屏。
- **热键系统重构**：用 `HotkeyMonitor` 取代旧的 `FnKeyMonitor`，支持更完整的自定义热键录制与状态处理。
- **识别链路稳定性优化**：语音识别停止逻辑改为立即返回文本快照，热键状态与识别会话被重新整理，降低录音中断和结果串线风险。
- **语音输入前处理增强**：音频链路加入 Voice Processing，改善口述场景下的输入质量。
- **LLM 配置能力扩展**：支持多供应商与多端点配置，设置界面可以管理服务、凭据和启用状态。
- **请求组装简化**：`LLMRequestComposer` 最近两轮都做了瘦身，提示词与请求体构造更直接，维护成本更低。
- **设置界面持续重做**：从标签页演进到 `NavigationSplitView` 风格，热键录制与 LLM 配置入口更集中。
- **视觉层更新**：Overlay 采用流体背景、实时波形与更稳定的自适应布局，去掉了已废弃的主题选择配置。

## 快速开始

### 系统要求
- macOS 14.0+ (Sonoma) 
- Xcode 15.0+ / Swift 5.10
- 全系统 **辅助功能 (Accessibility)** 权限 (用于按键监听与文本注入)

### 编译与安装
项目使用 `Makefile` 实现工程化的构建交付流程：

```bash
# 克隆仓库
git clone https://github.com/your-username/SpeakAudio.git
cd SpeakAudio

# 自动化构建并安装到 /Applications
make install

# 仅构建
make build

# 运行应用
make run
```

首次运行请在 macOS 中授予以下权限：

- **辅助功能 (Accessibility)**：用于全局热键监听与文本注入
- **麦克风**：用于采集语音
- **语音识别**：用于 Apple `Speech` 转写

## 配置指引

为了达到更顺手的使用体验，建议：

1. **先录一个顺手的热键**：在设置中配置你最自然的一组热键，避免误触。
2. **按需启用 LLM**：如果你更在意延迟，可以只用原生转写；如果你更在意术语和格式，再启用 LLM 校正。
3. **本地模型优先低延迟**：`Ollama` / `LM Studio` 更适合快速本地纠错；云端模型更适合追求语言质量。
4. **先验证权限状态**：如果热键无反应或无法注入文本，优先检查辅助功能权限是否仍然有效。

## 开源参考与致谢

SpeakAudio 当前不依赖第三方 Swift Package 运行时库，但部分实现思路参考了开源项目。为符合开源协议与溯源要求，说明如下：

- **NotchDrop**：当前仓库中的刘海几何计算与顶部 Overlay 设计参考了 NotchDrop 的公开实现思路，尤其是 `NSScreen` 刘海尺寸推导相关做法。对应位置见 [Sources/SpeakAudio/Support/NSScreen+Notch.swift](/Users/chinnsenn/Developments.localized/XcodeProjects/SpeakAudio/Sources/SpeakAudio/Support/NSScreen+Notch.swift) 与 [Sources/SpeakAudio/Overlay/NotchWindowController.swift](/Users/chinnsenn/Developments.localized/XcodeProjects/SpeakAudio/Sources/SpeakAudio/Overlay/NotchWindowController.swift) 中的注释说明。该参考项目采用 `MIT License`，因此本仓库在保留来源说明的前提下进行吸收与改写。
- **DynamicNotchKit**：项目在历史提交中曾短暂使用 `DynamicNotchKit` 做刘海交互验证，相关尝试可见提交 `f8bd7ff`；自提交 `46dafc6` 起已完全移除，不属于当前分发产物的一部分。README 在此保留这段历史说明，是为了让代码演进与开源来源保持可追溯，而不是声明当前仍然链接该库。

如果你继续引入新的开源代码、复制关键实现，或保留可识别的派生片段，建议同步补充：

- 项目名称与仓库地址
- 采用的许可证类型
- 参考或派生的大致范围
- 对应到本仓库中的文件路径

---

## 许可证
[MIT License](LICENSE)
