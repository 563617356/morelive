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
                    liveExtraCards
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

    // MARK: 真实接口扩展信息（车主账号实测接口）

    @ViewBuilder
    private var liveExtraCards: some View {
        let e = store.currentExtras
        if store.dataSource == .live {
            if e.hasLocation { locationCard(e) }
            extendedCard(e)
            profileCard(e)
            bluetoothCard(e)
            capabilityCard(e)
        }
    }

    private func rowsCard(title: String, subtitle: String?, rows: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeader(title: title, subtitle: subtitle)
                .padding(.bottom, 8)
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                infoRow(row.0, row.1)
                if index < rows.count - 1 {
                    Divider().overlay(Theme.line)
                }
            }
        }
        .mgCard(padding: 16)
    }

    /// 位置 / 隐私 / 告警：`vehicle_position`、`vehicle_security`、`vehicle_alerts`
    private func locationCard(_ e: VehicleExtras) -> some View {
        var rows: [(String, String)] = []
        if let lat = e.latitude, let lon = e.longitude {
            rows.append(("GPS 坐标", String(format: "%.6f, %.6f", lat, lon)))
        }
        if let altitude = e.altitude { rows.append(("海拔", "\(Int(altitude)) m")) }
        if let satellites = e.satellites { rows.append(("卫星数", "\(satellites)")) }
        if let gpsStatus = e.gpsStatus { rows.append(("GPS 状态码", "\(gpsStatus)")) }
        if let gpsTime = e.gpsTime { rows.append(("定位时间", MGTimestamp.detail(gpsTime))) }
        if let hdop = e.hdop { rows.append(("HDOP", "\(hdop)")) }
        if let authorized = e.positionAuthorized { rows.append(("定位授权", authorized ? "已授权" : "未授权")) }
        if let privacy = e.privacyEnabled { rows.append(("位置隐私", privacy ? "已开启" : "未开启")) }
        let alertText: String
        if e.alerts.isEmpty {
            alertText = "无"
        } else if e.alerts.count == 1 {
            alertText = e.alerts[0]
        } else {
            alertText = "\(e.alerts.count) 条：" + e.alerts.prefix(3).joined(separator: "；")
        }
        rows.append(("车辆告警", alertText))
        return rowsCard(
            title: "位置与隐私",
            subtitle: "vehicle_position / vehicle_security / vehicle_alerts",
            rows: rows
        )
    }

    /// 扩展车况：`vehicle_value` 中此前未映射的数值字段（状态码只展示原始值，不臆测语义）
    private func extendedCard(_ e: VehicleExtras) -> some View {
        var rows: [(String, String)] = []
        if let v = e.battery12VPercent { rows.append(("12V 电量", "\(v / 10)%（原始值 \(v)）")) }
        if let v = e.chargeStatusCode { rows.append(("充电状态码", "\(v)")) }
        if let v = e.powerMode { rows.append(("电源模式", "\(v)")) }
        if let v = e.batteryLatticeNumber { rows.append(("电池串数", "\(v)")) }
        if let v = e.vehicleAlarmStatus { rows.append(("整车报警状态码", "\(v)")) }
        if let v = e.fotaStatus { rows.append(("FOTA 状态码", "\(v)")) }
        if let v = e.speed { rows.append(("车速", String(format: "%.0f km/h", v))) }
        if let v = e.heading { rows.append(("航向角", String(format: "%.0f°", v))) }
        if let v = e.exteriorPm25 { rows.append(("车外 PM2.5", "\(v)")) }
        if let v = e.interiorPm25 { rows.append(("车内 PM2.5", "\(v)")) }
        if let v = e.remoteClimateStatus { rows.append(("远程空调状态码", "\(v)")) }
        if let v = e.lastKeySeen { rows.append(("last_key_seen", "\(v)")) }
        if rows.isEmpty { rows.append(("扩展字段", "接口未返回")) }
        return rowsCard(
            title: "扩展车况",
            subtitle: "vp/1.2/getVehicleStatus 未映射字段 · 状态码为接口原始值",
            rows: rows
        )
    }

    /// 车辆档案：`findBoundVehicleInfo` + `checkRealNameStatus`
    private func profileCard(_ e: VehicleExtras) -> some View {
        var rows: [(String, String)] = []
        if let series = e.seriesName {
            let suffix = e.seriesId.map { " · ID \($0)" } ?? ""
            rows.append(("车系", series + suffix))
        }
        if let code = e.projectCode { rows.append(("项目代码", code)) }
        if let phone = e.servicePhone { rows.append(("客服电话", phone)) }
        if let bind = e.bindTime { rows.append(("绑定时间", MGTimestamp.detail(bind))) }
        if let lite = e.isLite { rows.append(("精简版车辆", lite ? "是" : "否")) }
        if let realName = e.realName {
            let id = realName.maskedId.isEmpty ? "" : " · \(realName.maskedId)"
            rows.append(("实名核验（checkRealNameStatus）", (realName.verified ? "已实名" : "未实名") + id))
        }
        if let flag = e.realNameAuthFlag { rows.append(("实名认证（车辆档案）", flag ? "是" : "否")) }
        if let code = e.realNameStatusCode { rows.append(("实名状态码", "\(code)")) }
        if let pin = e.pinCodeFlag { rows.append(("PIN 码", pin ? "已设置" : "未设置")) }
        for pin in e.pinStatuses {
            rows.append(("PIN 配置", pin.text))
        }
        if rows.isEmpty { rows.append(("车辆档案", "接口未返回")) }
        return rowsCard(
            title: "车辆档案",
            subtitle: "findBoundVehicleInfo / checkRealNameStatus",
            rows: rows
        )
    }

    /// 蓝牙钥匙：只展示状态与有效期，不展示、不落盘 `secret_key` / `aes_key`
    @ViewBuilder
    private func bluetoothCard(_ e: VehicleExtras) -> some View {
        if let key = e.bluetoothKey {
            let rows: [(String, String)] = [
                ("钥匙状态", key.statusText),
                ("有效期", key.validityText),
                ("遥控泊车", key.remoteParkSupported ? "支持" : "不支持"),
                ("密钥材料", key.hasSecret ? "接口已下发（不展示、不落盘）" : "未下发")
            ]
            rowsCard(
                title: "蓝牙钥匙",
                subtitle: "user/1.0/bluetoothAndDigitalKeys",
                rows: rows
            )
        }
    }

    /// 能力与资源：`getFuncByVin` / `queryCombinationPlanV2` / `getVehResType` / `checkTtsAuthority` / `mqttAuthApi` / 车图资源包
    private func capabilityCard(_ e: VehicleExtras) -> some View {
        var rows: [(String, String)] = []
        if !e.functionPermissions.isEmpty {
            rows.append(("功能权限", "\(e.functionPermissions.count) 项 · 已启用 \(e.enabledFunctionCount) 项"))
        }
        if let count = e.combinationPlanCount { rows.append(("组合场景方案", "\(count) 个")) }
        if let count = e.resourceTypeCount { rows.append(("车辆资源类型", "\(count) 项")) }
        if let tts = e.ttsAuthorized { rows.append(("TTS 权限", tts ? "已开通" : "未开通（返回空串）")) }
        if let grantee = e.supplementGranteeUserId {
            rows.append(("补充授权用户", grantee))
        } else if e.ttsAuthorized != nil {
            rows.append(("补充授权用户", "无"))
        }
        if e.mqttReady {
            rows.append(("MQTT 临时凭据", "可用（1.0 / 1.1，仅记录可用性，不落盘）"))
        }
        rows.append(("车图资源包", e.imageResourceURL == nil ? "未返回" : "已返回 OSS 链接"))

        return VStack(alignment: .leading, spacing: 0) {
            SectionHeader(
                title: "能力与资源",
                subtitle: "getFuncByVin / queryCombinationPlanV2 / getVehResType / checkTtsAuthority / mqttAuthApi / getImgResourceByVinWithOstype"
            )
            .padding(.bottom, 8)

            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                infoRow(row.0, row.1)
                if index < rows.count - 1 || !e.functionPermissions.isEmpty || e.imageResourceURL != nil {
                    Divider().overlay(Theme.line)
                }
            }

            if !e.functionPermissions.isEmpty {
                DisclosureGroup {
                    Text(e.functionPermissions.map(\.functionCode).joined(separator: " · "))
                        .font(.mg(10))
                        .foregroundStyle(Theme.inkSecondary)
                        .lineSpacing(3)
                        .padding(.top, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } label: {
                    Text("功能权限码（\(e.functionPermissions.count) 项）")
                        .font(.mg(12, .semibold))
                        .foregroundStyle(Theme.ink)
                }
                .tint(Theme.accent)
                .padding(.vertical, 10)
            }

            if let urlString = e.imageResourceURL, let url = URL(string: urlString) {
                Link(destination: url) {
                    HStack(spacing: 5) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 12, weight: .semibold))
                        Text("打开车图资源包（OSS zip）")
                            .font(.mg(12, .semibold))
                    }
                    .foregroundStyle(Theme.accent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.accentSoft))
                }
                .padding(.top, 8)
            }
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
