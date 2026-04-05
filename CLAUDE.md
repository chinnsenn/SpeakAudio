# SpeakAudio - macOS menu-bar 按住说话即贴入的语音输入器
Swift Package Manager + AppKit + SwiftUI + AVFoundation + Speech + Carbon/HIToolbox。

<directory>
AppResources/ - 程序包元数据、图标底图与生成的 .iconset/.icns
Sources/ - 主代码树 (1子目录: SpeakAudio)
scripts/ - 辅助构建脚本、图标自动化切分工具
</directory>

<config>
Package.swift - SwiftPM 可执行目标与 macOS 14 约束
Makefile - build/run/install/clean、.app bundle 封装签名与 /Applications 稳定启动路径
</config>

法则: 极简·稳定·导航·版本精确 · [PROTOCOL]: 变更时同步文档
