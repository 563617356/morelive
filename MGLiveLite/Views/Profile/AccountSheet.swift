import SwiftUI

/// 「账号」面板：登录信息 + 退出登录。由爱车页右上角头像进入。
struct AccountSheet: View {
    @EnvironmentObject private var auth: AuthStore
    @EnvironmentObject private var store: GarageStore
    @Environment(\.dismiss) private var dismiss

    @State private var showLogoutConfirm = false
    @State private var showLiveConnect = false

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    if let session = auth.session {
                        profileCard(session)
                        infoCard(session)
                        sourceCard
                        logoutButton
                        footnote
                    } else {
                        Text("当前未登录")
                            .font(.mg(14))
                            .foregroundStyle(Theme.inkSecondary)
                            .padding(.top, 60)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("账号")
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
        .sheet(isPresented: $showLiveConnect) {
            LiveConnectSheet()
                .environmentObject(store)
                .environmentObject(auth)
        }
        .confirmationDialog("退出登录", isPresented: $showLogoutConfirm, titleVisibility: .visible) {
            Button("退出登录", role: .destructive) { performLogout() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("退出后需要重新登录才能查看爱车状态与消息，本机的演示车控状态也会重置。")
        }
    }

    // MARK: 头部

    private func profileCard(_ session: UserSession) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Theme.accentGradient)
                    .frame(width: 62, height: 62)
                    .shadow(color: Theme.accent.opacity(0.25), radius: 12, x: 0, y: 6)

                Text(session.avatarText)
                    .font(.digits(22, .bold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(session.nickname)
                    .font(.mg(19, .bold))
                    .foregroundStyle(Theme.ink)

                Text(session.maskedPhone)
                    .font(.digits(14, .medium))
                    .foregroundStyle(Theme.inkSecondary)

                Pill(
                    text: store.dataSource == .live ? "真实网关会话" : "本地 Mock 会话",
                    icon: "checkmark.shield.fill",
                    tint: Theme.green,
                    background: Theme.greenSoft
                )
            }

            Spacer(minLength: 0)
        }
        .mgCard(padding: 16)
    }

    // MARK: 会话信息

    private func infoCard(_ session: UserSession) -> some View {
        VStack(spacing: 0) {
            infoRow(icon: "message.fill", title: "登录方式", value: session.loginMethod.rawValue)
            divider
            infoRow(icon: "clock.fill", title: "登录时间", value: MGTimestamp.detail(session.loginAt))
            divider
            infoRow(icon: "calendar.badge.clock", title: "会话有效期", value: "至 " + MGTimestamp.mdhm.string(from: session.expiresAt))
            divider
            infoRow(icon: "car.2.fill", title: "已绑定车辆", value: "\(store.vehicles.count) 台")
            divider
            infoRow(icon: "externaldrive.fill", title: "数据来源", value: store.dataSource == .live ? "真实接口 mp.ebanma.com" : "本地演示数据")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.045), radius: 16, x: 0, y: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color(hex: 0xEEF0F4), lineWidth: 0.6)
        )
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.line)
            .frame(height: 1)
    }

    private func infoRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.inkSecondary)
                .frame(width: 22, height: 22)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color(hex: 0xF3F4F7))
                )

            Text(title)
                .font(.mg(13))
                .foregroundStyle(Theme.inkSecondary)

            Spacer(minLength: 10)

            Text(value)
                .font(.mg(13, .medium))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.trailing)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .padding(.vertical, 13)
    }

    // MARK: 数据源（Mock / 真实网关）

    private var sourceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                SectionHeader(
                    title: "数据来源",
                    subtitle: store.dataSource == .live ? "真实网关 mp.ebanma.com/app-mp/" : "本地演示数据（不联网）"
                )
                Pill(
                    text: store.dataSource == .live ? "实时" : "Mock",
                    icon: store.dataSource == .live ? "dot.radiowaves.left.and.right" : "shippingbox.fill",
                    tint: store.dataSource == .live ? Theme.green : Theme.inkSecondary,
                    background: store.dataSource == .live ? Theme.greenSoft : Color(hex: 0xF1F3F6)
                )
            }

            if store.dataSource == .live, let config = store.liveConfig {
                VStack(spacing: 0) {
                    infoRow(icon: "key.fill", title: "Token", value: config.maskedToken)
                    divider
                    infoRow(icon: "person.crop.circle", title: "userId", value: config.maskedUserId)
                    divider
                    infoRow(icon: "clock.arrow.circlepath", title: "最近同步", value: store.liveState.lastLoaded.map { MGTimestamp.detail($0) } ?? "—")
                }

                HStack(spacing: 8) {
                    smallButton("立即同步", icon: "arrow.clockwise", tint: Theme.ink) {
                        Task { await store.refreshLive() }
                    }
                    smallButton("切回本地演示", icon: "arrow.uturn.backward", tint: Theme.ink) {
                        store.switchToMock()
                    }
                }

                Button {
                    store.disconnectLive()
                } label: {
                    Text("断开真实账号并清除 Token")
                        .font(.mg(12, .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.accentSoft))
                }
                .buttonStyle(PressableCardButtonStyle())
            } else {
                Text("当前为本地 Mock 数据。粘贴抓包得到的 token / userId 即可连接真实网关，展示真实车况与消息。")
                    .font(.mg(12))
                    .foregroundStyle(Theme.inkSecondary)
                    .lineSpacing(3)

                if let error = store.liveState.errorText {
                    ErrorPill(text: error)
                }

                Button {
                    showLiveConnect = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "link").font(.system(size: 12, weight: .semibold))
                        Text("连接真实账号（粘贴 Token）").font(.mg(13, .bold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.accent))
                }
                .buttonStyle(PressableCardButtonStyle())

                if store.liveConfig != nil {
                    Button {
                        Task { await store.switchToLive() }
                    } label: {
                        Text("切回真实接口（已保存 Token）")
                            .font(.mg(12, .semibold))
                            .foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(hex: 0xF1F3F6)))
                    }
                    .buttonStyle(PressableCardButtonStyle())
                }
            }
        }
        .mgCard(padding: 16)
    }

    private func smallButton(_ title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 11, weight: .semibold))
                Text(title).font(.mg(12, .semibold))
            }
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(hex: 0xF1F3F6)))
        }
        .buttonStyle(PressableCardButtonStyle())
    }

    // MARK: 退出登录

    private var logoutButton: some View {
        Button {
            showLogoutConfirm = true
        } label: {
            Text("退出登录")
                .font(.mg(16, .bold))
                .foregroundStyle(Theme.accent)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(Color.white)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .stroke(Theme.accent.opacity(0.35), lineWidth: 1)
                )
        }
        .buttonStyle(PressableCardButtonStyle())
    }

    private var footnote: some View {
        Text("退出登录会清除本机保存的会话，并重置演示车控状态与消息。")
            .font(.mg(11))
            .foregroundStyle(Theme.tertiary)
            .multilineTextAlignment(.center)
            .lineSpacing(3)
            .padding(.horizontal, 12)
    }

    private func performLogout() {
        // 先收起面板，再清除会话；RootView 监听到 isLoggedIn == false 后切回登录页
        Task { @MainActor in
            dismiss()
            try? await Task.sleep(nanoseconds: 280_000_000)
            auth.logout()
            store.reset()
        }
    }
}

#Preview {
    AccountSheet()
        .environmentObject(AuthStore())
        .environmentObject(GarageStore())
}
