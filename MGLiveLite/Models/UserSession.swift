import Foundation

// MARK: - 登录方式

enum LoginMethod: String, Codable {
    case sms = "短信验证码登录"
    case oneClick = "本机号码一键登录"
    case liveToken = "真实网关 Token"
}

// MARK: - 登录会话

/// 登录成功后的本地会话。持久化在 UserDefaults（只保存在本机，不写入日志）。
struct UserSession: Codable, Equatable, Identifiable {
    let id: UUID
    /// 完整手机号（用于本机展示；真实网关登录时为登录手机号）
    let phone: String
    /// 后端口径的账号 userId（真实登录返回；粘贴 token 登录时也写入）
    let userId: String?
    let nickname: String
    let token: String
    let loginMethod: LoginMethod
    let loginAt: Date
    /// 服务端返回的过期时间（`expiry_time` 毫秒）；为空时按 7 天本地有效期处理
    let expiryDate: Date?

    init(
        id: UUID = UUID(),
        phone: String,
        userId: String? = nil,
        nickname: String,
        token: String,
        loginMethod: LoginMethod,
        loginAt: Date,
        expiryDate: Date? = nil
    ) {
        self.id = id
        self.phone = phone
        self.userId = userId
        self.nickname = nickname
        self.token = token
        self.loginMethod = loginMethod
        self.loginAt = loginAt
        self.expiryDate = expiryDate
    }

    /// 脱敏展示：138****8000；粘贴 token 登录时 phone 存的是 userId（14 位数字 → 前 3 后 4）
    var maskedPhone: String {
        guard phone.count >= 8 else { return phone }
        return "\(phone.prefix(3))****\(phone.suffix(4))"
    }

    /// 头像占位文字（手机号后两位）
    var avatarText: String {
        String(phone.suffix(2))
    }

    /// 有效期：优先用服务端 `expiry_time`，没有则按 7 天本地有效期
    var expiresAt: Date {
        expiryDate ?? loginAt.addingTimeInterval(7 * 24 * 3600)
    }

    var isExpired: Bool {
        Date() > expiresAt
    }
}
