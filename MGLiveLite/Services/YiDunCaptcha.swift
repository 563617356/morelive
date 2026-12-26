import Foundation
import UIKit
import VerifyCode

/// 网易易盾行为式验证码（原版 MG Live 同款配置）。
///
/// 原版 `MGSafetyAuth -manager` 的配置：
/// - `[NTESVerifyCodeManager getInstance]` / `setDelegate:`
/// - `configureVerifyCode:@"b4800c43901c4113856a95938560ae0a" timeout:10`
/// - `openVerifyCodeView:nil`
///
/// 用户完成验证后，易盾回调 `verifyCodeValidateFinish:validate:message:`，
/// 其中 `validate` 即 `graphicVerificationV2` 所需的 `NECaptchaValidate`。
final class YiDunCaptcha: NSObject, NTESVerifyCodeManagerDelegate {
    static let shared = YiDunCaptcha()
    /// 原版 `MGSafetyAuth` 硬编码的易盾业务 ID（与安卓端 `libmg.so` 的 `MgCaptchaKey` 一致）
    static let captchaId = "b4800c43901c4113856a95938560ae0a"

    private var continuation: CheckedContinuation<String, Error>?
    private var timeoutTask: Task<Void, Never>?

    private override init() {
        super.init()
    }

    /// 展示易盾验证码并等待结果，返回通过后的 `NECaptchaValidate`。
    @MainActor
    func fetchValidate() async throws -> String {
        if continuation != nil { throw AuthError.busy }
        return try await withCheckedThrowingContinuation { (cont: CheckedContinuation<String, Error>) in
            self.continuation = cont
            let manager = NTESVerifyCodeManager.getInstance()
            manager.delegate = self
            manager.configureVerifyCode(Self.captchaId, timeout: 10)
            manager.openVerifyCodeView(nil)
            self.timeoutTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 120_000_000_000)
                if !Task.isCancelled {
                    self.finish(.failure(AuthError.captchaTimeout))
                }
            }
        }
    }

    /// 结束等待（保证主线程回落 continuation，且只回落一次）。
    private func finish(_ result: Result<String, Error>) {
        let work = {
            self.timeoutTask?.cancel()
            self.timeoutTask = nil
            guard let cont = self.continuation else { return }
            self.continuation = nil
            switch result {
            case .success(let value):
                cont.resume(returning: value)
            case .failure(let error):
                cont.resume(throwing: error)
            }
        }
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.async(execute: work)
        }
    }
}

// MARK: - NTESVerifyCodeManagerDelegate

extension YiDunCaptcha {
    func verifyCodeValidateFinish(_ result: Bool, validate: String?, message: String?) {
        let token = validate ?? ""
        if result, !token.isEmpty {
            finish(.success(token))
        } else {
            let text = (message?.isEmpty == false) ? message! : "图形验证未通过，请重试"
            finish(.failure(AuthError.captchaFailed(text)))
        }
    }

    func verifyCodeValidateFinish(_ result: Bool, validate: String?, message: String?, extraData: [AnyHashable: Any]?) {
        verifyCodeValidateFinish(result, validate: validate, message: message)
    }

    func verifyCodeCloseWindow(_ close: NTESVerifyCodeClose) {
        finish(.failure(AuthError.captchaCancelled))
    }

    func verifyCodeInitFailed(_ error: [Any]?) {
        // 初始化失败时 SDK 仍可能继续回调/等待超时，这里交给超时兜底，避免过早结束。
    }
}
