import Foundation

// MARK: - 登录态仓库

/// 登录态 & 鉴权动作。登录态持久化到 UserDefaults，重启 App 自动恢复；退出登录时清除。
@MainActor
final class AuthStore: ObservableObject {

    @Published private(set) var session: UserSession?
    @Published private(set) var isAuthenticating = false

    private let service: AuthService
    private let defaults: UserDefaults

    private static let sessionKey = "mglive.auth.session.v1"
    private static let lastPhoneKey = "mglive.auth.lastPhone.v1"

    /// 默认对接原版 MG Live 真实账号网关；预览 / 演示可显式传入 `MockAuthService()`。
    init(service: AuthService = LiveAuthService(), defaults: UserDefaults = .standard) {
        self.service = service
        self.defaults = defaults

        if let data = defaults.data(forKey: Self.sessionKey),
           let saved = try? JSONDecoder().decode(UserSession.self, from: data),
           !saved.isExpired {
            self.session = saved
        } else {
            defaults.removeObject(forKey: Self.sessionKey)
        }
    }

    var isLoggedIn: Bool { session != nil }

    /// App 内是否支持发送短信验证码（真实模式为 false，需在原版 MG Live 获取）
    var canSendCode: Bool { service.canSendCode }
    /// 是否演示模式（Mock）
    var isDemoMode: Bool { service.isDemoMode }
    /// 演示验证码（真实模式为 nil）
    var demoVerificationCode: String? { service.demoVerificationCode }

    /// 上一次登录使用的手机号（用于回填输入框）
    var lastPhone: String {
        defaults.string(forKey: Self.lastPhoneKey) ?? ""
    }

    // MARK: 鉴权动作

    func sendCode(to phone: String) async throws {
        guard !isAuthenticating else { throw AuthError.busy }
        isAuthenticating = true
        defer { isAuthenticating = false }
        try await service.sendCode(to: phone)
    }

    /// 手机号 + 验证码登录。
    /// - Parameter connectLive: 真实登录拿到 token / userId 后、写入登录态之前调用（用于连接真实车况）；
    ///   若连接失败会抛错，不会留下「已登录但数据是 Mock」的半成品状态。
    @discardableResult
    func login(
        phone: String,
        code: String,
        connectLive: ((UserSession) async throws -> Void)? = nil
    ) async throws -> UserSession {
        guard !isAuthenticating else { throw AuthError.busy }
        isAuthenticating = true
        defer { isAuthenticating = false }
        let newSession = try await service.login(phone: phone, code: code)
        if !newSession.token.isEmpty, let userId = newSession.userId, !userId.isEmpty,
           let connectLive {
            try await connectLive(newSession)
        }
        persist(newSession)
        return newSession
    }

    func loginWithOneClick() async throws {
        guard !isAuthenticating else { throw AuthError.busy }
        isAuthenticating = true
        defer { isAuthenticating = false }
        let newSession = try await service.oneClickLogin()
        persist(newSession)
    }

    func logout() {
        session = nil
        defaults.removeObject(forKey: Self.sessionKey)
    }

    /// 真实网关 token 校验通过后建立会话（token 本身由 GarageStore 单独保存在本机，不写进 UserSession；退出时一并清除）
    func loginAsLiveUser(userId: String) {
        let newSession = UserSession(
            id: UUID(),
            phone: userId,
            userId: userId,
            nickname: "MG 车主",
            token: "",
            loginMethod: .liveToken,
            loginAt: Date()
        )
        persist(newSession)
    }

    /// 回到前台时校验会话是否过期（真实会话按服务端 expiry_time，Mock 按 7 天）
    func validateSession() {
        guard let current = session, current.isExpired else { return }
        logout()
    }

    // MARK: 持久化

    private func persist(_ newSession: UserSession) {
        if let data = try? JSONEncoder().encode(newSession) {
            defaults.set(data, forKey: Self.sessionKey)
        }
        // 只回填 11 位手机号；粘贴 token 登录时 phone 存的是 userId
        if newSession.phone.count == 11 {
            defaults.set(newSession.phone, forKey: Self.lastPhoneKey)
        }
        session = newSession
    }
}
