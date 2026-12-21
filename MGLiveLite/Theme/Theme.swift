import SwiftUI

// MARK: - 颜色
// 取色来源：原 MG Live 包的 Tab 动画（Lottie）主色 #F94239、充电模块绿色与浅灰渐变背景。

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1.0
        )
    }
}

enum Theme {
    // 品牌
    static let accent = Color(hex: 0xF94239)          // MG 红（选中态 / 主按钮）
    static let accentSoft = Color(hex: 0xFFECE9)
    /// 主按钮渐变（红 → 深红），与登录页品牌徽标一致
    static let accentGradient = LinearGradient(
        colors: [Color(hex: 0xFF6A5F), Theme.accent, Color(hex: 0xDC2E26)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    // 背景与文字
    static let bg = Color(hex: 0xF4F5F7)
    static let card = Color.white
    static let ink = Color(hex: 0x12151A)
    static let inkSecondary = Color(hex: 0x5E6572)
    static let tertiary = Color(hex: 0x9AA1AD)
    static let line = Color(hex: 0xEFF1F4)
    // 功能色
    static let green = Color(hex: 0x22C06B)
    static let greenSoft = Color(hex: 0xE6F8EE)
    static let amber = Color(hex: 0xFF9F0A)
    static let amberSoft = Color(hex: 0xFFF3E0)
    // 深色卡片
    static let graphite = Color(hex: 0x1A1D23)
    static let graphiteLight = Color(hex: 0x2A2F39)
}

// MARK: - 字体
// 原包内置字体：MiSans（中文正文）/ Saira（数字与英文）。随工程 Resources/Fonts 一起分发并注册。

extension Font {
    static func mg(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        if weight == .bold || weight == .heavy || weight == .black {
            return .custom("MiSans-Bold", size: size)
        }
        if weight == .semibold || weight == .medium {
            return .custom("MiSans-Demibold", size: size)
        }
        return .custom("MiSans-Regular", size: size)
    }

    static func digits(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        if weight == .bold || weight == .heavy || weight == .black {
            return .custom("Saira-Bold", size: size)
        }
        if weight == .medium || weight == .semibold {
            return .custom("Saira-Medium", size: size)
        }
        return .custom("Saira-Regular", size: size)
    }
}

// MARK: - 时间格式

enum MGTimestamp {
    private static func make(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = format
        return f
    }

    static let hm = make("HH:mm")
    static let mdhm = make("M月d日 HH:mm")
    static let full = make("yyyy年M月d日 HH:mm")

    /// 消息详情页 / 状态更新时间
    static func detail(_ date: Date) -> String { full.string(from: date) }

    /// 消息列表行：今天只显示时分，其余显示月日时分
    static func rowText(_ date: Date) -> String {
        Calendar.current.isDateInToday(date) ? hm.string(from: date) : mdhm.string(from: date)
    }

    /// 消息列表分组标题
    static func bucket(for date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "今天" }
        if cal.isDateInYesterday(date) { return "昨天" }
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: date), to: cal.startOfDay(for: Date())).day ?? 0
        if days <= 7 { return "近 7 天" }
        return "更早"
    }
}
