# SpeakAudio

**SpeakAudio** 是一款专为 macOS 设计的极简、高效的“按住说话” (Push-to-Talk) 语音输入增强工具。它不仅提供流式的语音转文字功能，还集成 LLM (大语言模型) 舰队进行语义纠错与格式优化，旨在为开发者提供完美的 **"Vibe Coding"** 体验。

---

## 核心特性

- **全系统热键触发**：原生监听物理按键（支持修饰键组合、独立热键以及原生的 `Fn`/`Globe` 键），按下即录，松开即停。
- **Dynamic Notch 交互**：针对 MacBook Pro (Notch) 设计的灵动反馈。在非刘海屏上自动降级为精致的悬浮胶囊，支持实时波形反馈。
- **流式实时识别**：基于 Apple 原生 `Speech` 框架，低延迟、高精度，支持离线识别，免去隐私泄露风险。
- **多模型舰队 (LLM Fleet)**：集成主流 LLM 供应商。支持 OpenAI / Anthropic / Ollama / LM Studio 等多端点配置，秒级切换纠错引擎。
- **Vibe Coding 后处理**：专为编程设计的 Prompt 工程。自动识别并标记代码块、修正术语命名、清理多余虚词，输出精准的指令。
- **原子化直接注入**：利用 Accessibility 权限实现结果的“一键直达”，转录完成后自动模拟粘贴 (`Cmd+V`) 到当前焦点输入框。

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
- `Overlay/`: 基于 `SwiftUI` 和 `DynamicNotchKit` 的视觉反馈层，包含高性能 Canvas 动画。
- `Settings/`: 基于 `SwiftUI` 的多维度配置面板，支持热键自定义录制与 LLM 认证管理。
- `Support/`: 提供 `Observation` 驱动的配置持久化 (AppSettings)、热键模型及权限分析。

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

# 运行应用
make run
```

## 配置指引

为了达到最顶级的 **Vibe Coding** 沉浸感，建议：
1. **录制全局热键**：在“设置 - 通用”中选择一个你顺手的组合键（或保留默认的 `Fn`）。
2. **配置 LLM 服务**：在“设置 - 校正”中添加你的供应商凭据。如果你追求速度，推荐使用本地 `Ollama` 或 `LM Studio`；若追求精度，推荐 `Claude 3.5 Sonnet`。
3. **开启智能优化**：启用开关后，程序将通过 LLM 处理 STT 原生结果，为你自动添加 Markdown 格式并修正技术术语。

---

## 许可证
[MIT License](LICENSE)