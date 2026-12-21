import Foundation

// MARK: - 登录方式

enum LoginMethod: String, Codable {
    case sms = "短信验证码登录"
    case oneClick = "本机号码一键登录"
    case liveToken = "真实网关 Token"
}

// MARK: - 登录会话

/// 登录成功后的本地会话。持久化在 UserDefaults（Mock 环境；接真实网关时替换为 Keychain + 真实 token）。
struct UserSession: Codable, Equatable, Identifiable {
    let id: UUID
    /// 完整手机号（仅用于本机展示与 Mock 登录，不写入日志）
    let phone: String
    let nickname: String
    let token: String
    let loginMethod: LoginMethod
    let loginAt: Date

    /// 脱敏展示：138****8000；真实网关登录时 phone 存的是 userId（14 位数字 → 前 3 后 4）
    var maskedPhone: String {
        guard phone.count >= 8 else { return phone }
        return "\(phone.prefix(3))****\(phone.suffix(4))"
    }

    /// 头像占位文字（手机号后两位）
    var avatarText: String {
        String(phone.suffix(2))
    }

    /// Mock 会话有效期：7 天（与原 App 登录态刷新周期一致的演示值）
    var expiresAt: Date {
        loginAt.addingTimeInterval(7 * 24 * 3600)
    }

    var isExpired: Bool {
        Date() > expiresAt
    }
}
