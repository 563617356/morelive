import SwiftUI
import UIKit

// MARK: - 协议文档

enum AgreementDoc: String, Identifiable, CaseIterable {
    case user
    case privacy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .user: return "用户协议"
        case .privacy: return "隐私政策"
        }
    }

    var bodyText: String {
        switch self {
        case .user:
            return """
            MG 爱车用户协议（演示文本）

            一、服务说明
            本应用为个人学习用途的界面复刻演示版本，仅保留「爱车」与「消息」相关功能，不提供商城、服务、发现及广告内容。应用内的车辆状态、远程车控、充电过程与消息均为本地模拟数据，所有操作仅在本机生效，不会向任何服务器发送指令。

            二、账号说明
            本应用为非官方个人学习复刻版。手机号登录会将手机号与验证码提交至上汽名爵账号网关以换取登录凭证；短信验证码需在「原版 MG Live」获取，本应用不代发短信。登录态仅保存在本机，退出登录或卸载应用后即被清除。请勿将本应用用于任何真实车辆控制场景。

            三、使用规范
            您理解并同意，本应用按「现状」提供，不对模拟数据的准确性、完整性作任何承诺。因依赖本应用演示数据而产生的任何直接或间接损失，开发者不承担责任。

            四、协议变更
            本演示文本仅用于界面展示，不构成任何法律意义上的协议。如您继续使用，即视为接受当前展示的内容。
            """
        case .privacy:
            return """
            MG 爱车隐私政策（演示文本）

            一、我们收集的信息
            本应用不会向开发者或第三方收集、上传您的个人信息。使用手机号登录时，您输入的手机号与验证码会直接发送至上汽名爵官方账号网关（capi-pv.saicmotor.com、mp.ebanma.com）用于身份验证与车辆数据查询，开发者的服务器不参与接收或存储这些信息。

            二、权限使用说明
            本应用未申请定位、通讯录、相机、相册、麦克风等权限；车辆状态与消息数据由本地演示数据生成，不读取真实车辆或账号信息。

            三、信息的存储与删除
            登录会话与最近一次登录的手机号保存在本机 UserDefaults 中，您可以在「账号」页退出登录，或卸载应用以清除全部本地数据。

            四、联系我们
            本演示文本仅用于界面展示，不代表任何真实主体的隐私承诺。接入真实服务前，请以正式发布的隐私政策为准。
            """
        }
    }
}

// MARK: - 登录根视图

/// 未登录时的入口：一键登录主页面 ⇄ 手机号 + 验证码登录。
struct LoginView: View {
    @EnvironmentObject private var auth: AuthStore

    @State private var step: Step = .oneClick
    @State private var agreed = false
    @State private var activeSheet: ActiveSheet?

    /// 同一时间只允许一个弹层（协议文档 / 连接真实账号），避免多个 .sheet 互相覆盖
    private enum ActiveSheet: Identifiable {
        case doc(AgreementDoc)
        case live

        var id: String {
            switch self {
            case .doc(let doc): return "doc-\(doc.rawValue)"
            case .live: return "live"
            }
        }
    }

    enum Step: Equatable {
        case oneClick
        case phone
    }

    var body: some View {
        ZStack {
            Image("LoginBg")
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()

            if step == .oneClick {
                OneClickLoginView(
                    agreed: $agreed,
                    onOtherPhone: {
                        withAnimation(.easeInOut(duration: 0.24)) { step = .phone }
                    },
                    onOpenDoc: { activeSheet = .doc($0) },
                    onLiveConnect: { activeSheet = .live }
                )
                .transition(.opacity)
                .zIndex(0)
            } else {
                PhoneLoginView(
                    agreed: $agreed,
                    onBack: {
                        withAnimation(.easeInOut(duration: 0.24)) { step = .oneClick }
                    },
                    onOpenDoc: { activeSheet = .doc($0) }
                )
                .transition(.move(edge: .trailing).combined(with: .opacity))
                .zIndex(1)
            }
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .doc(let doc):
                AgreementSheet(doc: doc)
            case .live:
                LiveConnectSheet()
            }
        }
    }
}

// MARK: - 一键登录主页面（对应原包 MGLoginViewController）

private struct OneClickLoginView: View {
    @EnvironmentObject private var auth: AuthStore
    @Binding var agreed: Bool
    let onOtherPhone: () -> Void
    let onOpenDoc: (AgreementDoc) -> Void
    let onLiveConnect: () -> Void

    @State private var errorMessage: String?
    @State private var errorTask: Task<Void, Never>?

    var body: some View {
        GeometryReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    brandBlock
                        .padding(.top, 54)

                    Image("LoginHero")
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 306)
                        .padding(.top, 2)
                        .accessibilityHidden(true)

                    loginHint
                        .padding(.top, 4)

                    Spacer(minLength: 18)

                    actionArea
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
                .frame(minHeight: proxy.size.height)
            }
        }
        .onDisappear { errorTask?.cancel() }
    }

    // MARK: 品牌区

    private var brandBlock: some View {
        VStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 21, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0xFF6A5F), Theme.accent, Color(hex: 0xD92D25)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 72, height: 72)
                    .shadow(color: Theme.accent.opacity(0.32), radius: 16, x: 0, y: 9)

                Text("MG")
                    .font(.digits(27, .bold))
                    .foregroundStyle(.white)
            }

            VStack(spacing: 5) {
                Text("MG 爱车")
                    .font(.mg(28, .bold))
                    .foregroundStyle(Theme.ink)

                Text("上汽名爵 · 车主专属车辆管家")
                    .font(.mg(13))
                    .foregroundStyle(Theme.inkSecondary)
            }
        }
    }

    private var loginHint: some View {
        VStack(spacing: 6) {
            Text("本机号码一键登录")
                .font(.mg(18, .bold))
                .foregroundStyle(Theme.ink)

            if auth.isDemoMode {
                Text("将使用本机号码 \(MockAuthService.demoCarrierMasked) 验证并登录")
                    .font(.mg(12))
                    .foregroundStyle(Theme.inkSecondary)
                    .multilineTextAlignment(.center)
            } else {
                Text("一键登录需运营商取号 SDK（复刻版未接入）\n请使用「其他手机号登录」")
                    .font(.mg(12))
                    .foregroundStyle(Theme.inkSecondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    // MARK: 操作区

    private var actionArea: some View {
        VStack(spacing: 14) {
            if let errorMessage {
                ErrorPill(text: errorMessage)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            Button(action: handleOneClick) {
                HStack(spacing: 8) {
                    if auth.isAuthenticating {
                        ProgressView()
                            .controlSize(.small)
                            .tint(.white)
                    } else {
                        Image(systemName: "iphone.radiowaves.left.and.right")
                            .font(.system(size: 15, weight: .semibold))
                    }
                    Text(auth.isAuthenticating ? "正在验证本机号码…" : "本机号码一键登录")
                        .font(.mg(16, .bold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(Theme.accentGradient)
                )
                .shadow(color: Theme.accent.opacity(agreed ? 0.28 : 0), radius: 14, x: 0, y: 8)
                .opacity(agreed ? 1 : 0.55)
            }
            .buttonStyle(PressableCardButtonStyle())
            .disabled(auth.isAuthenticating)

            Button(action: onOtherPhone) {
                HStack(spacing: 3) {
                    Text("其他手机号登录")
                        .font(.mg(14, .medium))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(Theme.ink)
                .padding(.vertical, 6)
                .padding(.horizontal, 10)
            }
            .buttonStyle(.plain)

            Button(action: onLiveConnect) {
                HStack(spacing: 5) {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                        .font(.system(size: 11, weight: .semibold))
                    Text("已抓取 Token？连接真实账号")
                        .font(.mg(12, .semibold))
                }
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.white.opacity(0.72)))
                .overlay(Capsule().stroke(Theme.accent.opacity(0.25), lineWidth: 0.8))
            }
            .buttonStyle(.plain)

            AgreementBar(agreed: $agreed, onOpen: onOpenDoc)
                .padding(.top, 2)

            Text(auth.isDemoMode ? "演示环境不会发送真实短信 · 登录态仅保存在本机" : "手机号登录直连 MG Live 账号网关 · 凭证仅保存在本机")
                .font(.mg(10))
                .foregroundStyle(Theme.tertiary)
        }
    }

    // MARK: 动作

    private func handleOneClick() {
        guard agreed else {
            showError("请先阅读并同意《用户协议》与《隐私政策》")
            return
        }
        errorMessage = nil
        Task {
            do {
                try await auth.loginWithOneClick()
            } catch {
                showError(error.localizedDescription)
            }
        }
    }

    private func showError(_ text: String) {
        errorTask?.cancel()
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            errorMessage = text
        }
        errorTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) { errorMessage = nil }
        }
    }
}

// MARK: - 手机号 + 验证码登录

private struct PhoneLoginView: View {
    @EnvironmentObject private var auth: AuthStore
    @EnvironmentObject private var store: GarageStore
    @Binding var agreed: Bool
    let onBack: () -> Void
    let onOpenDoc: (AgreementDoc) -> Void

    enum Phase: Equatable {
        case phone
        case code
    }

    @State private var phase: Phase = .phone
    @State private var phone: String = ""
    @State private var code: String = ""
    @State private var countdown = 0
    @State private var errorMessage: String?
    @State private var errorTask: Task<Void, Never>?
    @State private var countdownTask: Task<Void, Never>?
    @State private var showDiagnostics = false
    @StateObject private var diagnostics = AuthDiagnostics.shared
    @FocusState private var phoneFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            navigationBar

            GeometryReader { proxy in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        formCard
                            .padding(.top, 8)

                        Spacer(minLength: 16)

                        AgreementBar(agreed: $agreed, onOpen: onOpenDoc)
                            .padding(.top, 12)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)
                    .frame(minHeight: proxy.size.height)
                }
            }
        }
        .onAppear {
            if phone.isEmpty, MockAuthService.isValidPhone(auth.lastPhone) {
                phone = auth.lastPhone
            }
        }
        .onDisappear {
            errorTask?.cancel()
            countdownTask?.cancel()
        }
        .sheet(isPresented: $showDiagnostics) {
            DiagnosticsSheet()
        }
    }

    // MARK: 顶部导航

    private var navigationBar: some View {
        HStack {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color.white.opacity(0.85)))
                    .overlay(Circle().stroke(Color.white.opacity(0.9), lineWidth: 0.8))
            }
            .buttonStyle(PressableCardButtonStyle())
            .accessibilityLabel("返回一键登录")

            Spacer()

            HStack(spacing: 5) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 11, weight: .semibold))
                Text("安全登录")
                    .font(.mg(11, .medium))
            }
            .foregroundStyle(Theme.inkSecondary)
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
    }

    // MARK: 表单卡片

    private var formCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(phase == .phone ? "手机号登录" : "输入验证码")
                .font(.mg(24, .bold))
                .foregroundStyle(Theme.ink)

            Text(subtitle)
                .font(.mg(12))
                .foregroundStyle(Theme.inkSecondary)
                .padding(.top, 7)
                .fixedSize(horizontal: false, vertical: true)

            Group {
                if phase == .phone {
                    phoneField
                        .padding(.top, 22)
                } else {
                    codeArea
                        .padding(.top, 22)
                }
            }
            .transition(.opacity)

            if let errorMessage {
                ErrorPill(text: errorMessage)
                    .padding(.top, 12)
                    .transition(.opacity)
            }

            primaryButton
                .padding(.top, 20)

            if phase == .phone {
                Text("未注册的手机号验证通过后将自动创建账号")
                    .font(.mg(11))
                    .foregroundStyle(Theme.tertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 14)
            } else {
                demoHint
                    .padding(.top, 14)
            }

            if !auth.isDemoMode {
                Button {
                    errorTask?.cancel()
                    showDiagnostics = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 11, weight: .semibold))
                        Text("诊断日志（\(diagnostics.lines.count)）")
                            .font(.mg(11, .medium))
                    }
                    .foregroundStyle(Theme.tertiary)
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .padding(.top, 12)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.white.opacity(0.92))
                .shadow(color: Color.black.opacity(0.06), radius: 22, x: 0, y: 12)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.9), lineWidth: 0.8)
        )
    }

    private var subtitle: String {
        switch phase {
        case .phone:
            return auth.canSendCode
                ? "未注册的手机号验证后将自动创建账号"
                : "输入手机号后点「下一步」，再到原版 MG Live 获取短信验证码"
        case .code:
            if auth.canSendCode {
                return "验证码已发送至 +86 \(MockAuthService.mask(phone))"
            }
            return "请输入原版 MG Live 发到 +86 \(MockAuthService.mask(phone)) 的 6 位验证码"
        }
    }

    // MARK: 手机号输入

    private var phoneField: some View {
        HStack(spacing: 10) {
            Text("+86")
                .font(.digits(16, .bold))
                .foregroundStyle(Theme.ink)

            Rectangle()
                .fill(Color(hex: 0xE4E7EC))
                .frame(width: 1, height: 20)

            TextField("请输入手机号", text: $phone)
                .font(.digits(17, .medium))
                .foregroundStyle(Theme.ink)
                .keyboardType(.numberPad)
                .textContentType(.telephoneNumber)
                .focused($phoneFocused)
                .onChange(of: phone) { newValue in
                    let digits = String(newValue.filter { $0.isNumber }.prefix(11))
                    if digits != newValue { phone = digits }
                    if errorMessage != nil {
                        withAnimation(.easeOut(duration: 0.15)) { errorMessage = nil }
                    }
                }

            if !phone.isEmpty {
                Button {
                    phone = ""
                    phoneFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(Color(hex: 0xC7CCD5))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清空手机号")
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(hex: 0xF6F7F9))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(phoneFocused ? Theme.accent.opacity(0.6) : Color.clear, lineWidth: 1.2)
        )
        .contentShape(Rectangle())
        .onTapGesture { phoneFocused = true }
    }

    // MARK: 验证码区域

    private var codeArea: some View {
        VStack(alignment: .leading, spacing: 14) {
            CodeInputField(code: $code)
                .onChange(of: code) { _ in
                    if errorMessage != nil {
                        withAnimation(.easeOut(duration: 0.15)) { errorMessage = nil }
                    }
                }

            HStack(spacing: 8) {
                Button {
                    countdownTask?.cancel()
                    countdown = 0
                    withAnimation(.easeInOut(duration: 0.2)) {
                        phase = .phone
                        code = ""
                    }
                    phoneFocused = true
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "pencil")
                            .font(.system(size: 10, weight: .semibold))
                        Text("修改号码")
                            .font(.mg(12, .medium))
                    }
                    .foregroundStyle(Theme.inkSecondary)
                }
                .buttonStyle(.plain)

                Spacer()

                if auth.canSendCode {
                    Button(action: resendCode) {
                        Text(countdown > 0 ? "\(countdown)s 后重发" : "重新获取验证码")
                            .font(.mg(12, .semibold))
                            .foregroundStyle(countdown > 0 ? Theme.tertiary : Theme.accent)
                    }
                    .buttonStyle(.plain)
                    .disabled(countdown > 0 || auth.isAuthenticating)
                } else {
                    Text("验证码请到原版 MG Live 获取")
                        .font(.mg(12, .semibold))
                        .foregroundStyle(Theme.tertiary)
                }
                Button {
                    errorTask?.cancel()
                    showDiagnostics = true
                } label: {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.inkSecondary)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("诊断日志")
            }
        }
        .onAppear {
            if auth.canSendCode { startCountdown() }
        }
    }

    @ViewBuilder
    private var demoHint: some View {
        if let demo = auth.demoVerificationCode {
            HStack(spacing: 6) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 11, weight: .semibold))
                Text("演示环境验证码 \(demo)，已自动填入")
                    .font(.mg(11))
            }
            .foregroundStyle(Theme.inkSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(hex: 0xFFF6E8))
            )
        } else {
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .padding(.top, 1)
                Text("复刻版不代发短信：请在原版 MG Live 登录页用本机号获取验证码，再回到这里填入")
                    .font(.mg(11))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(Theme.inkSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(hex: 0xFFF6E8))
            )
        }
    }

    // MARK: 主按钮

    private var primaryButton: some View {
        Button(action: primaryAction) {
            HStack(spacing: 8) {
                if auth.isAuthenticating {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.white)
                }
                Text(primaryTitle)
                    .font(.mg(16, .bold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(Theme.accentGradient)
            )
            .shadow(color: Theme.accent.opacity(canSubmit ? 0.26 : 0), radius: 14, x: 0, y: 8)
            .opacity(canSubmit ? 1 : 0.45)
        }
        .buttonStyle(PressableCardButtonStyle())
        .disabled(auth.isAuthenticating)
    }

    private var primaryTitle: String {
        switch phase {
        case .phone:
            if auth.isAuthenticating { return "正在发送验证码…" }
            return auth.canSendCode ? "获取验证码" : "下一步"
        case .code:
            return auth.isAuthenticating ? "正在登录…" : "登录"
        }
    }

    private var canSubmit: Bool {
        switch phase {
        case .phone: return phone.count == 11
        case .code: return code.count == 6
        }
    }

    // MARK: 动作

    private func primaryAction() {
        guard agreed else {
            showError("请先阅读并同意《用户协议》与《隐私政策》")
            return
        }
        switch phase {
        case .phone:
            requestCode(isResend: false)
        case .code:
            submitLogin()
        }
    }

    private func requestCode(isResend: Bool) {
        guard MockAuthService.isValidPhone(phone) else {
            showError(AuthError.invalidPhone.localizedDescription)
            return
        }
        errorMessage = nil
        // 兜底：若当前鉴权实现不支持 App 内发码（如自定义服务），直接进入验证码输入
        guard auth.canSendCode else {
            withAnimation(.easeInOut(duration: 0.22)) {
                phase = .code
                if !isResend { code = "" }
            }
            return
        }
        Task {
            do {
                try await auth.sendCode(to: phone)
                withAnimation(.easeInOut(duration: 0.22)) {
                    phase = .code
                    if !isResend { code = "" }
                }
                startCountdown()
                autoFillDemoCode()
            } catch {
                showError(error.localizedDescription)
            }
        }
    }

    private func resendCode() {
        guard countdown == 0 else { return }
        guard agreed else {
            showError("请先阅读并同意《用户协议》与《隐私政策》")
            return
        }
        guard auth.canSendCode else {
            showError(AuthError.sendCodeUnavailable.localizedDescription)
            return
        }
        requestCode(isResend: true)
    }

    private func submitLogin() {
        guard code.count == 6 else {
            showError("请输入 6 位验证码")
            return
        }
        errorMessage = nil
        Task {
            do {
                try await auth.login(phone: phone, code: code) { session in
                    guard let userId = session.userId, !session.token.isEmpty else { return }
                    let config = LiveConfig(token: session.token, userId: userId, vin: "")
                    try await store.connectLive(config)
                }
            } catch {
                showError(error.localizedDescription)
            }
        }
    }

    /// 演示环境：发送验证码后自动填入 123456，仍需用户点击「登录」
    private func autoFillDemoCode() {
        guard let demo = auth.demoVerificationCode else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 650_000_000)
            guard phase == .code, code.isEmpty else { return }
            withAnimation(.easeInOut(duration: 0.15)) {
                code = demo
            }
        }
    }

    private func startCountdown() {
        countdownTask?.cancel()
        countdown = 60
        countdownTask = Task { @MainActor in
            while countdown > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                countdown -= 1
            }
        }
    }

    /// 错误提示常驻显示（直到修改输入或再次点击），避免关键错误信息一闪而过漏看
    private func showError(_ text: String) {
        errorTask?.cancel()
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            errorMessage = text
        }
    }
}

// MARK: - 登录诊断日志弹窗

struct DiagnosticsSheet: View {
    @ObservedObject var diagnostics = AuthDiagnostics.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(diagnostics.lines.isEmpty ? "暂无日志，请先点击「获取验证码」" : diagnostics.lines.joined(separator: "\n"))
                    .font(.system(size: 11, weight: .regular, design: .monospaced))
                    .foregroundStyle(Theme.ink)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
            }
            .background(Color(hex: 0xF6F7F9).ignoresSafeArea())
            .navigationTitle("登录诊断日志")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("关闭") { dismiss() }
                        .font(.mg(14, .semibold))
                        .foregroundStyle(Theme.accent)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("复制") {
                        UIPasteboard.general.string = diagnostics.snapshot()
                    }
                    .font(.mg(14, .semibold))
                    .foregroundStyle(Theme.accent)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

private struct CodeInputField: View {
    @Binding var code: String
    @FocusState private var focused: Bool

    private let length = 6

    var body: some View {
        ZStack {
            TextField("", text: $code)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .focused($focused)
                .frame(width: 1, height: 1)
                .opacity(0.02)
                .onChange(of: code) { newValue in
                    let digits = String(newValue.filter { $0.isNumber }.prefix(length))
                    if digits != newValue { code = digits }
                }

            HStack(spacing: 9) {
                ForEach(0..<length, id: \.self) { index in
                    box(at: index)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                focused = true
            }
        }
    }

    @ViewBuilder
    private func box(at index: Int) -> some View {
        let chars = Array(code)
        let hasChar = index < chars.count
        let isCursor = focused && index == chars.count

        Text(hasChar ? String(chars[index]) : "")
            .font(.digits(24, .bold))
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(hex: 0xF6F7F9))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(borderColor(hasChar: hasChar, isCursor: isCursor), lineWidth: isCursor ? 1.6 : 1)
            )
    }

    private func borderColor(hasChar: Bool, isCursor: Bool) -> Color {
        if isCursor { return Theme.accent }
        if hasChar { return Color(hex: 0xE1E4EA) }
        return Color(hex: 0xECEEF2)
    }
}

// MARK: - 错误提示胶囊

struct ErrorPill: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 13, weight: .semibold))
                .padding(.top, 1)
            Text(text)
                .font(.mg(12, .medium))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Color(hex: 0xD92D20))
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(hex: 0xFFECE9))
        )
    }
}

// MARK: - 协议勾选条

struct AgreementBar: View {
    @Binding var agreed: Bool
    let onOpen: (AgreementDoc) -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 7) {
            Button {
                withAnimation(.easeInOut(duration: 0.15)) { agreed.toggle() }
            } label: {
                Image(systemName: agreed ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(agreed ? Theme.accent : Theme.tertiary)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(agreed ? "已同意用户协议与隐私政策" : "未同意用户协议与隐私政策")

            HStack(spacing: 0) {
                Text("我已阅读并同意")
                    .foregroundStyle(Theme.inkSecondary)
                Button {
                    onOpen(.user)
                } label: {
                    Text("《用户协议》").foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)
                Text("与").foregroundStyle(Theme.inkSecondary)
                Button {
                    onOpen(.privacy)
                } label: {
                    Text("《隐私政策》").foregroundStyle(Theme.accent)
                }
                .buttonStyle(.plain)
            }
            .font(.mg(12))
            .lineLimit(1)
            .minimumScaleFactor(0.85)

            Spacer(minLength: 0)
        }
    }
}

// MARK: - 协议详情弹窗

struct AgreementSheet: View {
    let doc: AgreementDoc
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                Text(doc.bodyText)
                    .font(.mg(13))
                    .foregroundStyle(Theme.inkSecondary)
                    .lineSpacing(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(doc.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .font(.mg(14, .semibold))
                        .foregroundStyle(Theme.accent)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

// MARK: - Preview

#Preview {
    LoginView()
        .environmentObject(AuthStore())
        .environmentObject(GarageStore())
}
