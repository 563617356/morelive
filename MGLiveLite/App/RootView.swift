import SwiftUI

/// 根视图：只保留「爱车」与「消息」两个 Tab。
/// 已移除原 App 的商城、服务、发现（社区/直播/资讯）与全部广告位。
struct RootView: View {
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
        .environmentObject(GarageStore())
}
