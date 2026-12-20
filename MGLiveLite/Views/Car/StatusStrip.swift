import SwiftUI

/// 车身状态横向滚动条：车锁 / 车窗 / 后备箱 / 胎压 / 空调 / 哨兵，点击进入完整车辆状态
struct StatusStrip: View {
    let vehicle: Vehicle
    var onTap: () -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                chip(
                    icon: vehicle.isLocked ? "lock.fill" : "lock.open.fill",
                    title: "车锁",
                    value: vehicle.lockStateText,
                    warning: !vehicle.isLocked
                )
                chip(
                    icon: "rectangle.split.3x1",
                    title: "车窗",
                    value: vehicle.windowStateText,
                    warning: !vehicle.windowsClosed
                )
                chip(
                    icon: "suitcase.fill",
                    title: "后备箱",
                    value: vehicle.trunkClosed ? "已关闭" : "已开启",
                    warning: !vehicle.trunkClosed
                )
                chip(
                    icon: "target",
                    title: "胎压",
                    value: vehicle.tiresNormal ? "正常" : "需关注",
                    warning: !vehicle.tiresNormal
                )
                chip(
                    icon: "snowflake",
                    title: "空调",
                    value: vehicle.acOn ? "\(Int(vehicle.acTemperature))℃" : "已关闭",
                    warning: false
                )
                chip(
                    icon: "shield.lefthalf.filled",
                    title: "哨兵",
                    value: vehicle.sentinelOn ? "已开启" : "已关闭",
                    warning: false
                )
            }
            .padding(.vertical, 2)
        }
    }

    private func chip(icon: String, title: String, value: String, warning: Bool) -> some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 5) {
                    Image(systemName: icon)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(warning ? Theme.amber : Theme.inkSecondary)
                    Text(title)
                        .font(.mg(11))
                        .foregroundStyle(Theme.tertiary)
                }
                Text(value)
                    .font(.mg(13, .semibold))
                    .foregroundStyle(warning ? Theme.amber : Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .frame(width: 112, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(warning ? Theme.amber.opacity(0.35) : Color(hex: 0xEEF0F4), lineWidth: 0.8)
            )
        }
        .buttonStyle(PressableCardButtonStyle())
    }
}
