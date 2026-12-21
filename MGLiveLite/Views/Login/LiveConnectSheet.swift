import SwiftUI

/// 连接真实网关：粘贴抓包得到的 token 与 userId，校验成功后以 Live 模式登录并加载真实车况与消息。
/// Token 只保存在本机 UserDefaults，不会写入代码仓库或构建产物。
struct LiveConnectSheet: View {
    @EnvironmentObject private var auth: AuthStore
    @EnvironmentObject private var store: GarageStore
    @Environment(\.dismiss) private var dismiss

    @State private var token = ""
    @State private var userId = ""
    @State private var vin = ""
    @State private var errorMessage: String?
    @State private var isConnecting = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        introCard
                        formCard
                        if let errorMessage {
                            ErrorPill(text: errorMessage)
                                .transition(.opacity)
                        }
                        connectButton
                        footnote
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("连接真实账号")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("取消") { dismiss() }
                        .font(.mg(14, .semibold))
                        .foregroundStyle(Theme.inkSecondary)
                }
            }
        }
        .presentationDragIndicator(.visible)
        .onAppear {
            if let config = store.liveConfig {
                token = config.token
                userId = config.userId
                vin = config.vin
            }
        }
    }

    // MARK: 说明

    private var introCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                IconCircle(systemName: "antenna.radiowaves.left.and.right", size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text("使用真实网关数据")
                        .font(.mg(15, .bold))
                        .foregroundStyle(Theme.ink)
                    Text("网关：mp.ebanma.com/app-mp/ · 只读车况 + 真实消息")
                        .font(.mg(11))
                        .foregroundStyle(Theme.tertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            Text("Token 来自你抓取到的原版 MG Live 会话（Surge / Loon 抓包，或本机代理抓取）。连接成功后，「爱车」「消息」展示真实车况与真实消息；Token 只保存在本机，不写入代码仓库，也不会随构建产物分发。")
                .font(.mg(12))
                .foregroundStyle(Theme.inkSecondary)
                .lineSpacing(4)
        }
        .mgCard(padding: 16)
    }

    // MARK: 表单

    private var formCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            fieldTitle("Token", required: true)
            inputField("粘贴 token，例如 xxxxxxxx-prod_SAIC", text: $token)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            fieldTitle("userId", required: true)
            inputField("抓包请求头里的 userid（14 位数字）", text: $userId)
                .keyboardType(.numberPad)

            fieldTitle("VIN", required: false)
            inputField("可留空，默认加载账号下已绑定的全部车辆", text: $vin)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
        }
        .mgCard(padding: 16)
    }

    private func fieldTitle(_ title: String, required: Bool) -> some View {
        HStack(spacing: 5) {
            Text(title)
                .font(.mg(12, .semibold))
                .foregroundStyle(Theme.inkSecondary)
            Text(required ? "必填" : "选填")
                .font(.mg(10))
                .foregroundStyle(required ? Theme.accent : Theme.tertiary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(required ? Theme.accentSoft : Color(hex: 0xF1F3F6)))
        }
    }

    private func inputField(_ placeholder: String, text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .font(.mg(13))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: 0xFAFBFC)))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color(hex: 0xECEEF2), lineWidth: 1)
            )
    }

    // MARK: 按钮

    private var connectButton: some View {
        Button(action: connect) {
            HStack(spacing: 8) {
                if isConnecting {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.white)
                } else {
                    Image(systemName: "link")
                        .font(.system(size: 14, weight: .semibold))
                }
                Text(isConnecting ? "正在验证并拉取真实数据…" : "连接并登录")
                    .font(.mg(16, .bold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.accentGradient))
            .shadow(color: Theme.accent.opacity(isConnecting ? 0.12 : 0.28), radius: 14, x: 0, y: 8)
            .opacity(isConnecting ? 0.78 : 1)
        }
        .buttonStyle(PressableCardButtonStyle())
        .disabled(isConnecting)
    }

    private var footnote: some View {
        Text("Token 失效（服务端返回 14101）时，重新登录原版 App 再抓一次即可；退出登录会在本机清除 Token 与缓存快照。")
            .font(.mg(11))
            .foregroundStyle(Theme.tertiary)
            .multilineTextAlignment(.center)
            .lineSpacing(3)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 8)
    }

    // MARK: 动作

    private func connect() {
        let trimmedToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedUserId = userId.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedVin = vin.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedToken.isEmpty else {
            errorMessage = "请填写 token"
            return
        }
        guard !trimmedUserId.isEmpty else {
            errorMessage = "请填写 userId"
            return
        }

        let config = LiveConfig(token: trimmedToken, userId: trimmedUserId, vin: trimmedVin)
        errorMessage = nil
        isConnecting = true

        Task { @MainActor in
            do {
                try await store.connectLive(config)
                auth.loginAsLiveUser(userId: config.userId)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
            isConnecting = false
        }
    }
}

#Preview {
    LiveConnectSheet()
        .environmentObject(AuthStore())
        .environmentObject(GarageStore())
}
