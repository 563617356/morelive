import Foundation

// MARK: - JSON 取值辅助

/// 网关返回的 JSON 是 `[String: Any]`，数值可能是 NSNumber / String / NSNull。
/// 这里提供一组容错取值方法，避免每处都写一堆类型判断。
extension Dictionary where Key == String, Value == Any {
    func mgInt(_ key: String) -> Int? {
        if let n = self[key] as? NSNumber { return n.intValue }
        if let s = self[key] as? String { return Int(s) }
        return nil
    }

    func mgDouble(_ key: String) -> Double? {
        if let n = self[key] as? NSNumber { return n.doubleValue }
        if let s = self[key] as? String { return Double(s) }
        return nil
    }

    func mgBool(_ key: String) -> Bool? {
        if let n = self[key] as? NSNumber { return n.boolValue }
        if let s = self[key] as? String {
            let lower = s.lowercased()
            if lower == "true" || lower == "1" { return true }
            if lower == "false" || lower == "0" { return false }
            return nil
        }
        return nil
    }

    func mgString(_ key: String) -> String? {
        if let s = self[key] as? String { return s }
        if let n = self[key] as? NSNumber { return n.stringValue }
        return nil
    }
}

// MARK: - 网关数据 → 本地模型

/// 把真实接口返回映射成界面使用的 `Vehicle` / `VehicleMessage`。
///
/// 字段对应关系（实测 `vp/1.2/getVehicleStatus`）：
/// - 电量：`vehicle_value.battery_pack_prc` 为千分比（596 → 59.6%，四舍五入 60%）
/// - 续航：`vehicle_value.driving_range` / `battery_pack_range`（km）
/// - 车锁 / 门窗：`vehicle_state.lock`、`driver_door`、`window`、`boot`、`bonnet` …
/// - 充电：`vehicle_state.charge`；剩余时间 `vehicle_value.chrgng_rmnng_time`（1023 为无效值）
/// - 胎压：`front_left_tyre_pressure` 等，单位 kPa（236 → 2.36 bar）
/// - 12V 电瓶：`vehicle_value.vehicle_battery` 单位 0.01V（1230 → 12.30V）
/// - 更新时间：`update_time` 毫秒时间戳
enum LiveMapper {

    // MARK: 车辆

    /// 首次拉取：用车辆概要 + 详情 + 全量状态构造完整车辆
    static func vehicle(summary: [String: Any], info: [String: Any], status: [String: Any]) -> Vehicle {
        let vin = info.mgString("vin") ?? summary.mgString("vin") ?? ""
        let modelCode = info.mgString("model_name") ?? summary.mgString("model_name") ?? ""
        let series = info.mgString("series_name") ?? (modelCode.isEmpty ? "MG" : "MG \(modelCode)")
        let plate = info.mgString("vehicle_no") ?? summary.mgString("vehicle_no") ?? ""
        let relation = info.mgString("relation") ?? summary.mgString("relation") ?? ""

        var modelName = series
        switch relation {
        case "1": modelName = "\(series) · 车主"
        case "2": modelName = "\(series) · 授权用户"
        default: break
        }

        // 真实数据里没有「电池容量」，按满电续航粗略估算（仅用于界面展示，会在说明里标注）
        let values = status["vehicle_value"] as? [String: Any] ?? [:]
        let estimatedCapacity = Double(values.mgInt("battery_pack_range") ?? values.mgInt("driving_range") ?? 0) * 0.125

        let base = Vehicle(
            nickname: "我的爱车",
            modelName: modelName,
            plate: plate,
            vin: vin,
            batteryCapacityKWh: estimatedCapacity > 0 ? estimatedCapacity.rounded() : 0,
            // 真实接口未返回保养数据，用 -1 表示「暂无」
            maintenanceRemainingKm: -1,
            maintenanceRemainingDays: -1
        )
        return apply(status: status, to: base)
    }

    /// 刷新：只更新动态字段，保留昵称 / 车型 / VIN 等基础信息
    static func apply(status: [String: Any], to base: Vehicle) -> Vehicle {
        var v = base
        let state = status["vehicle_state"] as? [String: Any] ?? [:]
        let value = status["vehicle_value"] as? [String: Any] ?? [:]

        // 电量与续航
        if let perMille = value.mgDouble("battery_pack_prc") {
            v.soc = min(100, max(0, Int((perMille / 10.0).rounded())))
        }
        let range = value.mgInt("driving_range") ?? value.mgInt("battery_pack_range") ?? 0
        if v.soc > 0, range > 0 {
            v.fullRangeKm = Int((Double(range) * 100.0 / Double(v.soc)).rounded())
        } else if range > 0 {
            v.fullRangeKm = range
        }
        if let odometer = value.mgInt("odometer") {
            v.odometerKm = odometer
        }

        // 充电
        v.isCharging = state.mgBool("charge") ?? false
        if let remain = value.mgInt("chrgng_rmnng_time"), remain >= 0, remain < 1023 {
            v.chargeRemainingMinutes = remain
        } else {
            v.chargeRemainingMinutes = 0
        }
        v.chargePowerKw = 0

        // 车身
        v.isLocked = state.mgBool("lock") ?? v.isLocked
        v.isOnline = state.mgBool("can_bus") ?? state.mgBool("vehicle_battery_connected") ?? v.isOnline

        let doorKeys = ["door", "driver_door", "passenger_door", "rear_left_door", "rear_right_door"]
        let windowKeys = ["window", "driver_window", "passenger_window", "rear_left_window", "rear_right_window", "sunroof"]
        v.doorsClosed = !doorKeys.contains { state.mgBool($0) == true }
        v.windowsClosed = !windowKeys.contains { state.mgBool($0) == true }
        let bootOpen = state.mgBool("boot") ?? false
        let hoodOpen = state.mgBool("bonnet") ?? false
        v.trunkClosed = !bootOpen
        v.frunkClosed = !hoodOpen
        v.hoodClosed = !hoodOpen

        // 空调与舒适
        let climateStatus = value.mgInt("climate_on_off_status") ?? 0
        v.acOn = (state.mgBool("climate") ?? false) || climateStatus > 0
        if let target = value.mgDouble("target_temperature"), target > 0 {
            v.acTemperature = target
        }
        v.seatHeatingLevel = value.mgInt("localfront_left_seat_heat_level") ?? 0
        v.seatVented = (value.mgInt("localfront_left_seat_vent_level") ?? 0) > 0
        v.steeringHeating = (value.mgInt("steer_heat_level") ?? 0) > 0
        v.airClean = state.mgBool("air_clean") ?? false
        // 哨兵状态需要 vp/1.0/getSentinelStatus（授权账号无权限），真实模式一律显示关闭
        v.sentinelOn = false

        // 胎压 kPa → bar（顺序：左前 / 右前 / 左后 / 右后；接口未上报时为 0）
        let tyres: [Double] = [
            value.mgDouble("front_left_tyre_pressure") ?? 0,
            value.mgDouble("front_right_tyre_pressure") ?? 0,
            value.mgDouble("rear_left_tyre_pressure") ?? 0,
            value.mgDouble("rear_right_tyre_pressure") ?? 0
        ]
        v.tirePressures = tyres.map { $0 > 0 ? ($0 / 100.0) : 0 }

        // 12V 电瓶（0.01V）与温度
        if let raw = value.mgDouble("vehicle_battery"), raw > 0 {
            v.batteryVoltage = raw / 100.0
        }
        v.interiorTemp = value.mgDouble("interior_temperature") ?? 0
        v.exteriorTemp = value.mgDouble("exterior_temperature") ?? 0

        // 更新时间（毫秒）
        let updatedMs = value.mgDouble("update_time") ?? state.mgDouble("update_time") ?? 0
        if updatedMs > 0 {
            v.lastUpdated = Date(timeIntervalSince1970: updatedMs / 1000.0)
        }
        return v
    }

    // MARK: 消息

    private static let sendTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Asia/Shanghai")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    /// 真实消息（`msg/1.1/queryMsgV3` 的 data 元素）：msgCat / topicCode / msgTitle / msgContent / sendTime / parameter
    static func message(from raw: [String: Any]) -> VehicleMessage? {
        let title = raw.mgString("msgTitle") ?? ""
        let content = raw.mgString("msgContent") ?? ""
        guard !(title.isEmpty && content.isEmpty) else { return nil }

        let topic = raw.mgString("topicCode") ?? ""
        var date = Date()
        if let text = raw.mgString("sendTime"), let parsed = sendTimeFormatter.date(from: text) {
            date = parsed
        } else if let paramText = raw.mgString("parameter"),
                  let paramData = paramText.data(using: .utf8),
                  let param = (try? JSONSerialization.jsonObject(with: paramData)) as? [String: Any],
                  let pushMs = param.mgDouble("push_time"), pushMs > 0 {
            date = Date(timeIntervalSince1970: pushMs / 1000.0)
        }

        return VehicleMessage(
            title: title.isEmpty ? "消息" : title,
            body: content,
            date: date,
            isRead: false,
            kind: classify(topic: topic, title: title, content: content),
            vehicleName: nil,
            commandName: nil
        )
    }

    /// 按主题码 / 标题 / 正文关键词归类到复刻版的 8 种消息类型
    static func classify(topic: String, title: String, content: String) -> MessageKind {
        // SaicMALinkflow 是上汽的运营 / 系统通知主题（积分到期、防诈骗声明等）
        if topic == "SaicMALinkflow" { return .system }
        let text = title + content
        if text.contains("充电") { return .charging }
        if text.contains("保养") || text.contains("维护") || text.contains("机油") { return .maintenance }
        if text.contains("哨兵") { return .sentinel }
        if text.contains("升级") || text.contains("OTA") || text.contains("版本") { return .ota }
        if text.contains("胎压") || text.contains("告警") || text.contains("异常") || text.contains("未关")
            || text.contains("故障") || text.contains("报警") || text.contains("报警") {
            return .warning
        }
        if text.contains("解锁") || text.contains("上锁") || text.contains("寻车") || text.contains("空调")
            || text.contains("车窗") || text.contains("后备箱") {
            return .remote
        }
        return .system
    }
}
