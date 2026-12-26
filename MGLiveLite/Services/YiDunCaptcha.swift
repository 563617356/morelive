import Foundation
import UIKit
import VerifyCode

/// 网易易盾行为式验证码（原版 MG Live 同款配置）。
///
/// 原版 `MGSafetyAuth -manager` 的配置：
/// - `[NTESVerifyCodeManager getInstance]` / `setDelegate:`
/// - `setAlpha:0.7` / `setFrame:CGRectZero`
/// - `configureVerifyCode:@"b4800c43901c4113856a95938560ae0a" timeout:10`
/// - `openVerifyCodeView:nil`
///
/// 用户完成验证后，易盾回调 `verifyCodeValidateFinish:validate:message:`，
/// 其中 `validate` 即 `graphicVerificationV2` 所需的 `NECaptchaValidate`。
///
/// 健壮性处理（2026-12-26 真机反馈后补充）：
/// - 实现 `verifyCodeInitFailed:` / `verifyCodeLoadWithLog:` / `verifyCodeInitFinish`，把易盾内部
///   初始化错误码与加载日志写入 `AuthDiagnostics`，不再静默忽略；
/// - `verifyCodeCloseWindow:` 只在手动关闭（rawValue 1）或旋转关闭（rawValue 3）时判失败；
///   验证完毕后 SDK 的自动关闭（rawValue 2）不判失败，等待紧随其后的 `verifyCodeValidateFinish`；
/// - 任何失败/超时路径都会调用 `closeVerifyCodeView()` 收起易盾遮罩，避免黑色蒙层留在界面上。
final class YiDunCaptcha: NSObject, NTESVerifyCodeManagerDelegate {
    static let shared = YiDunCaptcha()
    /// 原版 `MGSafetyAuth` 硬编码的易盾业务 ID（与安卓端 `libmg.so` 的 `MgCaptchaKey` 一致）
    static let captchaId = "b4800c43901c4113856a95938560ae0a"

    /// 等待验证结果的超时时间：易盾自身加载超时为 10s，这里留出用户操作与回调的余量
    private static let waitTimeout: UInt64 = 30_000_000_000

    private var continuation: CheckedContinuation<String, Error>?
    private var timeoutTask: Task<Void, Never>?
    private var initFailureTask: Task<Void, Never>?
    private var initFailureMessage: String?

    private override init() {
        super.init()
    }

    private func log(_ message: String) {
        AuthDiagnostics.shared.log("易盾: \(message)")
    }

    /// 展示易盾验证码并等待结果，返回通过后的 `NECaptchaValidate`。
    @MainActor
    func fetchValidate() async throws -> String {
        if continuation != nil { throw AuthError.busy }
        AuthDiagnostics.shared.log("易盾: 准备弹出验证码")
        return try await withCheckedThrowingContinuation { (cont: CheckedContinuation<String, Error>) in
            self.continuation = cont
            self.initFailureMessage = nil

            let manager = NTESVerifyCodeManager.getInstance()
            manager.delegate = self
            manager.alpha = 0.7
            manager.frame = .zero
            manager.enableLog(true)
            let version = manager.getSDKVersion() ?? "?"
            AuthDiagnostics.shared.log("易盾: SDK 版本 \(version)，captchaId=\(Self.captchaId)")
            manager.configureVerifyCode(Self.captchaId, timeout: 10)
            manager.openVerifyCodeView(nil)
            AuthDiagnostics.shared.log("易盾: 已调用 openVerifyCodeView(nil)")

            self.timeoutTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: Self.waitTimeout)
                guard !Task.isCancelled else { return }
                self.log("等待回调超时(30s)，主动关闭验证码视图")
                NTESVerifyCodeManager.getInstance().closeVerifyCodeView()
                self.finish(.failure(AuthError.captchaTimeout))
            }
        }
    }

    /// 结束等待（保证主线程回落 continuation，且只回落一次）。
    private func finish(_ result: Result<String, Error>) {
        let work = {
            self.timeoutTask?.cancel()
            self.timeoutTask = nil
            self.initFailureTask?.cancel()
            self.initFailureTask = nil
            self.initFailureMessage = nil
            guard let cont = self.continuation else { return }
            self.continuation = nil
            switch result {
            case .success(let value):
                AuthDiagnostics.shared.log("易盾: 验证通过，validate 长度 \(value.count)")
                cont.resume(returning: value)
            case .failure(let error):
                AuthDiagnostics.shared.log("易盾: 结束（失败）\(error.localizedDescription)")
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
    func verifyCodeInitFinish() {
        log("initFinish 组件初始化完成")
    }

    func verifyCodeInitFailed(_ error: [Any]?) {
        let detail = (error ?? []).map { item -> String in
            if let text = item as? String { return text }
            return "\(item)"
        }.joined(separator: " | ")
        let text = detail.isEmpty ? "未知错误" : detail
        log("initFailed 初始化失败：\(text)")

        let work = {
            guard self.continuation != nil else { return }
            self.initFailureMessage = "网易易盾初始化失败（\(text)）"
            self.initFailureTask?.cancel()
            self.initFailureTask = Task { @MainActor in
                // 初始化失败后 SDK 可能仍会回调一次 validateFinish（如降级通过）或 closeWindow；
                // 等 1.5s，若仍无结果则强制关闭易盾遮罩并报错。
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                guard !Task.isCancelled else { return }
                self.log("初始化失败后 1.5s 无后续回调，强制关闭验证码视图")
                NTESVerifyCodeManager.getInstance().closeVerifyCodeView()
                self.finish(.failure(AuthError.captchaFailed(self.initFailureMessage ?? "网易易盾初始化失败")))
            }
        }
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.async(execute: work)
        }
    }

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
        if let extra = extraData, !extra.isEmpty {
            log("validateFinish result=\(result) message=\(message ?? "nil") extraData=\(extra)")
        }
        verifyCodeValidateFinish(result, validate: validate, message: message)
    }

    func verifyCodeCloseWindow(_ close: NTESVerifyCodeClose) {
        log("closeWindow rawValue=\(close.rawValue)")
        // 1 = 手动关闭；2 = 验证完毕后自动关闭（随后会回调 validateFinish，不在这里判失败）；3 = 旋转关闭
        guard close.rawValue == 1 || close.rawValue == 3 else { return }
        if let initFailure = initFailureMessage {
            finish(.failure(AuthError.captchaFailed(initFailure)))
        } else {
            finish(.failure(AuthError.captchaCancelled))
        }
    }

    func verifyCodeLoadWithLog(_ log: String) {
        self.log("SDKLog: \(log)")
    }
}
