import SwiftUI

/// 充电中心卡片：复用原包 Flutter 充电中心的 3D 电池包图（按电量分档），支持上限选择与开始/停止充电
struct ChargingCard: View {
    @EnvironmentObject private var store: GarageStore

    var body: some View {
        let v = store.vehicle
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                SectionHeader(
                    title: "充电中心",
                    subtitle: v.isCharging ? "预计 \(v.chargeRemainingMinutes) 分钟充至 \(v.chargeLimit)%" : "设置充电上限，按需补能"
                )
                Pill(
                    text: v.isCharging ? "充电中" : "未充电",
                    icon: v.isCharging ? "bolt.fill" : nil,
                    tint: v.isCharging ? Theme.green : Theme.inkSecondary,
                    background: v.isCharging ? Theme.greenSoft : Color(hex: 0xF1F3F6)
                )
            }

            HStack(alignment: .center, spacing: 10) {
                Image(v.batteryAssetName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 148)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text("\(v.soc)")
                            .font(.digits(34, .bold))
                            .foregroundStyle(Theme.ink)
                            .contentTransition(.numericText())
                        Text("%")
                            .font(.digits(14, .medium))
                            .foregroundStyle(Theme.tertiary)
                        Text("/ 上限 \(v.chargeLimit)%")
                            .font(.mg(11))
                            .foregroundStyle(Theme.tertiary)
                            .padding(.leading, 4)
                    }
                    if v.isCharging {
                        Text("\(String(format: "%.1f", v.chargePowerKw)) kW · 正在充电")
                            .font(.mg(12, .semibold))
                            .foregroundStyle(Theme.green)
                    } else {
                        Text("距离充电上限还差 \(max(0, v.chargeLimit - v.soc))%")
                            .font(.mg(12))
                            .foregroundStyle(Theme.inkSecondary)
                    }
                    Text(store.dataSource == .live
                         ? "满电续航约 \(v.fullRangeKm) km（按当前电量与续航估算）"
                         : "电池容量 \(String(format: "%.0f", v.batteryCapacityKWh)) kWh · 满电续航 \(v.fullRangeKm) km")
                        .font(.mg(10))
                        .foregroundStyle(Theme.tertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }

            // 充电上限
            HStack(spacing: 8) {
                Text("充电上限")
                    .font(.mg(12, .medium))
                    .foregroundStyle(Theme.inkSecondary)
                Spacer()
                ForEach([80, 90, 100], id: \.self) { limit in
                    let selected = v.chargeLimit == limit
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { store.setChargeLimit(limit) }
                    } label: {
                        Text("\(limit)%")
                            .font(.digits(12, .semibold))
                            .foregroundStyle(selected ? .white : Theme.inkSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(selected ? Theme.ink : Color(hex: 0xF3F4F7)))
                    }
                    .buttonStyle(.plain)
                    .disabled(store.dataSource == .live)
                    .opacity(store.dataSource == .live && !selected ? 0.45 : 1)
                }
            }

            if store.dataSource == .live {
                Text("真实接口模式下仅展示实时电量与充电状态，充电上限设置尚未接入真实指令。")
                    .font(.mg(10))
                    .foregroundStyle(Theme.tertiary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button {
                store.send(v.isCharging ? .stopCharging : .startCharging)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: v.isCharging ? "stop.fill" : "bolt.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text(v.isCharging ? "停止充电" : "立即充电")
                        .font(.mg(14, .bold))
                }
                .foregroundStyle(v.isCharging ? Theme.ink : .white)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(v.isCharging ? Color(hex: 0xF1F3F6) : Theme.accent)
                )
            }
            .buttonStyle(PressableCardButtonStyle())
        }
        .mgCard(padding: 16)
        .animation(.easeInOut(duration: 0.25), value: v.soc)
    }
}
