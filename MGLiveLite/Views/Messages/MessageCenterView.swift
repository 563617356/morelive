import SwiftUI

/// 消息中心：仅保留爱车消息（告警 / 远程车控 / 充电 / 保养 / OTA / 哨兵）与系统通知
struct MessageCenterView: View {
    @EnvironmentObject private var store: GarageStore
    @State private var filter: MessageCategory = .all

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        header
                        filterBar
                        listContent
                        footerNote
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 28)
                }
                .refreshable {
                    if store.dataSource == .live {
                        await store.refreshLive()
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { id in
                MessageDetailView(messageID: id)
            }
        }
    }

    // MARK: 头部

    private var header: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("消息")
                    .font(.mg(28, .bold))
                    .foregroundStyle(Theme.ink)
                Text("仅显示爱车与系统通知 · \(store.unreadCount) 条未读")
                    .font(.mg(11))
                    .foregroundStyle(Theme.tertiary)
            }
            Spacer(minLength: 6)

            Button {
                withAnimation(.easeInOut(duration: 0.2)) { store.markAllRead() }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 12, weight: .semibold))
                    Text("全部已读")
                        .font(.mg(12, .semibold))
                }
                .foregroundStyle(store.unreadCount == 0 ? Theme.tertiary : Theme.ink)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.white))
                .overlay(Capsule().stroke(Color(hex: 0xEEF0F4), lineWidth: 0.6))
            }
            .buttonStyle(.plain)
            .disabled(store.unreadCount == 0)
        }
        .padding(.top, 6)
    }

    // MARK: 分类筛选

    private var filterBar: some View {
        HStack(spacing: 8) {
            ForEach(MessageCategory.allCases) { category in
                let selected = filter == category
                let count = store.unreadCount(in: category)
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { filter = category }
                } label: {
                    HStack(spacing: 5) {
                        Text(category.rawValue)
                            .font(.mg(13, .semibold))
                        if count > 0 {
                            Text("\(count)")
                                .font(.digits(11, .bold))
                                .foregroundStyle(selected ? Theme.accent : .white)
                                .frame(minWidth: 17, minHeight: 17)
                                .background(Circle().fill(selected ? Color.white : Theme.accent))
                        }
                    }
                    .foregroundStyle(selected ? .white : Theme.inkSecondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(selected ? Theme.accent : Color.white))
                    .overlay(Capsule().stroke(selected ? Color.clear : Color(hex: 0xEEF0F4), lineWidth: 0.6))
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: 列表

    @ViewBuilder
    private var listContent: some View {
        if filtered.isEmpty {
            emptyState
        } else {
            groupList
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image("MsgEmpty")
                .resizable()
                .scaledToFit()
                .frame(width: 190)
                .padding(.top, 20)
            Text("暂无消息")
                .font(.mg(15, .semibold))
                .foregroundStyle(Theme.ink)
            Text("当前分类下没有新的爱车动态")
                .font(.mg(12))
                .foregroundStyle(Theme.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 24)
        .padding(.bottom, 40)
    }

    private var groupList: some View {
        let groups = grouped(filtered)
        return LazyVStack(alignment: .leading, spacing: 14) {
            ForEach(groups) { group in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Text(group.title)
                            .font(.mg(12, .semibold))
                            .foregroundStyle(Theme.inkSecondary)
                        Text("\(group.items.count)")
                            .font(.digits(11, .medium))
                            .foregroundStyle(Theme.tertiary)
                    }
                    .padding(.leading, 4)

                    VStack(spacing: 0) {
                        ForEach(group.items) { message in
                            NavigationLink(value: message.id) {
                                MessageRowView(message: message)
                            }
                            .buttonStyle(.plain)

                            if message.id != group.items.last?.id {
                                Divider()
                                    .overlay(Theme.line)
                                    .padding(.leading, 52)
                            }
                        }
                    }
                    .mgCard(padding: 14)
                }
            }
        }
    }

    private var footerNote: some View {
        Text(store.dataSource == .live
             ? "消息来自真实网关 msg/1.1/queryMsgV3 · 已读状态仅在本机记录"
             : "已移除商城 / 服务 / 发现 / 广告相关消息 · 仅保留爱车与系统通知")
            .font(.mg(11))
            .foregroundStyle(Theme.tertiary)
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
            .padding(.top, 6)
    }

    // MARK: 数据整理

    private var filtered: [VehicleMessage] {
        store.messages
            .filter { filter == .all || $0.kind.category == filter }
            .sorted { $0.date > $1.date }
    }

    private struct MessageGroup: Identifiable {
        let title: String
        let items: [VehicleMessage]
        var id: String { title }
    }

    private func grouped(_ items: [VehicleMessage]) -> [MessageGroup] {
        var order: [String] = []
        var buckets: [String: [VehicleMessage]] = [:]
        for item in items {
            let key = MGTimestamp.bucket(for: item.date)
            if buckets[key] == nil { order.append(key) }
            buckets[key, default: []].append(item)
        }
        return order.map { MessageGroup(title: $0, items: buckets[$0] ?? []) }
    }
}

#Preview {
    MessageCenterView()
        .environmentObject(GarageStore())
}
