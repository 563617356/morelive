import Foundation

// MARK: - 错误

enum LiveError: LocalizedError {
    case invalidURL
    case network(String)
    case server(code: String, message: String)
    case invalidResponse
    case sessionExpired
    case noVehicle

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "网关地址无效，请检查配置"
        case .network(let message):
            return "网络请求失败：\(message)"
        case .server(let code, let message):
            return "接口返回错误（\(code)）：\(message)"
        case .invalidResponse:
            return "网关返回内容异常"
        case .sessionExpired:
            return "登录态已失效（14101），请重新抓取 token 后再连接"
        case .noVehicle:
            return "账号下没有可用的已绑定车辆"
        }
    }
}

// MARK: - 客户端

/// 真实网关客户端（纯只读 + 指令下发，不涉及任何硬编码密钥）。
///
/// 协议来自对原版 MG Live 2.3.1 的抓包实测：
/// - GET  `/app-mp/<path>?data=<urlencoded JSON>`
/// - POST `/app-mp/<path>`，`Content-Type: application/x-www-form-urlencoded`，body 为 `data=...`
///   （例外：`POST user/1.1/checkRealNameStatus` 的 body 是平铺表单 `token=...&vin=...`）
/// - `data` 里固定带 `appId=MG`、`timestamp`（毫秒）、`token`
/// - 请求头带 `token` / `userid` / `brandCode: 2` / `timestamp`；`sign` 头非强制，实测可省略
/// - 业务错误在 `err_resp.code` / `err_resp.msg`，`14101` 表示登录态失效
struct LiveAPIClient {
    let config: LiveConfig
    private let session: URLSession

    init(config: LiveConfig, session: URLSession = .shared) {
        self.config = config
        self.session = session
    }

    // MARK: 基础调用

    /// GET / POST 统一入口：`data=<urlencoded JSON>`（自动补 appId / timestamp / token）
    func call(_ path: String, payload: [String: String] = [:], method: String = "GET") async throws -> [String: Any] {
        let timestamp = Self.millisecondTimestamp()
        var body = payload
        body["appId"] = "MG"
        body["timestamp"] = timestamp
        body["token"] = config.token

        // 与原包一致：JSON 里带空格与换行（prettyPrinted）
        let jsonData = try JSONSerialization.data(withJSONObject: body, options: [.prettyPrinted, .sortedKeys])
        let jsonString = String(decoding: jsonData, as: UTF8.self)
        let encodedForm = "data=" + Self.formEncode(jsonString)
        return try await send(path: path, method: method, encodedForm: encodedForm, timestamp: timestamp)
    }

    /// 平铺表单 POST（如 `token=...&vin=...`，不包 `data=`）
    func postFlatForm(_ path: String, fields: [String: String]) async throws -> [String: Any] {
        let timestamp = Self.millisecondTimestamp()
        let encodedForm = fields.keys.sorted().map { key in
            "\(Self.formEncode(key))=\(Self.formEncode(fields[key] ?? ""))"
        }.joined(separator: "&")
        return try await send(path: path, method: "POST", encodedForm: encodedForm, timestamp: timestamp)
    }

    private func send(path: String, method: String, encodedForm: String, timestamp: String) async throws -> [String: Any] {
        guard var components = URLComponents(string: config.baseURL + path) else { throw LiveError.invalidURL }
        if method == "GET" {
            components.percentEncodedQuery = encodedForm
        }
        guard let url = components.url else { throw LiveError.invalidURL }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 20
        if method != "GET" {
            request.httpBody = encodedForm.data(using: .utf8)
        }

        // 与原包一致的请求头（sign / nonce 可省略）
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(config.token, forHTTPHeaderField: "token")
        request.setValue(config.userId, forHTTPHeaderField: "userid")
        request.setValue("2", forHTTPHeaderField: "brandCode")
        request.setValue("MG", forHTTPHeaderField: "appId")
        request.setValue("mgapp", forHTTPHeaderField: "app-type")
        request.setValue("2.2.9", forHTTPHeaderField: "versionCode")
        request.setValue("MG", forHTTPHeaderField: "channelID")
        request.setValue("iOS", forHTTPHeaderField: "os")
        request.setValue("18.0", forHTTPHeaderField: "osVersion")
        request.setValue("ehs", forHTTPHeaderField: "Model")
        request.setValue("zh-cn", forHTTPHeaderField: "Accept-Language")
        request.setValue(timestamp, forHTTPHeaderField: "timestamp")
        request.setValue("App", forHTTPHeaderField: "X-client-id")
        request.setValue(Self.uuid, forHTTPHeaderField: "Uuid")
        request.setValue("MGProject_PD/2.2.9 (iPhone; iOS 18.0; Scale/3.00)", forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw LiveError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw LiveError.invalidResponse
        }
        guard let raw = try? JSONSerialization.jsonObject(with: data),
              let object = raw as? [String: Any] else {
            throw LiveError.invalidResponse
        }
        if let err = object["err_resp"] as? [String: Any] {
            let code = Self.text(err["code"]) ?? ""
            let message = (err["msg"] as? String) ?? (err["desc"] as? String) ?? "未知错误"
            if code == "14101" { throw LiveError.sessionExpired }
            throw LiveError.server(code: code, message: message)
        }
        return object
    }

    // MARK: 账号与车辆

    /// 已绑定车辆列表：`data.list[*]`（vin / model_name / vehicle_no / relation / bind_vehicle_time / material_code）
    func boundVehicles() async throws -> [[String: Any]] {
        let object = try await call("user/2.0/findSimpleBoundVehicleList")
        let data = object["data"] as? [String: Any] ?? [:]
        return data["list"] as? [[String: Any]] ?? []
    }

    /// 车辆详情：车型名称、车牌、关系（1 车主 / 2 授权用户）、客服电话、实名 / PIN 状态等
    func vehicleInfo(vin: String) async throws -> [String: Any] {
        let object = try await call("user/2.0/findBoundVehicleInfo", payload: ["vin": vin])
        return object["data"] as? [String: Any] ?? [:]
    }

    /// 车辆全量状态：`vehicle_value`（67 项数值）+ `vehicle_state`（48 项布尔）+ 位置 / 隐私 / 告警
    func vehicleStatus(vin: String) async throws -> [String: Any] {
        let object = try await call("vp/1.2/getVehicleStatus", payload: ["vin": vin])
        return object["data"] as? [String: Any] ?? [:]
    }

    /// 请求车端刷新状态（异步，随后重新拉取 getVehicleStatus）
    func requestVehicleStatus(vin: String) async throws {
        _ = try await call("vp/1.2/requestVehicleStatus", payload: ["vin": vin, "nonce": Self.nonce()])
    }

    // MARK: 车辆扩展（2026-12-25 车主账号实测新增）

    /// 功能权限清单（`vehicle/6.0/getFuncByVin`）：实测车主账号 166 项，全部 permission=1 / support=true / isEnable=1
    func funcPermissions(vin: String) async throws -> [FunctionPermission] {
        let object = try await call("vehicle/6.0/getFuncByVin", payload: ["vin": vin])
        let rows = object["data"] as? [[String: Any]] ?? []
        return rows.compactMap(LiveMapper.functionPermission(from:))
    }

    /// 蓝牙钥匙列表（`user/1.0/bluetoothAndDigitalKeys`）；只映射元数据，不读取 / 不保存 secret_key、aes_key
    func bluetoothKeys(userId: String) async throws -> [BluetoothKeySummary] {
        let object = try await call("user/1.0/bluetoothAndDigitalKeys", payload: ["userId": userId])
        let data = object["data"] as? [String: Any] ?? [:]
        let rows = data["bluetooth_key_list"] as? [[String: Any]] ?? []
        return rows.map(LiveMapper.bluetoothKey(from:))
    }

    /// 车图资源包（`vehicle/2.0/getImgResourceByVinWithOstype`，ostype=IOS）：返回 OSS 上的 zip 链接
    func vehicleImageResource(vin: String) async throws -> String? {
        let object = try await call(
            "vehicle/2.0/getImgResourceByVinWithOstype",
            payload: ["vin": vin, "ostype": "IOS", "appVersion": "2.0"]
        )
        let data = object["data"] as? [String: Any] ?? [:]
        return data.mgString("url")
    }

    /// 实名核验（`POST user/1.1/checkRealNameStatus`）：平铺表单 `token=...&vin=...`，返回 flag + 脱敏证件号
    func checkRealNameStatus(vin: String) async throws -> RealNameSummary? {
        let object = try await postFlatForm("user/1.1/checkRealNameStatus", fields: ["token": config.token, "vin": vin])
        let data = object["data"] as? [String: Any] ?? [:]
        return LiveMapper.realName(from: data)
    }

    /// 哨兵状态（`POST vp/1.0/getSentinelStatus`）：原包 URL 为 `/app-mp//vp/1.0/...`（双斜杠），车主账号返回 200 但字段全为 null
    func sentinelStatus(vin: String, userId: String) async throws -> SentinelSummary {
        // baseURL 以 `/` 结尾，path 再以 `/` 开头即还原原包的双斜杠路径
        let object = try await call(
            "/vp/1.0/getSentinelStatus",
            payload: ["vin": vin, "userId": userId],
            method: "POST"
        )
        let data = object["data"] as? [String: Any] ?? [:]
        return LiveMapper.sentinel(from: data)
    }

    /// 组合场景方案（`facade/1.0/queryCombinationPlanV2`）：车主账号返回 200 且 data 为 []
    func combinationPlans(userId: String, vin: String) async throws -> [[String: Any]] {
        let object = try await call(
            "facade/1.0/queryCombinationPlanV2",
            payload: ["userId": userId, "vin": vin, "brandCode": "2"]
        )
        return object["data"] as? [[String: Any]] ?? []
    }

    /// 车辆资源类型（`facade/1.0/getVehResType`）：车主账号返回 200 且 data 为 []
    func vehicleResourceTypes(vin: String) async throws -> [[String: Any]] {
        let object = try await call("facade/1.0/getVehResType", payload: ["vin": vin])
        return object["data"] as? [[String: Any]] ?? []
    }

    /// TTS 权限（`user/1.0/checkTtsAuthority`）：data 为空串表示无权限
    func ttsAuthority() async throws -> String {
        let object = try await call("user/1.0/checkTtsAuthority")
        return object["data"] as? String ?? ""
    }

    /// 补充授权用户 ID（`grant/1.0/supplementGranteeUserId`）：实测返回 data: null
    func supplementGranteeUserId() async throws -> String? {
        let object = try await call("grant/1.0/supplementGranteeUserId", payload: ["brandCode": "2"])
        return object["data"] as? String
    }

    /// MQTT 临时凭据 1.0（`GET mqttpublish/1.0/mqttAuthApi`）：只返回可用性与 clientId，丢弃 accessKeyId / Secret
    func mqttCredentials(vin: String) async throws -> MqttCredentialSummary {
        let object = try await call(
            "mqttpublish/1.0/mqttAuthApi",
            payload: ["clientId": Self.mqttClientId, "vin": vin, "appVersion": "2.3.1"]
        )
        return LiveMapper.mqttCredential(from: object)
    }

    /// MQTT 临时凭据 1.1（`POST mqttpublish/1.1/mqttAuthApi`，body 为 `token / appkey / clientId`）
    func mqttCredentialsV11() async throws -> MqttCredentialSummary {
        let object = try await call(
            "mqttpublish/1.1/mqttAuthApi",
            payload: ["appkey": "MG", "clientId": Self.mqttClientId],
            method: "POST"
        )
        return LiveMapper.mqttCredential(from: object)
    }

    // MARK: 消息

    /// 真实消息：先取分类概览（`msg/1.0/queryAllMsgV2`），再按分类拉取（`msg/1.1/queryMsgV3`，必须带 `msgCat`）
    func fetchMessages(userId: String) async throws -> [[String: Any]] {
        let overview = try await call("msg/1.0/queryAllMsgV2", payload: ["userId": userId, "brandCode": "2"])
        let categories = overview["data"] as? [[String: Any]] ?? []
        var msgCats: [String] = categories.compactMap { Self.text($0["msgCat"]) }
        if msgCats.isEmpty { msgCats = ["1"] }

        var result: [[String: Any]] = []
        for msgCat in msgCats {
            let object = try await call(
                "msg/1.1/queryMsgV3",
                payload: [
                    "userId": userId,
                    "brandCode": "2",
                    "pageNo": "1",
                    "pageSize": "50",
                    "msgCat": msgCat
                ]
            )
            let list = object["data"] as? [[String: Any]] ?? []
            result.append(contentsOf: list)
        }
        return result
    }

    // MARK: 车控指令

    /// 下发车控指令。服务端会校验账号权限（授权用户返回 `14751 你无权使用车辆`）。
    func sendCommand(_ path: String, vin: String) async throws {
        _ = try await call(path, payload: ["vin": vin, "userId": config.userId, "brandCode": "2"])
    }

    // MARK: 工具

    /// 与原包一致的固定 Uuid 形态（仅用于通过网关校验，不是设备指纹追踪用途）
    private static let uuid: String = {
        let key = "mglive.live.uuid.v1"
        if let saved = UserDefaults.standard.string(forKey: key) { return saved }
        let value = UUID().uuidString
        UserDefaults.standard.set(value, forKey: key)
        return value
    }()

    /// MQTT clientId：原包形如 `GID_ios_mg@@@<Uuid>`
    private static var mqttClientId: String { "GID_ios_mg@@@\(uuid)" }

    private static let unreserved = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")

    static func formEncode(_ string: String) -> String {
        string.addingPercentEncoding(withAllowedCharacters: unreserved) ?? string
    }

    static func nonce() -> String {
        (0..<32).map { _ in String("0123456789ABCDEF".randomElement()!) }.joined()
    }

    static func millisecondTimestamp() -> String {
        String(Int(Date().timeIntervalSince1970 * 1000))
    }

    static func text(_ value: Any?) -> String? {
        if let s = value as? String { return s }
        if let n = value as? NSNumber { return n.stringValue }
        return nil
    }
}
