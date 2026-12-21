import SwiftUI

/// 根视图：未登录 → 登录页（一键登录 / 手机号验证码登录）；已登录 → 「爱车」「消息」两个 Tab。
/// 已移除原 App 的商城、服务、发现（社区/直播/资讯）与全部广告位。
struct RootView: View {
    @EnvironmentObject private var auth: AuthStore

    var body: some View {
        Group {
            if auth.isLoggedIn {
                MainTabView()
                    .transition(.opacity)
            } else {
                LoginView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: auth.isLoggedIn)
    }
}

/// 登录后的主界面
private struct MainTabView: View {
    @EnvironmentObject private var store: GarageStore

    var body: some View {
        ZStack {
            TabView(selection: $store.selectedTab) {
                CarHomeView()
                    .tabItem { Label("爱车", systemImage: "car.fill") }
                    .tag(GarageStore.Tab.car)

                MessageCenterView()
                    .tabItem { Label("消息", systemImage: "bell.fill") }
                    .badge(store.unreadCount)
                    .tag(GarageStore.Tab.messages)
            }
            .tint(Theme.accent)
            .task {
                // 真实接口模式下进入主界面时自动同步一次（Mock 模式不联网）
                if store.dataSource == .live {
                    await store.refreshLive()
                }
            }

            if let execution = store.execution {
                CommandHUD(execution: execution)
                    .transition(.opacity)
                    .zIndex(99)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.execution?.id)
    }
}

#Preview {
    RootView()
        .environmentObject(AuthStore())
        .environmentObject(GarageStore())
}
