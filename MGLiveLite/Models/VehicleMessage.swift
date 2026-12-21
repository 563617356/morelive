import SwiftUI

/// 消息分类筛选。原包有「爱车 / 系统 / 活动 / 订单 / 评论 / 点赞 / IM」，本复刻只保留爱车与系统。
enum MessageCategory: String, CaseIterable, Identifiable {
    case all = "全部"
    case vehicle = "车辆"
    case system = "系统"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .all: return "全部消息"
        case .vehicle: return "爱车动态与告警"
        case .system: return "账号与系统通知"
        }
    }
}

/// 消息类型（对应原包 messageCenter_type_* 与订单/车辆子类消息）
enum MessageKind: String, Codable, Hashable, CaseIterable {
    case warning      // 车辆告警
    case remote       // 远程车控结果
    case charging     // 充电提醒
    case maintenance  // 保养提醒
    case ota          // 系统升级（车机 OTA）
    case sentinel     // 哨兵模式
    case system       // 系统通知
    case security     // 账号安全

    var category: MessageCategory {
        switch self {
        case .system, .security: return .system
        default: return .vehicle
        }
    }

    var label: String {
        switch self {
        case .warning: return "车辆告警"
        case .remote: return "远程车控"
        case .charging: return "充电提醒"
        case .maintenance: return "保养提醒"
        case .ota: return "系统升级"
        case .sentinel: return "哨兵模式"
        case .system: return "系统通知"
        case .security: return "账号安全"
        }
    }

    var icon: String {
        switch self {
        case .warning: return "exclamationmark.triangle.fill"
        case .remote: return "dot.radiowaves.left.and.right"
        case .charging: return "bolt.fill"
        case .maintenance: return "wrench.and.screwdriver.fill"
        case .ota: return "arrow.triangle.2.circlepath"
        case .sentinel: return "shield.lefthalf.filled"
        case .system: return "bell.fill"
        case .security: return "lock.shield.fill"
        }
    }

    var tint: Color {
        switch self {
        case .warning, .sentinel: return Theme.amber
        case .charging: return Theme.green
        case .system, .security: return Theme.ink
        default: return Theme.accent
        }
    }

    var soft: Color {
        switch self {
        case .warning, .sentinel: return Theme.amberSoft
        case .charging: return Theme.greenSoft
        case .system, .security: return Color(hex: 0xEEF0F4)
        default: return Theme.accentSoft
        }
    }
}

/// 消息模型（对应原包 `msg/1.1/queryMsgV3`）
struct VehicleMessage: Identifiable, Hashable, Codable {
    let id: UUID = UUID()
    var title: String
    var body: String
    var date: Date
    var isRead: Bool
    var kind: MessageKind
    var vehicleName: String?
    var commandName: String?
}
