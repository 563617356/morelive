import SwiftUI

/// 车辆状态详情（Sheet）：车身 / 舒适与安全 / 车辆信息，支持刷新（Mock 刷新仅更新时间并弹 HUD）
struct VehicleStatusView: View {
    @EnvironmentObject private var store: GarageStore
    @Environment(\.dismiss) private var dismiss
    @State private var refreshing = false

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    header
                    bodyCard
                    comfortCard
                    tireCard
                    infoCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 28)
            }

            if let execution = store.execution {
                CommandHUD(execution: execution)
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: store.execution?.id)
        .presentationDragIndicator(.visible)
    }

    // MARK: 头部

    private var header: some View {
        let v = store.vehicle
        return HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text("车辆状态")
                    .font(.mg(22, .bold))
                    .foregroundStyle(Theme.ink)
                HStack(spacing: 5) {
                    Circle()
                        .fill(v.isOnline ? Theme.green : Theme.amber)
                        .frame(width: 6, height: 6)
                    Text("\(v.nickname) · \(v.isOnline ? "车辆在线" : "车辆离线") · 更新于 \(MGTimestamp.detail(v.lastUpdated))")
                        .font(.mg(11))
                        .foregroundStyle(Theme.tertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            Spacer(minLength: 4)

            Button {
                refresh()
            } label: {
                HStack(spacing: 5) {
                    if refreshing {
                        ProgressView().controlSize(.small).tint(Theme.accent)
                    } else {
                        Image(systemName: "arrow.clockwise").font(.system(size: 12, weight: .bold))
                    }
                    Text(refreshing ? "刷新中" : "刷新").font(.mg(12, .semibold))
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.white))
                .overlay(Capsule().stroke(Color(hex: 0xEEF0F4), lineWidth: 0.6))
            }
            .buttonStyle(.plain)
            .disabled(refreshing || store.execution != nil)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Color.white))
                    .overlay(Circle().stroke(Color(hex: 0xEEF0F4), lineWidth: 0.6))
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 8)
    }

    // MARK: 车身状态

    private var bodyCard: some View {
        let v = store.vehicle
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "车身状态", subtitle: "车门 / 车窗 / 后备箱 / 前备箱 / 引擎盖 / 车锁")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                stateCell("车门", v.doorsClosed ? "已关闭" : "未关闭", icon: "car.fill", warn: !v.doorsClosed)
                stateCell("车窗", v.windowsClosed ? "已关闭" : "未关闭", icon: "rectangle.split.3x1", warn: !v.windowsClosed)
                stateCell("后备箱", v.trunkClosed ? "已关闭" : "已开启", icon: "suitcase.fill", warn: !v.trunkClosed)
                stateCell("前备箱", v.frunkClosed ? "已关闭" : "已开启", icon: "shippingbox.fill", warn: !v.frunkClosed)
                stateCell("引擎盖", v.hoodClosed ? "已关闭" : "已开启", icon: "exclamationmark.triangle.fill", warn: !v.hoodClosed)
                stateCell("车锁", v.lockStateText, icon: v.isLocked ? "lock.fill" : "lock.open.fill", warn: !v.isLocked)
            }
        }
        .mgCard(padding: 16)
    }

    private func stateCell(_ title: String, _ value: String, icon: String, warn: Bool) -> some View {
        HStack(spacing: 10) {
            IconCircle(
                systemName: icon,
                tint: warn ? Theme.amber : Theme.inkSecondary,
                soft: warn ? Theme.amberSoft : Color(hex: 0xF3F4F7),
                size: 34
            )
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.mg(11))
                    .foregroundStyle(Theme.tertiary)
                Text(value)
                    .font(.mg(13, .semibold))
                    .foregroundStyle(warn ? Theme.amber : Theme.ink)
            }
            Spacer(minLength: 0)
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(warn ? Color(hex: 0xFFFBF5) : Color(hex: 0xFAFBFC))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(warn ? Theme.amber.opacity(0.3) : Color(hex: 0xF0F1F4), lineWidth: 0.8)
        )
    }

    // MARK: 舒适与安全

    private var comfortCard: some View {
        let v = store.vehicle
        return VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: "舒适与安全")
                .padding(.bottom, 8)
            infoRow("空调", v.acOn ? "已开启 · \(Int(v.acTemperature))℃" : "已关闭", highlight: v.acOn)
            Divider().overlay(Theme.line)
            infoRow("座椅加热", v.seatHeatingLevel > 0 ? "已开启 · \(v.seatHeatingLevel) 档" : "已关闭", highlight: v.seatHeatingLevel > 0)
            Divider().overlay(Theme.line)
            infoRow("座椅通风", v.seatVented ? "已开启" : "已关闭", highlight: v.seatVented)
            Divider().overlay(Theme.line)
            infoRow("方向盘加热", v.steeringHeating ? "已开启" : "已关闭", highlight: v.steeringHeating)
            Divider().overlay(Theme.line)
            infoRow("空气净化", v.airClean ? "已开启" : "已关闭", highlight: v.airClean)
            Divider().overlay(Theme.line)
            infoRow("哨兵模式", v.sentinelOn ? "已开启" : "已关闭", highlight: v.sentinelOn)
            Divider().overlay(Theme.line)
            infoRow("车内温度", "\(String(format: "%.1f", v.interiorTemp))℃")
            Divider().overlay(Theme.line)
            infoRow("车外温度", "\(String(format: "%.1f", v.exteriorTemp))℃")
            Divider().overlay(Theme.line)
            infoRow("蓄电池电压", "\(String(format: "%.1f", v.batteryVoltage)) V")
        }
        .mgCard(padding: 16)
    }

    // MARK: 胎压

    private var tireCard: some View {
        let v = store.vehicle
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                SectionHeader(title: "胎压", subtitle: "建议范围 2.2 - 2.8 bar")
                Pill(
                    text: v.tiresNormal ? "正常" : "需关注",
                    tint: v.tiresNormal ? Theme.green : Theme.amber,
                    background: v.tiresNormal ? Theme.greenSoft : Theme.amberSoft
                )
            }
            HStack(spacing: 8) {
                ForEach(0..<4, id: \.self) { index in
                    let value = index < v.tirePressures.count ? v.tirePressures[index] : 0
                    let warn = !Vehicle.normalTireRange.contains(value)
                    VStack(spacing: 4) {
                        Text(Vehicle.tirePositions[index])
                            .font(.mg(10))
                            .foregroundStyle(Theme.tertiary)
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text(String(format: "%.1f", value))
                                .font(.digits(20, .bold))
                                .foregroundStyle(warn ? Theme.amber : Theme.ink)
                            Text("bar")
                                .font(.digits(10, .medium))
                                .foregroundStyle(Theme.tertiary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(warn ? Theme.amberSoft.opacity(0.7) : Color(hex: 0xFAFBFC)))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(warn ? Theme.amber.opacity(0.35) : Color(hex: 0xF0F1F4), lineWidth: 0.8)
                    )
                }
            }
        }
        .mgCard(padding: 16)
    }

    // MARK: 车辆信息

    private var infoCard: some View {
        let v = store.vehicle
        return VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: "车辆信息")
                .padding(.bottom, 8)
            infoRow("昵称", v.nickname)
            Divider().overlay(Theme.line)
            infoRow("车型", v.modelName)
            Divider().overlay(Theme.line)
            infoRow("车牌", v.plate)
            Divider().overlay(Theme.line)
            infoRow("VIN", v.vin)
            Divider().overlay(Theme.line)
            infoRow("总里程", "\(v.odometerKm.formatted()) km")
            Divider().overlay(Theme.line)
            infoRow("满电续航", "\(v.fullRangeKm) km")
            Divider().overlay(Theme.line)
            infoRow("充电上限", store.dataSource == .live ? "未接入" : "\(v.chargeLimit)%")
        }
        .mgCard(padding: 16)
    }

    // MARK: 行组件

    private func infoRow(_ title: String, _ value: String, highlight: Bool = false) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.mg(12))
                .foregroundStyle(Theme.tertiary)
            Spacer(minLength: 8)
            Text(value)
                .font(.mg(12, .semibold))
                .foregroundStyle(highlight ? Theme.accent : Theme.ink)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 10)
    }

    // MARK: 刷新

    private func refresh() {
        guard !refreshing, store.execution == nil else { return }
        refreshing = true
        store.send(.refreshStatus)
        // 真实接口需要等车端上报后重新拉取，耗时更长
        let nanoseconds: UInt64 = store.dataSource == .live ? 3_800_000_000 : 1_200_000_000
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: nanoseconds)
            refreshing = false
        }
    }
}

#Preview {
    VehicleStatusView()
        .environmentObject(GarageStore())
}
