import Foundation
import Darwin

// MARK: - 鉴权错误

enum AuthError: LocalizedError, Equatable {
    case invalidPhone
    case invalidCode
    case codeExpired
    case network
    case busy
    case carrierFailed
    case sendCodeUnavailable
    case sendCodeFailed
    case captchaCancelled
    case captchaTimeout
    case captchaFailed(String)
    case server(String)
    case invalidResponse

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
            return "复刻版未接入运营商一键登录，请使用手机号验证码登录"
        case .sendCodeUnavailable:
            return "当前环境不支持在 App 内发送验证码，请先在原版 MG Live 获取验证码，再回到这里填写"
        case .sendCodeFailed:
            return "发送验证码失败，请稍后重试"
        case .captchaCancelled:
            return "已取消图形验证，验证码未发送"
        case .captchaTimeout:
            return "图形验证超时，请重试"
        case .captchaFailed(let message):
            return message
        case .server(let message):
            return message
        case .invalidResponse:
            return "登录响应异常，请稍后重试"
        }
    }
}

// MARK: - 鉴权服务协议

/// 登录相关能力抽象。默认实现为 `LiveAuthService`（对接原版 MG Live 账号网关）；
/// 本地预览 / 演示可传入 `MockAuthService`（验证码固定 123456）。
protocol AuthService {
    /// 是否支持在 App 内发送短信验证码（通过内置网易易盾 SDK 取 `NECaptchaValidate` 后直连发码接口）
    var canSendCode: Bool { get }
    /// 是否为演示模式（决定界面是否展示演示验证码 / 一键登录文案）
    var isDemoMode: Bool { get }
    /// 演示模式下自动填入的验证码；真实模式为 nil
    var demoVerificationCode: String? { get }

    /// 向手机号发送短信验证码
    func sendCode(to phone: String) async throws
    /// 手机号 + 验证码登录（未注册手机号自动注册）
    func login(phone: String, code: String) async throws -> UserSession
    /// 本机号码一键登录
    func oneClickLogin() async throws -> UserSession
}

extension AuthService {
    var canSendCode: Bool { true }
    var isDemoMode: Bool { false }
    var demoVerificationCode: String? { nil }
}

// MARK: - 真实账号网关实现

/// 对接原版 MG Live 账号网关 `https://capi-pv.saicmotor.com/app-mp/`。
///
/// 2026-12-26 抓包 + 原版 2.3.1（已解密 IPA）逆向：
/// - 发送验证码：`POST uais/1.1/graphicVerificationV2`，`data=<urlencoded pretty JSON>`，字段：
///   `NECaptchaValidate`（网易易盾 token）、`captchaId`（`b4800c43901c4113856a95938560ae0a`）、
///   `brandCode: 2`、`mobilePhone`（`RMHelper -encryptText:error:`：`URLEncode(base64(IV‖AES-128-CBC/PKCS7(手机号)))`，
///   密钥 `RMR3mP1qR7xL2nVz`）。请求头带 `Sign`：`base64url(HMAC-SHA256("7348a8950be64ed280e88ce9",
///   sorted(["/app-mp/uais/1.1/graphicVerificationV2", timestamp, dataJSON, "mgapp"]).joined()))`
///   与 `X-Saic-Security-Version: v1`；成功返回 `data.send == "true"`。
/// - 验证码登录：`POST uais/1.0/quickLoginByVcodeV2`，body 为 `data=<urlencoded JSON>`（明文），
///   返回 `data.loginData.token` / `user_id` / `expiry_time`（毫秒）；实测不校验 `Sign` 头。
struct LiveAuthService: AuthService {
    let canSendCode = true
    let isDemoMode = false
    var demoVerificationCode: String? { nil }

    private let baseURL = "https://capi-pv.saicmotor.com/app-mp/"
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func sendCode(to phone: String) async throws {
        guard MockAuthService.isValidPhone(phone) else { throw AuthError.invalidPhone }
        AuthDiagnostics.shared.log("发码: 开始 phone=\(MockAuthService.mask(phone))")
        // ① 网易易盾图形验证（原版 MGSafetyAuth 同款 captchaId / 10s 超时）→ NECaptchaValidate
        let validate = try await YiDunCaptcha.shared.fetchValidate()
        AuthDiagnostics.shared.log("发码: 易盾通过 validate 长度=\(validate.count) 前缀=\(validate.prefix(28))")
        // ② 加密手机号 + 调发码接口
        try await graphicVerification(phone: phone, validate: validate)
    }

    /// `POST uais/1.1/graphicVerificationV2`
    private func graphicVerification(phone: String, validate: String) async throws {
        let path = "uais/1.1/graphicVerificationV2"
        let timestamp = LiveAPIClient.millisecondTimestamp()
        let encryptedPhone = try MGLoginCrypto.encryptPhone(phone)
        let payload: [String: Any] = [
            "NECaptchaValidate": validate,
            "brandCode": 2,
            "mobilePhone": encryptedPhone,
            "captchaId": YiDunCaptcha.captchaId
        ]
        guard let jsonData = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted]) else {
            throw AuthError.invalidResponse
        }
        let jsonString = String(decoding: jsonData, as: UTF8.self)
        let sign = MGLoginCrypto.sign(path: "/app-mp/" + path, timestamp: timestamp, json: jsonString)
        let encodedForm = "data=" + LiveAPIClient.formEncode(jsonString)
        guard let url = URL(string: baseURL + path) else { throw AuthError.network }
        AuthDiagnostics.shared.log("发码: POST \(path) 密文手机号长度=\(encryptedPhone.count) 请求体长度=\(encodedForm.count)")

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.httpBody = encodedForm.data(using: .utf8)
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        request.setValue("zh-cn", forHTTPHeaderField: "Accept-Language")
        request.setValue("mgapp", forHTTPHeaderField: "App-Type")
        request.setValue("2", forHTTPHeaderField: "Brandcode")
        request.setValue("MG", forHTTPHeaderField: "Channelid")
        request.setValue("ehs", forHTTPHeaderField: "Model")
        request.setValue("iOS", forHTTPHeaderField: "Os")
        request.setValue(Self.osVersion, forHTTPHeaderField: "Osversion")
        request.setValue("2.2.9", forHTTPHeaderField: "Versioncode")
        request.setValue("MGProject_PD/2.2.9 (iPhone; iOS \(Self.osVersion); Scale/3.00)", forHTTPHeaderField: "User-Agent")
        request.setValue("App", forHTTPHeaderField: "X-Client-Id")
        request.setValue("v1", forHTTPHeaderField: "X-Saic-Security-Version")
        request.setValue(Self.uuid, forHTTPHeaderField: "Uuid")
        request.setValue(timestamp, forHTTPHeaderField: "Timestamp")
        request.setValue(sign, forHTTPHeaderField: "Sign")
        request.setValue("T", forHTTPHeaderField: "Watch-Man-Check-Flag")
        request.setValue("IOS", forHTTPHeaderField: "Watch-Man-Check-Type")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            AuthDiagnostics.shared.log("发码: 网络错误 \(error.localizedDescription)")
            throw AuthError.network
        }
        let bodyText = String(decoding: data.prefix(400), as: UTF8.self)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? -1
            AuthDiagnostics.shared.log("发码: HTTP \(status) \(bodyText)")
            throw AuthError.sendCodeFailed
        }
        AuthDiagnostics.shared.log("发码: HTTP \(http.statusCode) 响应 \(bodyText)")
        guard let raw = try? JSONSerialization.jsonObject(with: data),
              let object = raw as? [String: Any] else {
            throw AuthError.invalidResponse
        }
        if let err = object["err_resp"] as? [String: Any] {
            let code = LiveAPIClient.text(err["code"]) ?? ""
            let message = (err["msg"] as? String) ?? (err["desc"] as? String) ?? "发送验证码失败，请稍后重试"
            throw AuthError.server(code.isEmpty ? message : "\(message)（\(code)）")
        }
        if let dataObject = object["data"] as? [String: Any] {
            let send = LiveAPIClient.text(dataObject["send"]) ?? ""
            if send == "true" || send == "1" { return }
            throw AuthError.server("发码接口未确认发送（send=\(send.isEmpty ? "空" : send)）")
        }
        throw AuthError.server("发码响应异常：\(bodyText)")
    }

    func login(phone: String, code: String) async throws -> UserSession {
        guard MockAuthService.isValidPhone(phone) else { throw AuthError.invalidPhone }
        guard code.count == 6 else { throw AuthError.invalidCode }

        let timestamp = LiveAPIClient.millisecondTimestamp()
        let payload: [String: Any] = [
            "uuid": Self.uuid,
            "mobile_type": Self.deviceModel,
            "phone": phone,
            "mobile_brand": Self.deviceModel,
            "app_version": "3",
            "deviceId": Self.deviceId,
            "phoneName": "iPhone",
            "vcode": code,
            "appType": "MG",
            "sid": "",
            "platformType": "ios",
            "brandCode": 2,
            "os_version": Self.osVersion
        ]
        guard let jsonData = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]) else {
            throw AuthError.invalidResponse
        }
        let jsonString = String(decoding: jsonData, as: UTF8.self)
        let encodedForm = "data=" + LiveAPIClient.formEncode(jsonString)
        guard let url = URL(string: baseURL + "uais/1.0/quickLoginByVcodeV2") else {
            throw AuthError.network
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.httpBody = encodedForm.data(using: .utf8)
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        request.setValue("zh-cn", forHTTPHeaderField: "Accept-Language")
        request.setValue("mgapp", forHTTPHeaderField: "App-Type")
        request.setValue("2", forHTTPHeaderField: "Brandcode")
        request.setValue("MG", forHTTPHeaderField: "Channelid")
        request.setValue("ehs", forHTTPHeaderField: "Model")
        request.setValue("iOS", forHTTPHeaderField: "Os")
        request.setValue(Self.osVersion, forHTTPHeaderField: "Osversion")
        request.setValue("2.2.9", forHTTPHeaderField: "Versioncode")
        request.setValue("MGProject_PD/2.2.9 (iPhone; iOS \(Self.osVersion); Scale/3.00)", forHTTPHeaderField: "User-Agent")
        request.setValue("App", forHTTPHeaderField: "X-Client-Id")
        request.setValue(Self.uuid, forHTTPHeaderField: "Uuid")
        request.setValue(timestamp, forHTTPHeaderField: "timestamp")
        request.setValue("T", forHTTPHeaderField: "Watch-Man-Check-Flag")
        request.setValue("IOS", forHTTPHeaderField: "Watch-Man-Check-Type")
        request.setValue(phone, forHTTPHeaderField: "Watch-Man-Mobile")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw AuthError.network
        }
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw AuthError.network
        }
        guard let raw = try? JSONSerialization.jsonObject(with: data),
              let object = raw as? [String: Any] else {
            throw AuthError.invalidResponse
        }
        if let err = object["err_resp"] as? [String: Any] {
            let message = (err["msg"] as? String) ?? (err["desc"] as? String) ?? "登录失败，请稍后重试"
            throw AuthError.server(message)
        }
        guard let dataObject = object["data"] as? [String: Any] else {
            throw AuthError.invalidResponse
        }
        if let ok = dataObject["loginResult"] as? Bool, !ok {
            throw AuthError.invalidCode
        }
        guard let loginData = dataObject["loginData"] as? [String: Any],
              let token = loginData["token"] as? String, !token.isEmpty,
              let userId = LiveAPIClient.text(loginData["user_id"]), !userId.isEmpty else {
            throw AuthError.invalidResponse
        }

        let mobile = (loginData["mobile"] as? String) ?? phone
        let nickname = (loginData["nick_name"] as? String)?.nilIfEmpty ?? "MG 车主"
        let expiryDate: Date?
        if let ms = (loginData["expiry_time"] as? NSNumber)?.doubleValue, ms > 0 {
            expiryDate = Date(timeIntervalSince1970: ms / 1000)
        } else {
            expiryDate = nil
        }

        return UserSession(
            phone: mobile,
            userId: userId,
            nickname: nickname,
            token: token,
            loginMethod: .sms,
            loginAt: Date(),
            expiryDate: expiryDate
        )
    }

    func oneClickLogin() async throws -> UserSession {
        throw AuthError.carrierFailed
    }

    // MARK: 设备参数

    private static let osVersion: String = {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return "\(version.majorVersion).\(version.minorVersion)"
    }()

    /// 与原版抓包一致的设备型号（仅用于网关设备记录）
    private static let deviceModel: String = {
        var systemInfo = utsname()
        uname(&systemInfo)
        let mirror = Mirror(reflecting: systemInfo.machine)
        let identifier = mirror.children.reduce(into: "") { result, element in
            guard let value = element.value as? Int8, value != 0 else { return }
            result.append(Character(UnicodeScalar(UInt8(value))))
        }
        return identifier.isEmpty ? "iPhone" : identifier
    }()

    /// 与原包一致的固定 Uuid（与 LiveAPIClient 共用同一个本机持久值）
    private static let uuid: String = {
        let key = "mglive.live.uuid.v1"
        if let saved = UserDefaults.standard.string(forKey: key) { return saved }
        let value = UUID().uuidString
        UserDefaults.standard.set(value, forKey: key)
        return value
    }()

    /// 登录接口的 deviceId：32 位小写十六进制，本机持久化
    private static let deviceId: String = {
        let key = "mglive.auth.deviceId.v1"
        if let saved = UserDefaults.standard.string(forKey: key) { return saved }
        let value = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        UserDefaults.standard.set(value, forKey: key)
        return value
    }()
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

// MARK: - 本地 Mock 实现

/// 本地 Mock：演示验证码固定为 `123456`，一键登录固定使用演示本机号码 `138****8000`。
final class MockAuthService: AuthService {
    static let demoCode = "123456"
    static let demoCarrierPhone = "13800008000"
    static let demoCarrierMasked = "138****8000"

    let canSendCode = true
    let isDemoMode = true
    var demoVerificationCode: String? { Self.demoCode }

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
            phone: phone,
            nickname: "MG 车主",
            token: token,
            loginMethod: method,
            loginAt: Date()
        )
    }
}
