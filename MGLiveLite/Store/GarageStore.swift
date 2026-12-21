import SwiftUI

// MARK: - 车控指令

enum CarAction: String, Identifiable {
    case toggleLock
    case findCar
    case toggleAC
    case toggleTrunk
    case toggleWindows
    case toggleSeatHeating
    case toggleSteeringHeating
    case toggleSentinel
    case startCharging
    case stopCharging
    case refreshStatus

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .toggleLock: return "lock.fill"
        case .findCar: return "dot.radiowaves.left.and.right"
        case .toggleAC: return "snowflake"
        case .toggleTrunk: return "suitcase.fill"
        case .toggleWindows: return "rectangle.split.3x1"
        case .toggleSeatHeating: return "flame.fill"
        case .toggleSteeringHeating: return "steeringwheel"
        case .toggleSentinel: return "shield.lefthalf.filled"
        case .startCharging, .stopCharging: return "bolt.fill"
        case .refreshStatus: return "arrow.clockwise"
        }
    }
}

/// 指令执行 HUD 的数据
struct CommandExecution: Identifiable {
    enum Phase: Equatable { case sending, success, failure }

    let id: UUID
    var title: String
    var icon: String
    var phase: Phase
    var detail: String

    init(id: UUID = UUID(), title: String, icon: String, phase: Phase, detail: String) {
        self.id = id
        self.title = title
        self.icon = icon
        self.phase = phase
        self.detail = detail
    }
}

// MARK: - GarageStore

/// 本地 Mock 状态仓库：车辆、消息、车控指令模拟、充电进度模拟。
@MainActor
final class GarageStore: ObservableObject {

    enum Tab: Hashable {
        case car
        case messages
    }

    @Published var selectedTab: Tab = .car
    @Published var vehicles: [Vehicle]
    @Published var selectedVehicleID: UUID
    @Published var messages: [VehicleMessage]
    @Published var execution: CommandExecution?

    private var chargeTimer: Timer?

    // MARK: 初始化

    init() {
        let v1 = Vehicle(
            nickname: "小白",
            modelName: "MG4 EV 2026款 520km 四驱性能版",
            plate: "粤B·D56218",
            vin: "LSJA24392RS018526",
            soc: 68,
            fullRangeKm: 520,
            odometerKm: 12486,
            batteryCapacityKWh: 64,
            windowsClosed: false,
            tirePressures: [2.4, 2.1, 2.5, 2.4],
            interiorTemp: 26.5,
            exteriorTemp: 29.0,
            lastUpdated: Date().addingTimeInterval(-120),
            maintenanceRemainingKm: 2300,
            maintenanceRemainingDays: 88
        )
        let v2 = Vehicle(
            nickname: "小紫",
            modelName: "MG Cyberster 2026款 580km 传奇四驱版",
            plate: "粤B·D9F821",
            vin: "LSJA8792RT004412",
            soc: 86,
            fullRangeKm: 580,
            odometerKm: 5321,
            batteryCapacityKWh: 77,
            chargeLimit: 80,
            sentinelOn: true,
            tirePressures: [2.5, 2.5, 2.6, 2.5],
            interiorTemp: 24.8,
            exteriorTemp: 29.0,
            lastUpdated: Date().addingTimeInterval(-60),
            maintenanceRemainingKm: 6400,
            maintenanceRemainingDays: 205
        )
        self.vehicles = [v1, v2]
        self.selectedVehicleID = v1.id
        self.messages = GarageStore.seedMessages(vehicles: [v1, v2])
    }

    /// 退出登录时调用：停止计时器、清空执行中指令、恢复初始演示数据，避免上一位账号的车辆状态残留
    func reset() {
        stopChargeTicker()
        execution = nil
        selectedTab = .car
        let fresh = GarageStore()
        vehicles = fresh.vehicles
        selectedVehicleID = fresh.selectedVehicleID
        messages = fresh.messages
    }

    // MARK: 当前车辆

    var vehicle: Vehicle {
        vehicles.first(where: { $0.id == selectedVehicleID }) ?? vehicles[0]
    }

    func replaceVehicle(_ updated: Vehicle) {
        guard let index = vehicles.firstIndex(where: { $0.id == updated.id }) else { return }
        vehicles[index] = updated
    }

    func selectVehicle(_ id: UUID) {
        guard vehicles.contains(where: { $0.id == id }), id != selectedVehicleID else { return }
        stopChargeTicker()
        execution = nil
        selectedVehicleID = id
        if vehicle.isCharging { startChargeTicker() }
    }

    // MARK: 未读数

    var unreadCount: Int {
        messages.filter { !$0.isRead }.count
    }

    func unreadCount(in category: MessageCategory) -> Int {
        messages.filter { !$0.isRead && (category == .all || $0.kind.category == category) }.count
    }

    // MARK: 消息操作

    func markRead(_ id: UUID) {
        guard let index = messages.firstIndex(where: { $0.id == id }), !messages[index].isRead else { return }
        messages[index].isRead = true
    }

    func markAllRead() {
        for index in messages.indices {
            messages[index].isRead = true
        }
    }

    @discardableResult
    func appendMessage(title: String, body: String, kind: MessageKind, commandName: String? = nil) -> UUID {
        let message = VehicleMessage(
            title: title,
            body: body,
            date: Date(),
            isRead: false,
            kind: kind,
            vehicleName: vehicle.nickname,
            commandName: commandName
        )
        messages.insert(message, at: 0)
        return message.id
    }

    // MARK: 车控指令

    /// 指令标题（按当前车辆状态推导）
    func title(for action: CarAction) -> String {
        let v = vehicle
        switch action {
        case .toggleLock: return v.isLocked ? "解锁车辆" : "上锁车辆"
        case .findCar: return "寻车"
        case .toggleAC: return v.acOn ? "关闭空调" : "开启空调"
        case .toggleTrunk: return v.trunkClosed ? "开启后备箱" : "关闭后备箱"
        case .toggleWindows: return v.windowsClosed ? "车窗通风" : "一键关窗"
        case .toggleSeatHeating: return v.seatHeatingLevel > 0 ? "关闭座椅加热" : "开启座椅加热"
        case .toggleSteeringHeating: return v.steeringHeating ? "关闭方向盘加热" : "开启方向盘加热"
        case .toggleSentinel: return v.sentinelOn ? "关闭哨兵模式" : "开启哨兵模式"
        case .startCharging: return "开始充电"
        case .stopCharging: return "停止充电"
        case .refreshStatus: return "刷新车辆状态"
        }
    }

    /// 发送一条远程指令：先 sending，再串行结算（成功/失败），最后自动收起
    func send(_ action: CarAction) {
        guard execution == nil else { return }

        if !vehicle.isOnline {
            let execID = UUID()
            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                execution = CommandExecution(id: execID, title: "车辆离线", icon: "wifi.slash", phase: .failure, detail: "车辆当前未联网，请稍后重试")
            }
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 1_600_000_000)
                guard let self, self.execution?.id == execID else { return }
                withAnimation(.easeOut(duration: 0.2)) { self.execution = nil }
            }
            return
        }

        let actionTitle = title(for: action)
        let execID = UUID()
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            execution = CommandExecution(id: execID, title: actionTitle, icon: action.icon, phase: .sending, detail: "正在发送指令…")
        }

        Task { [weak self] in
            guard let self else { return }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            let outcome = self.apply(action)
            withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                self.execution = CommandExecution(
                    id: execID,
                    title: actionTitle,
                    icon: action.icon,
                    phase: outcome.ok ? .success : .failure,
                    detail: outcome.detail
                )
            }
            if outcome.ok, let msg = outcome.message {
                self.appendMessage(title: msg.title, body: msg.body, kind: msg.kind, commandName: actionTitle)
            }
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard self.execution?.id == execID else { return }
            withAnimation(.easeOut(duration: 0.2)) { self.execution = nil }
        }
    }

    private struct Outcome {
        let ok: Bool
        let detail: String
        let message: (title: String, body: String, kind: MessageKind)?
    }

    private func apply(_ action: CarAction) -> Outcome {
        var v = vehicle
        v.lastUpdated = Date()

        switch action {
        case .toggleLock:
            v.isLocked.toggle()
            replaceVehicle(v)
            if v.isLocked {
                return Outcome(
                    ok: true,
                    detail: "车辆已上锁，请确认车门与后备箱已关好",
                    message: ("车辆已上锁", "您已通过 App 远程上锁 \(v.nickname)（\(v.plate)），车门与后备箱已同步锁定。", .remote)
                )
            } else {
                return Outcome(
                    ok: true,
                    detail: "车辆已解锁，5 分钟内未开门将自动重锁",
                    message: ("车辆已解锁", "您已通过 App 远程解锁 \(v.nickname)（\(v.plate)）。若 5 分钟内未开启车门，车辆将自动重新上锁。", .remote)
                )
            }

        case .findCar:
            replaceVehicle(v)
            return Outcome(
                ok: true,
                detail: "车辆已鸣笛并闪烁双闪灯 3 次，请注意周边",
                message: ("寻车指令已执行", "已向 \(v.nickname)（\(v.plate)）发送寻车指令，车辆已鸣笛并闪烁双闪灯 3 次。", .remote)
            )

        case .toggleAC:
            v.acOn.toggle()
            replaceVehicle(v)
            if v.acOn {
                return Outcome(
                    ok: true,
                    detail: "空调已开启，设定温度 \(Int(v.acTemperature))℃",
                    message: ("空调已开启", "已远程开启 \(v.nickname) 的空调，设定温度 \(Int(v.acTemperature))℃。当前车内温度 \(String(format: "%.1f", v.interiorTemp))℃，稍后自动调节至设定温度。", .remote)
                )
            } else {
                return Outcome(
                    ok: true,
                    detail: "空调已关闭",
                    message: ("空调已关闭", "已远程关闭 \(v.nickname) 的空调。当前车内温度 \(String(format: "%.1f", v.interiorTemp))℃。", .remote)
                )
            }

        case .toggleTrunk:
            v.trunkClosed.toggle()
            replaceVehicle(v)
            if v.trunkClosed {
                return Outcome(
                    ok: true,
                    detail: "后备箱已关闭",
                    message: ("后备箱已关闭", "\(v.nickname) 的后备箱已关闭并上锁。", .remote)
                )
            } else {
                return Outcome(
                    ok: true,
                    detail: "后备箱已解锁并弹起",
                    message: ("后备箱已开启", "\(v.nickname) 的后备箱已解锁并弹起，取放物品后请及时关闭。", .remote)
                )
            }

        case .toggleWindows:
            v.windowsClosed.toggle()
            replaceVehicle(v)
            if v.windowsClosed {
                return Outcome(
                    ok: true,
                    detail: "全车车窗已关闭",
                    message: ("车窗已关闭", "已通过 App 一键关闭 \(v.nickname) 的全部车窗。", .remote)
                )
            } else {
                return Outcome(
                    ok: true,
                    detail: "全车车窗已开启通风",
                    message: ("车窗已开启", "已通过 App 降下 \(v.nickname) 的车窗进行通风，离车前可再次使用一键关窗。", .remote)
                )
            }

        case .toggleSeatHeating:
            v.seatHeatingLevel = v.seatHeatingLevel > 0 ? 0 : 1
            replaceVehicle(v)
            if v.seatHeatingLevel > 0 {
                return Outcome(
                    ok: true,
                    detail: "主驾座椅加热已开启（1 档）",
                    message: ("座椅加热已开启", "\(v.nickname) 主驾座椅加热已开启（1 档），约 3 分钟后达到舒适温度。", .remote)
                )
            } else {
                return Outcome(
                    ok: true,
                    detail: "主驾座椅加热已关闭",
                    message: ("座椅加热已关闭", "\(v.nickname) 主驾座椅加热已关闭。", .remote)
                )
            }

        case .toggleSteeringHeating:
            v.steeringHeating.toggle()
            replaceVehicle(v)
            if v.steeringHeating {
                return Outcome(
                    ok: true,
                    detail: "方向盘加热已开启",
                    message: ("方向盘加热已开启", "\(v.nickname) 方向盘加热已开启，将在 2 分钟内升温。", .remote)
                )
            } else {
                return Outcome(
                    ok: true,
                    detail: "方向盘加热已关闭",
                    message: ("方向盘加热已关闭", "\(v.nickname) 方向盘加热已关闭。", .remote)
                )
            }

        case .toggleSentinel:
            v.sentinelOn.toggle()
            replaceVehicle(v)
            if v.sentinelOn {
                return Outcome(
                    ok: true,
                    detail: "哨兵模式已开启，车辆将监控周边环境",
                    message: ("哨兵模式已开启", "\(v.nickname) 哨兵模式已开启。驻车期间如检测到碰撞、剐蹭或人员长时间徘徊，将录制视频并推送告警。", .sentinel)
                )
            } else {
                return Outcome(
                    ok: true,
                    detail: "哨兵模式已关闭",
                    message: ("哨兵模式已关闭", "\(v.nickname) 哨兵模式已关闭，录制与告警功能停止。", .sentinel)
                )
            }

        case .startCharging:
            guard v.soc < v.chargeLimit else {
                return Outcome(ok: false, detail: "当前电量已达充电上限 \(v.chargeLimit)%，无需充电。可先调高充电上限。", message: nil)
            }
            v.isCharging = true
            v.chargePowerKw = 7.0
            v.chargeRemainingMinutes = remainMinutes(for: v, power: v.chargePowerKw)
            replaceVehicle(v)
            startChargeTicker()
            return Outcome(
                ok: true,
                detail: "已开始充电，预计 \(v.chargeRemainingMinutes) 分钟充至 \(v.chargeLimit)%",
                message: ("充电已开始", "\(v.nickname) 已开始交流慢充，充电功率 7.0 kW，当前电量 \(v.soc)%，预计 \(v.chargeRemainingMinutes) 分钟充至上限 \(v.chargeLimit)%。", .charging)
            )

        case .stopCharging:
            v.isCharging = false
            v.chargePowerKw = 0
            v.chargeRemainingMinutes = 0
            replaceVehicle(v)
            stopChargeTicker()
            return Outcome(
                ok: true,
                detail: "充电已停止，当前电量 \(v.soc)%",
                message: ("充电已停止", "\(v.nickname) 已停止充电，当前电量 \(v.soc)%，续航 \(v.rangeKm) km。", .charging)
            )

        case .refreshStatus:
            replaceVehicle(v)
            return Outcome(ok: true, detail: "车辆状态已更新 · 刚刚", message: nil)
        }
    }

    // MARK: 充电模拟

    func setChargeLimit(_ limit: Int) {
        var v = vehicle
        v.chargeLimit = max(50, min(100, limit))
        if v.isCharging {
            if v.soc >= v.chargeLimit {
                v.soc = v.chargeLimit
                v.isCharging = false
                v.chargePowerKw = 0
                v.chargeRemainingMinutes = 0
                stopChargeTicker()
            } else {
                v.chargeRemainingMinutes = remainMinutes(for: v, power: v.chargePowerKw)
            }
        }
        v.lastUpdated = Date()
        replaceVehicle(v)
    }

    private func remainMinutes(for v: Vehicle, power: Double) -> Int {
        guard power > 0 else { return 0 }
        let kwh = Double(max(0, v.chargeLimit - v.soc)) / 100.0 * v.batteryCapacityKWh
        return max(1, Int((kwh / power * 60.0).rounded()))
    }

    private func startChargeTicker() {
        chargeTimer?.invalidate()
        chargeTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tickCharging()
            }
        }
    }

    private func stopChargeTicker() {
        chargeTimer?.invalidate()
        chargeTimer = nil
    }

    func tickCharging() {
        var v = vehicle
        guard v.isCharging else {
            stopChargeTicker()
            return
        }
        if v.soc >= v.chargeLimit {
            v.soc = v.chargeLimit
            v.isCharging = false
            v.chargePowerKw = 0
            v.chargeRemainingMinutes = 0
            v.lastUpdated = Date()
            replaceVehicle(v)
            stopChargeTicker()
            appendMessage(
                title: "充电完成",
                body: "\(v.nickname) 已充电至 \(v.chargeLimit)%（充电上限），已自动停止充电。当前续航 \(v.rangeKm) km。",
                kind: .charging,
                commandName: "自动充电"
            )
            return
        }
        v.soc += 1
        v.chargeRemainingMinutes = remainMinutes(for: v, power: v.chargePowerKw)
        v.lastUpdated = Date()
        replaceVehicle(v)
    }

    // MARK: Mock 消息种子

    private static func seedMessages(vehicles: [Vehicle]) -> [VehicleMessage] {
        let n1 = vehicles.first?.nickname ?? "小白"
        let n2 = vehicles.count > 1 ? vehicles[1].nickname : "小紫"
        let now = Date()
        func ago(_ minutes: Double) -> Date { now.addingTimeInterval(-minutes * 60) }

        let list: [VehicleMessage] = [
            VehicleMessage(title: "右前轮胎压偏低", body: "检测到右前轮胎压 2.1 bar，低于建议值 2.3 bar。请尽快检查轮胎是否存在慢漏气，必要时补充胎压。", date: ago(12), isRead: false, kind: .warning, vehicleName: n1, commandName: nil),
            VehicleMessage(title: "空调已开启", body: "已远程开启 \(n1) 的空调，设定温度 24℃。当前车内温度 26.5℃，稍后自动调节至设定温度。", date: ago(48), isRead: false, kind: .remote, vehicleName: n1, commandName: "开启空调"),
            VehicleMessage(title: "车窗未关闭提醒", body: "检测到车辆车窗未完全关闭，离车时请注意车辆安全。可在「爱车 - 远程车控」中使用一键关窗。", date: ago(80), isRead: false, kind: .warning, vehicleName: n1, commandName: nil),
            VehicleMessage(title: "充电完成", body: "\(n1) 已充电至 90%（充电上限），本次充电量 28.6 kWh，已自动停止充电。当前续航 468 km。", date: ago(185), isRead: true, kind: .charging, vehicleName: n1, commandName: "自动充电"),
            VehicleMessage(title: "发现新版本 V2.4.0", body: "本次升级包含智能座舱体验优化、充电策略优化与泊车辅助改进，建议您在驻车时完成升级。", date: ago(305), isRead: false, kind: .ota, vehicleName: n1, commandName: nil),
            VehicleMessage(title: "哨兵模式告警", body: "哨兵模式检测到车辆周边有人员长时间停留，已录制短视频并保存至相册。请留意车辆周边情况。", date: ago(1500), isRead: true, kind: .sentinel, vehicleName: n2, commandName: nil),
            VehicleMessage(title: "保养提醒", body: "\(n1) 距离下次保养还剩 2,300 km（或 88 天），建议提前规划保养时间。", date: ago(1560), isRead: true, kind: .maintenance, vehicleName: n1, commandName: nil),
            VehicleMessage(title: "车辆已解锁", body: "您已通过 App 远程解锁 \(n1)（粤B·D56218）。若 5 分钟内未开启车门，车辆将自动重新上锁。", date: ago(1620), isRead: true, kind: .remote, vehicleName: n1, commandName: "解锁车辆"),
            VehicleMessage(title: "电池预热完成", body: "\(n2) 动力电池温度已升至 22℃，处于最佳工作区间，可正常快充。", date: ago(1700), isRead: true, kind: .charging, vehicleName: n2, commandName: "电池预热"),
            VehicleMessage(title: "新设备登录提醒", body: "您的账号于 2 天前 22:14 在一台新设备上登录。如非本人操作，请及时修改密码并检查绑定车辆。", date: ago(2905), isRead: false, kind: .security, vehicleName: nil, commandName: nil),
            VehicleMessage(title: "车辆离线提醒", body: "\(n2) 已超过 72 小时未上报数据，请检查车辆所在位置的网络信号，或确认车辆是否处于休眠状态。", date: ago(4300), isRead: true, kind: .warning, vehicleName: n2, commandName: nil),
            VehicleMessage(title: "隐私政策更新", body: "我们更新了《隐私政策》中车联网数据收集与使用说明，您可在设置中查看完整内容。", date: ago(7200), isRead: true, kind: .system, vehicleName: nil, commandName: nil),
            VehicleMessage(title: "寻车指令已执行", body: "已向 \(n2)（粤B·D9F821）发送寻车指令，车辆已鸣笛并闪烁双闪灯 3 次。", date: ago(8600), isRead: true, kind: .remote, vehicleName: n2, commandName: "寻车"),
            VehicleMessage(title: "系统维护通知", body: "车联网服务将于本周四 02:00-04:00 进行例行维护，期间远程车控与状态刷新可能出现短暂延迟。", date: ago(10000), isRead: true, kind: .system, vehicleName: nil, commandName: nil)
        ]
        return list.sorted { $0.date > $1.date }
    }
}
