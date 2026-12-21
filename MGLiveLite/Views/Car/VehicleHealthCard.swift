import SwiftUI

/// 车辆健康卡片：核心部件状态 + 四轮胎压 + 保养提醒
struct VehicleHealthCard: View {
    @EnvironmentObject private var store: GarageStore

    var body: some View {
        let v = store.vehicle
        let items = v.healthItems
        let warned = items.contains { $0.isWarning } || !v.tiresNormal

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                SectionHeader(title: "车辆健康", subtitle: "基于最近一次车况上报")
                Pill(
                    text: warned ? "需关注" : "状态良好",
                    icon: warned ? "exclamationmark.circle.fill" : "checkmark.circle.fill",
                    tint: warned ? Theme.amber : Theme.green,
                    background: warned ? Theme.amberSoft : Theme.greenSoft
                )
            }

            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    HStack(spacing: 12) {
                        IconCircle(
                            systemName: item.icon,
                            tint: item.isWarning ? Theme.amber : Theme.inkSecondary,
                            soft: item.isWarning ? Theme.amberSoft : Color(hex: 0xF3F4F7),
                            size: 36
                        )
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title)
                                .font(.mg(14, .semibold))
                                .foregroundStyle(Theme.ink)
                            Text(item.subtitle)
                                .font(.mg(11))
                                .foregroundStyle(item.isWarning ? Theme.amber : Theme.tertiary)
                        }
                        Spacer(minLength: 4)
                        Text(item.isWarning ? "需关注" : "良好")
                            .font(.mg(12, .semibold))
                            .foregroundStyle(item.isWarning ? Theme.amber : Theme.green)
                    }
                    .padding(.vertical, 9)
                    if index < items.count - 1 {
                        Divider().overlay(Theme.line)
                    }
                }
            }

            // 四轮胎压
            HStack(spacing: 8) {
                ForEach(0..<4, id: \.self) { index in
                    let value = index < v.tirePressures.count ? v.tirePressures[index] : 0
                    tireCell(title: String(Vehicle.tirePositions[index].prefix(2)), value: value)
                }
            }

            // 保养提醒
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "wrench.and.screwdriver.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.inkSecondary)
                    Text("下次保养")
                        .font(.mg(12, .medium))
                        .foregroundStyle(Theme.inkSecondary)
                    Spacer()
                    Text(v.hasMaintenanceData
                         ? "剩余 \(v.maintenanceRemainingKm.formatted()) km / \(v.maintenanceRemainingDays) 天"
                         : "真实接口未提供保养数据")
                        .font(v.hasMaintenanceData ? .digits(12, .semibold) : .mg(11))
                        .foregroundStyle(v.hasMaintenanceData ? Theme.ink : Theme.tertiary)
                }
                if v.hasMaintenanceData {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color(hex: 0xF1F3F6))
                            Capsule()
                                .fill(Theme.accent)
                                .frame(width: max(6, geo.size.width * CGFloat(v.maintenanceProgress)))
                        }
                    }
                    .frame(height: 6)
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(hex: 0xFAFBFC)))
        }
        .mgCard(padding: 16)
    }

    private func tireCell(title: String, value: Double) -> some View {
        let warn = value > 0 && !Vehicle.normalTireRange.contains(value)
        return VStack(spacing: 3) {
            Text(title)
                .font(.mg(10))
                .foregroundStyle(Theme.tertiary)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value > 0 ? String(format: "%.1f", value) : "--")
                    .font(.digits(17, .bold))
                    .foregroundStyle(warn ? Theme.amber : Theme.ink)
                Text("bar")
                    .font(.digits(9, .medium))
                    .foregroundStyle(Theme.tertiary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(warn ? Theme.amberSoft.opacity(0.7) : Color(hex: 0xFAFBFC)))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(warn ? Theme.amber.opacity(0.35) : Color(hex: 0xF0F1F4), lineWidth: 0.8)
        )
    }
}
