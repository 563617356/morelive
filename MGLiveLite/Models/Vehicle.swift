import Foundation

/// 能源类型（2.3.1 演示只保留纯电车型，结构上预留扩展）
enum EnergyType: String, Codable, Hashable {
    case ev
}

/// 车辆健康项
struct HealthItem: Identifiable {
    var id: String { title }
    let title: String
    let subtitle: String
    let icon: String
    let isWarning: Bool
}

/// 车辆状态模型（对应原包 `vp/1.1/getVehicleStatus`、`car/vehicle/getEntireCarInfo` 的字段集合，这里做精简）
struct Vehicle: Identifiable, Equatable, Codable {
    // 身份
    let id: UUID = UUID()
    var nickname: String = ""
    var modelName: String = ""
    var plate: String = ""
    var vin: String = ""
    var energyType: EnergyType = .ev

    // 能源
    var soc: Int = 80                    // 电量百分比
    var fullRangeKm: Int = 520           // 满电续航
    var odometerKm: Int = 0              // 总里程
    var batteryCapacityKWh: Double = 64

    // 充电
    var isCharging: Bool = false
    var chargeLimit: Int = 90
    var chargePowerKw: Double = 0
    var chargeRemainingMinutes: Int = 0
    var isChargeScheduled: Bool = false

    // 车身
    var isLocked: Bool = true
    var isOnline: Bool = true
    var doorsClosed: Bool = true
    var windowsClosed: Bool = true
    var trunkClosed: Bool = true
    var frunkClosed: Bool = true
    var hoodClosed: Bool = true

    // 空调与舒适
    var acOn: Bool = false
    var acTemperature: Double = 24
    var seatHeatingLevel: Int = 0
    var seatVented: Bool = false
    var steeringHeating: Bool = false
    var airClean: Bool = false
    var sentinelOn: Bool = false

    // 传感数值
    var tirePressures: [Double] = [2.4, 2.4, 2.4, 2.4] // 左前、右前、左后、右后（bar）
    var batteryVoltage: Double = 12.6
    var interiorTemp: Double = 26
    var exteriorTemp: Double = 29
    var lastUpdated: Date = Date()

    // 保养
    var maintenanceRemainingKm: Int = 2300
    var maintenanceRemainingDays: Int = 88
}

// MARK: - 派生状态

extension Vehicle {
    static let tirePositions = ["左前轮", "右前轮", "左后轮", "右后轮"]
    static let normalTireRange: ClosedRange<Double> = 2.2...2.8

    var rangeKm: Int {
        Int((Double(soc) / 100.0 * Double(fullRangeKm)).rounded())
    }

    var chargeProgress: Double {
        min(1.0, Double(soc) / Double(max(chargeLimit, 1)))
    }

    var lockStateText: String { isLocked ? "已上锁" : "已解锁" }
    var windowStateText: String { windowsClosed ? "已关闭" : "未关闭" }

    /// 是否是真实接口数据（没有保养数据）
    var hasMaintenanceData: Bool { maintenanceRemainingKm >= 0 && maintenanceRemainingDays >= 0 }

    var tiresNormal: Bool {
        // 0 表示接口未上报，不参与判断
        tirePressures.allSatisfy { $0 <= 0 || Vehicle.normalTireRange.contains($0) }
    }

    var tireWarningIndex: Int? {
        tirePressures.firstIndex { $0 > 0 && !Vehicle.normalTireRange.contains($0) }
    }

    /// 充电中心 3D 电池包资源名（10% 一档，四舍五入）
    var batteryAssetName: String {
        let level = min(100, max(10, ((soc + 5) / 10) * 10))
        return "BatteryGreen\(level)"
    }

    var healthItems: [HealthItem] {
        var items: [HealthItem] = []
        if hasMaintenanceData {
            items = [
                HealthItem(title: "动力电池", subtitle: "SOH 97% · 温度正常", icon: "bolt.fill", isWarning: false),
                HealthItem(title: "驱动电机", subtitle: "运行参数正常", icon: "gearshape.fill", isWarning: false),
                HealthItem(title: "制动系统", subtitle: "制动液位正常", icon: "octagon.fill", isWarning: false)
            ]
        } else {
            // 真实接口（getVehicleStatus）没有 SOH / 制动液等数据，只用真实字段拼装
            items = [
                HealthItem(title: "动力电池", subtitle: "电量 \(soc)% · 续航 \(rangeKm) km", icon: "bolt.fill", isWarning: false),
                HealthItem(title: "12V 蓄电池", subtitle: String(format: "%.1f V", batteryVoltage), icon: "battery.75", isWarning: batteryVoltage > 0 && batteryVoltage < 11.8),
                HealthItem(title: "车辆总线", subtitle: isOnline ? "can_bus 上报正常" : "未上报 / 车辆离线", icon: "gearshape.fill", isWarning: !isOnline)
            ]
        }
        if let index = tireWarningIndex {
            let value = String(format: "%.1f", tirePressures[index])
            items.append(HealthItem(title: "轮胎", subtitle: "\(Vehicle.tirePositions[index]) \(value) bar 偏低", icon: "target", isWarning: true))
        } else {
            items.append(HealthItem(title: "轮胎", subtitle: "四轮胎压正常", icon: "target", isWarning: false))
        }
        return items
    }

    /// 距上次保养已行驶占比（假设保养周期 10000 km）
    var maintenanceProgress: Double {
        guard hasMaintenanceData else { return 0 }
        let used = 1.0 - Double(maintenanceRemainingKm) / 10000.0
        return max(0, min(1, used))
    }
}
