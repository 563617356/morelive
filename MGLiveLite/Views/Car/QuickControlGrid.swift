import SwiftUI

/// 远程车控 8 宫格：上锁/解锁、寻车、空调、后备箱、车窗、座椅加热、方向盘加热、哨兵模式
struct QuickControlGrid: View {
    @EnvironmentObject private var store: GarageStore

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        let v = store.vehicle
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "远程车控", subtitle: "点击即执行 · 执行结果同步到消息中心")
            LazyVGrid(columns: columns, spacing: 10) {
                control(.toggleLock, title: v.isLocked ? "解锁" : "上锁", icon: v.isLocked ? "lock.open.fill" : "lock.fill", active: !v.isLocked, activeTint: Theme.amber, activeSoft: Theme.amberSoft)
                control(.findCar, title: "寻车", icon: "dot.radiowaves.left.and.right", active: false)
                control(.toggleAC, title: "空调", icon: "snowflake", active: v.acOn)
                control(.toggleTrunk, title: "后备箱", icon: "suitcase.fill", active: !v.trunkClosed)
                control(.toggleWindows, title: "车窗", icon: "rectangle.split.3x1", active: !v.windowsClosed, activeTint: Theme.amber, activeSoft: Theme.amberSoft)
                control(.toggleSeatHeating, title: "座椅加热", icon: "flame.fill", active: v.seatHeatingLevel > 0)
                control(.toggleSteeringHeating, title: "方向盘加热", icon: "steeringwheel", active: v.steeringHeating)
                control(.toggleSentinel, title: "哨兵模式", icon: "shield.lefthalf.filled", active: v.sentinelOn)
            }
        }
        .mgCard(padding: 16)
    }

    private func control(
        _ action: CarAction,
        title: String,
        icon: String,
        active: Bool,
        activeTint: Color = Theme.accent,
        activeSoft: Color = Theme.accentSoft
    ) -> some View {
        Button {
            store.send(action)
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(active ? activeSoft : Color(hex: 0xF3F4F7))
                        .frame(width: 46, height: 46)
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(active ? activeTint : Theme.inkSecondary)
                }
                Text(title)
                    .font(.mg(12, .medium))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(active ? Color(hex: 0xFFF9F8) : Color(hex: 0xFAFBFC))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(active ? activeTint.opacity(0.35) : Color(hex: 0xF0F1F4), lineWidth: 0.8)
            )
        }
        .buttonStyle(PressableCardButtonStyle())
    }
}
