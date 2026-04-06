# SpeakAudio

**SpeakAudio** 是一款专为 macOS 设计的极简、高效的“按住说话” (Push-to-Talk) 语音输入增强工具。它不仅提供流式的语音转文字功能，还集成 LLM (大语言模型) 进行语义纠错与格式优化，旨在为开发者提供完美的 "Vibe Coding" 体验。

---

## 核心特性

- **Fn 键物理触达**：原生监听 `Fn` / `Globe` 键，按下启动录音，松开自动完成。支持自定义快捷键。
- **Dynamic Notch 交互**：专为 MacBook Pro 刘海屏设计的动态交互。在非刘海屏上自动降级为精致的悬浮胶囊。
- **流式实时识别**：基于 Apple 原生 `Speech` 框架，低延迟、高精度，支持离线识别。
- **Vibe Coding 后处理**：集成 LLM (OpenAI / Anthropic / Ollama) 纠错引擎，自动修复术语、格式化编程指令、清理口语冗余。
- **直接粘贴注入**：无需手动复制粘贴，识别完成后自动模拟 `Cmd+V` 注入当前焦点输入框。
- **多模型舰队**：支持配置多个 LLM 服务（OpenAI, Anthropic, Ollama, LM Studio 等），灵活切换。

## 技术架构

项目遵循 **GEB (Godel, Escher, Bach) 分形文档系统协议**，确保代码与文档的绝对同构。

- **L1 项目宪法** (`/CLAUDE.md`): 全局导航与架构决策。
- **L2 模块地图** (`Sources/SpeakAudio/CLAUDE.md`): 模块职责与接口契约。
- **L3 文件契约**: 源代码头部的 `[INPUT] / [OUTPUT] / [POS]` 声明。

### 模块结构
- `App/`: AppKit 生命周期、菜单栏管理与会话编排。
- `Audio/`: `AVFoundation` 采集与 `Speech` 流式识别。
- `Input/`: 全局热键监听 (`Carbon`) 与输入源注入。
- `LLM/`: 多供应商请求合成与 Vibe Coding 提示词工程。
- `Overlay/`: 基于 `SwiftUI` 和 `DynamicNotchKit` 的视觉反馈层。
- `Settings/`: 基于 `SwiftUI` 的多维度配置界面。

## 快速开始

### 环境要求
- macOS 14.0+
- Xcode 15.0+ / Swift 5.10

### 编译与运行
项目使用 `Makefile` 管理构建流程：

```bash
# 克隆项目
git clone https://github.com/your-repo/SpeakAudio.git
cd SpeakAudio

# 构建并安装到 /Applications
make install

# 运行
make run
```

### 权限说明
首次运行需要授予以下权限：
1. **麦克风权限**：用于音频采集。
2. **语音识别权限**：用于 Apple Speech 引擎。
3. **辅助功能权限** (Accessibility) / **权限授予面板** (Screen Recording / Accessibility)：用于监听物理按键及执行粘贴注入。

## 配置建议

为了获得最佳的 **Vibe Coding** 体验，建议：
1. 在设置中配置一个高能力的 LLM (如 `Claude 3.5 Sonnet` 或 `GPT-4o`)。
2. 开启“自动纠错”功能。
3. 使用 `Fn` 键触发，享受类似系统原生的操作手感。

---

## 许可证
[MIT License](LICENSE)