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

    init(service: AuthService = MockAuthService(), defaults: UserDefaults = .standard) {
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

    func login(phone: String, code: String) async throws {
        guard !isAuthenticating else { throw AuthError.busy }
        isAuthenticating = true
        defer { isAuthenticating = false }
        let newSession = try await service.login(phone: phone, code: code)
        persist(newSession)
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
            nickname: "MG 车主",
            token: "",
            loginMethod: .liveToken,
            loginAt: Date()
        )
        persist(newSession)
    }

    /// 回到前台时校验会话是否过期（Mock 有效期为 7 天）
    func validateSession() {
        guard let current = session, current.isExpired else { return }
        logout()
    }

    // MARK: 持久化

    private func persist(_ newSession: UserSession) {
        if let data = try? JSONEncoder().encode(newSession) {
            defaults.set(data, forKey: Self.sessionKey)
        }
        // 只回填 11 位手机号；真实网关登录时 phone 存的是 userId
        if newSession.phone.count == 11 {
            defaults.set(newSession.phone, forKey: Self.lastPhoneKey)
        }
        session = newSession
    }
}
