import SwiftUI

/// 爱车页底部「最近消息」：只展示车辆类消息，最多 3 条，可进入详情或跳转消息 Tab
struct RecentMessagesCard: View {
    @EnvironmentObject private var store: GarageStore

    private var recent: [VehicleMessage] {
        let filtered = store.messages.filter { $0.kind.category == .vehicle }.sorted { $0.date > $1.date }
        return Array(filtered.prefix(3))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: "最近消息", subtitle: "\(store.unreadCount) 条未读", actionTitle: "全部消息") {
                store.selectedTab = .messages
            }

            if recent.isEmpty {
                Text("暂无车辆消息")
                    .font(.mg(13))
                    .foregroundStyle(Theme.tertiary)
                    .padding(.vertical, 14)
            } else {
                VStack(spacing: 0) {
                    ForEach(recent) { message in
                        NavigationLink(value: message.id) {
                            HStack(spacing: 10) {
                                IconCircle(
                                    systemName: message.kind.icon,
                                    tint: message.kind.tint,
                                    soft: message.kind.soft,
                                    size: 34
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(message.title)
                                            .font(.mg(13, .semibold))
                                            .foregroundStyle(Theme.ink)
                                            .lineLimit(1)
                                        if !message.isRead {
                                            Circle().fill(Theme.accent).frame(width: 6, height: 6)
                                        }
                                    }
                                    Text(message.body)
                                        .font(.mg(11))
                                        .foregroundStyle(Theme.tertiary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 6)
                                Text(MGTimestamp.rowText(message.date))
                                    .font(.mg(10))
                                    .foregroundStyle(Theme.tertiary)
                            }
                            .padding(.vertical, 9)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if message.id != recent.last?.id {
                            Divider().overlay(Theme.line)
                        }
                    }
                }
            }
        }
        .mgCard(padding: 16)
        .navigationDestination(for: UUID.self) { id in
            MessageDetailView(messageID: id)
        }
    }
}
