import Foundation

// MARK: - 扩展接口模型（车主账号实测，2026-12-25 抓包）

/// 车辆功能权限项（`vehicle/6.0/getFuncByVin`）
struct FunctionPermission: Codable, Equatable, Identifiable {
    let functionCode: String
    let permission: String
    let support: Bool
    let isEnable: Bool

    var id: String { functionCode }
}

/// 蓝牙钥匙摘要（`user/1.0/bluetoothAndDigitalKeys`）
///
/// 只保留展示所需的元数据；`secret_key` / `aes_key` / `owner_mobile` **不进入模型、不落盘、不展示**。
struct BluetoothKeySummary: Codable, Equatable {
    let licenseNo: String
    let statusCode: Int?
    let isEnabled: Bool
    let validFrom: Date?
    let validUntil: Date?
    let remoteParkSupported: Bool
    let hasSecret: Bool

    var statusText: String {
        let base = statusCode.map { "状态码 \($0)" } ?? "状态未知"
        return isEnabled ? "\(base) · 已启用" : "\(base) · 未启用"
    }

    var validityText: String {
        guard let from = validFrom, let until = validUntil else { return "有效期未返回" }
        return "\(MGTimestamp.mdhm.string(from: from)) 至 \(MGTimestamp.mdhm.string(from: until))"
    }
}

/// 实名状态（`POST user/1.1/checkRealNameStatus`，返回体已由服务端脱敏）
struct RealNameSummary: Codable, Equatable {
    let verified: Bool
    let maskedId: String
}

/// 哨兵状态（`POST vp/1.0/getSentinelStatus`，车主账号实测返回 200 但字段全为 null）
struct SentinelSummary: Codable, Equatable {
    let monitorStatus: String?
    let parkingPhotoSwitchStatus: String?
    let remoteInspectStatus: String?
    let monitorFailureType: String?
    let updatedAt: Date?

    var hasData: Bool {
        monitorStatus != nil || parkingPhotoSwitchStatus != nil || remoteInspectStatus != nil
            || monitorFailureType != nil || updatedAt != nil
    }

    var summaryText: String {
        hasData ? "接口已返回哨兵字段" : "接口返回空字段（未开通或未上报）"
    }
}

/// PIN 配置项（`findBoundVehicleInfo.pin_status_list`，语义以原包为准，仅展示原始码）
struct PinStatusSummary: Codable, Equatable, Identifiable {
    let configType: Int
    let configStatus: Int

    var id: String { "\(configType)-\(configStatus)" }

    var text: String { "配置类型 \(configType) · 状态码 \(configStatus)" }
}

/// MQTT 临时凭据摘要（`mqttpublish/1.0`、`1.1`）：只记录是否可用与 clientId，不保存 accessKey
struct MqttCredentialSummary: Codable, Equatable {
    let ready: Bool
    let clientId: String?
}

// MARK: - 车辆扩展信息

/// 同一车辆在真实网关下补充到的档案、权限与扩展车况。
/// 所有字段都来自实测接口，界面按「接口返回什么就展示什么」处理，未知语义只显示原始码。
struct VehicleExtras: Codable, Equatable {
    // 车辆档案（user/2.0/findBoundVehicleInfo + findSimpleBoundVehicleList）
    var seriesName: String?
    var seriesId: String?
    var projectCode: String?
    var servicePhone: String?
    var realNameAuthFlag: Bool?
    var realNameStatusCode: Int?
    var pinCodeFlag: Bool?
    var pinStatuses: [PinStatusSummary] = []
    var bindTime: Date?
    var materialCode: String?
    var isLite: Bool?

    // 功能权限（vehicle/6.0/getFuncByVin）
    var functionPermissions: [FunctionPermission] = []

    // 蓝牙钥匙（user/1.0/bluetoothAndDigitalKeys）
    var bluetoothKey: BluetoothKeySummary?

    // 车图资源包（vehicle/2.0/getImgResourceByVinWithOstype）
    var imageResourceURL: String?

    // 实名核验（POST user/1.1/checkRealNameStatus）
    var realName: RealNameSummary?

    // 哨兵状态（POST vp/1.0/getSentinelStatus）
    var sentinel: SentinelSummary?

    // 能力探测
    var combinationPlanCount: Int?
    var resourceTypeCount: Int?
    var ttsAuthorized: Bool?
    var supplementGranteeUserId: String?
    var mqttReady: Bool = false
    var mqttClientId: String?

    // 位置 / 隐私 / 告警（vp/1.2/getVehicleStatus 顶层）
    var latitude: Double?
    var longitude: Double?
    var altitude: Double?
    var satellites: Int?
    var gpsStatus: Int?
    var gpsTime: Date?
    var hdop: Int?
    var positionAuthorized: Bool?
    var privacyEnabled: Bool?
    var alerts: [String] = []

    // vehicle_value / vehicle_state 中此前未映射的扩展字段
    var battery12VPercent: Int?
    var chargeStatusCode: Int?
    var powerMode: Int?
    var batteryLatticeNumber: Int?
    var vehicleAlarmStatus: Int?
    var fotaStatus: Int?
    var speed: Double?
    var heading: Double?
    var exteriorPm25: Int?
    var interiorPm25: Int?
    var remoteClimateStatus: Int?
    var lastKeySeen: Int?
    var fetchedAt: Date?

    var hasLocation: Bool {
        latitude != nil || longitude != nil || altitude != nil || satellites != nil
            || gpsStatus != nil || gpsTime != nil || hdop != nil
            || positionAuthorized != nil || privacyEnabled != nil || !alerts.isEmpty
    }

    var enabledFunctionCount: Int {
        functionPermissions.filter { $0.isEnable && $0.support }.count
    }
}
