/**
 * [INPUT]: 依赖 Foundation 的 Locale 与 Codable 支持
 * [OUTPUT]: 对外提供 AppLanguage 枚举、菜单标题与 Speech locale
 * [POS]: Support 的语言真相源，被转录服务、菜单栏与设置共同消费
 * [PROTOCOL]: 变更时更新此头部，然后检查 CLAUDE.md
 */

import Foundation

enum AppLanguage: String, CaseIterable, Codable, Identifiable {
    case zhCN = "zh-CN"
    case enUS = "en-US"
    case zhTW = "zh-TW"
    case jaJP = "ja-JP"
    case koKR = "ko-KR"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .zhCN:
            "简体中文"
        case .enUS:
            "English"
        case .zhTW:
            "繁體中文"
        case .jaJP:
            "日本語"
        case .koKR:
            "한국어"
        }
    }

    var locale: Locale {
        Locale(identifier: rawValue)
    }
}
