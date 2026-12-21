import SwiftUI
import UIKit

@main
struct MGLiveLiteApp: App {
    @StateObject private var store = GarageStore()
    @StateObject private var auth = AuthStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        Self.configureTabBar()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(auth)
                .preferredColorScheme(.light)
                .onChange(of: scenePhase) { phase in
                    if phase == .active {
                        auth.validateSession()
                    }
                }
        }
    }

    /// TabBar 复刻原 App：白底、无分割线阴影、选中态品牌红 #F94239、未选中灰、MiSans 字重
    private static func configureTabBar() {
        let accent = UIColor(red: 0.976, green: 0.259, blue: 0.224, alpha: 1)
        let idle = UIColor(red: 0.604, green: 0.631, blue: 0.678, alpha: 1)

        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = .white
        appearance.shadowColor = UIColor(red: 0.937, green: 0.945, blue: 0.957, alpha: 1)

        let normalFont = UIFont(name: "MiSans-Demibold", size: 10) ?? UIFont.systemFont(ofSize: 10, weight: .medium)
        let selectedFont = UIFont(name: "MiSans-Bold", size: 10) ?? UIFont.systemFont(ofSize: 10, weight: .semibold)
        let normalAttrs: [NSAttributedString.Key: Any] = [.font: normalFont, .foregroundColor: idle]
        let selectedAttrs: [NSAttributedString.Key: Any] = [.font: selectedFont, .foregroundColor: accent]

        for item in [appearance.stackedLayoutAppearance, appearance.inlineLayoutAppearance, appearance.compactInlineLayoutAppearance] {
            item.normal.titleTextAttributes = normalAttrs
            item.selected.titleTextAttributes = selectedAttrs
            item.normal.iconColor = idle
            item.selected.iconColor = accent
            item.normal.badgeBackgroundColor = accent
        }

        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }
}
