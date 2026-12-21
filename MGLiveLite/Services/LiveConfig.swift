import Foundation

/// 真实网关（mp.ebanma.com）的会话配置。
///
/// 只保存在本机 `UserDefaults`（由 `GarageStore` 读写），**不会写入仓库或构建产物**；
/// 退出登录 / 断开真实账号时会被清除。
struct LiveConfig: Codable, Equatable {
    /// 抓包得到的登录 token（形如 `xxxxxxxx-prod_SAIC`）
    var token: String
    /// 账号 userId（抓包请求头里的 `userid`，14 位数字）
    var userId: String
    /// 可选：指定车辆 VIN；留空则取账号下已绑定的全部车辆
    var vin: String = ""
    /// 网关根地址，默认与原包 `MGBaseURLConfig.plist` 的生产配置一致
    var baseURL: String = LiveConfig.defaultBaseURL

    static let defaultBaseURL = "https://mp.ebanma.com/app-mp/"

    /// 脱敏展示用：只露头尾
    var maskedToken: String {
        guard token.count > 14 else {
            return String(repeating: "•", count: max(token.count, 4))
        }
        return "\(token.prefix(6))••••••\(token.suffix(6))"
    }

    /// 脱敏展示用 userId
    var maskedUserId: String {
        guard userId.count >= 8 else { return userId }
        return "\(userId.prefix(3))****\(userId.suffix(4))"
    }
}
