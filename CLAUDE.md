# SpeakAudio - macOS menu-bar 按住说话即贴入的语音输入器
Swift Package Manager + AppKit + SwiftUI + AVFoundation + Speech + Carbon/HIToolbox。

<directory>
AppResources/ - App bundle 元数据与运行时资源 (0子目录)
Sources/ - 主代码树 (1子目录: SpeakAudio)
</directory>

<config>
Package.swift - SwiftPM 可执行目标与 macOS 14 约束
Makefile - build/run/install/clean、.app bundle 封装签名与 /Applications 稳定启动路径
</config>

法则: 极简·稳定·导航·版本精确
