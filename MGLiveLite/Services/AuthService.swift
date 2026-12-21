import Foundation

// MARK: - 鉴权错误

enum AuthError: LocalizedError, Equatable {
    case invalidPhone
    case invalidCode
    case codeExpired
    case network
    case busy
    case carrierFailed

    var errorDescription: String? {
        switch self {
        case .invalidPhone:
            return "手机号格式错误，请输入 11 位中国大陆手机号"
        case .invalidCode:
            return "验证码错误，请检查后重新输入"
        case .codeExpired:
            return "验证码已失效，请重新获取"
        case .network:
            return "网络开小差了，请稍后重试"
        case .busy:
            return "操作进行中，请稍候"
        case .carrierFailed:
            return "本机号码一键登录失败，请改用短信验证码登录"
        }
    }
}

// MARK: - 鉴权服务协议

/// 登录相关能力抽象。当前为本地 Mock；接入真实网关时新增 `LiveAuthService` 实现同一协议即可（对应原包 `uais/1.0/mpOneClickLogin`、`uais/1.0/quickLoginByVcodeV2`、`user/1.0/loginV2` 等接口）。
protocol AuthService {
    /// 向手机号发送短信验证码
    func sendCode(to phone: String) async throws
    /// 手机号 + 验证码登录（未注册手机号自动注册）
    func login(phone: String, code: String) async throws -> UserSession
    /// 本机号码一键登录（Mock 为演示号码 138****8000）
    func oneClickLogin() async throws -> UserSession
}

// MARK: - 本地 Mock 实现

/// 本地 Mock：演示验证码固定为 `123456`，一键登录固定使用演示本机号码 `138****8000`。
final class MockAuthService: AuthService {
    static let demoCode = "123456"
    static let demoCarrierPhone = "13800008000"
    static let demoCarrierMasked = "138****8000"

    static func isValidPhone(_ phone: String) -> Bool {
        phone.range(of: "^1[3-9]\\d{9}$", options: .regularExpression) != nil
    }

    static func mask(_ phone: String) -> String {
        guard phone.count == 11 else { return phone }
        return "\(phone.prefix(3))****\(phone.suffix(4))"
    }

    func sendCode(to phone: String) async throws {
        try await Task.sleep(nanoseconds: 700_000_000)
        guard Self.isValidPhone(phone) else { throw AuthError.invalidPhone }
    }

    func login(phone: String, code: String) async throws -> UserSession {
        try await Task.sleep(nanoseconds: 900_000_000)
        guard Self.isValidPhone(phone) else { throw AuthError.invalidPhone }
        guard code == Self.demoCode else { throw AuthError.invalidCode }
        return Self.makeSession(phone: phone, method: .sms)
    }

    func oneClickLogin() async throws -> UserSession {
        try await Task.sleep(nanoseconds: 1_000_000_000)
        return Self.makeSession(phone: Self.demoCarrierPhone, method: .oneClick)
    }

    private static func makeSession(phone: String, method: LoginMethod) -> UserSession {
        let token = "mock_" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        return UserSession(
            id: UUID(),
            phone: phone,
            nickname: "MG 车主",
            token: token,
            loginMethod: method,
            loginAt: Date()
        )
    }
}
