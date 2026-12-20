import SwiftUI

/// 消息详情：进入即标为已读
struct MessageDetailView: View {
    @EnvironmentObject private var store: GarageStore
    @Environment(\.dismiss) private var dismiss
    let messageID: UUID

    private var message: VehicleMessage? {
        store.messages.first { $0.id == messageID }
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            if let message {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        navBar
                        hero(message)
                        contentCard(message)
                        metaCard(message)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 28)
                }
            } else {
                Text("消息已不存在")
                    .font(.mg(14))
                    .foregroundStyle(Theme.tertiary)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            if let message, !message.isRead {
                store.markRead(messageID)
            }
        }
    }

    // MARK: 顶栏

    private var navBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color.white))
                    .overlay(Circle().stroke(Color(hex: 0xEEF0F4), lineWidth: 0.6))
            }
            .buttonStyle(.plain)

            Spacer()
            Text("消息详情")
                .font(.mg(15, .semibold))
                .foregroundStyle(Theme.ink)
            Spacer()

            Color.clear.frame(width: 38, height: 38)
        }
        .padding(.top, 6)
    }

    // MARK: 标题区

    private func hero(_ message: VehicleMessage) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                IconCircle(
                    systemName: message.kind.icon,
                    tint: message.kind.tint,
                    soft: message.kind.soft,
                    size: 46
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(message.kind.label)
                        .font(.mg(11, .semibold))
                        .foregroundStyle(message.kind.tint)
                    Text(MGTimestamp.detail(message.date))
                        .font(.mg(11))
                        .foregroundStyle(Theme.tertiary)
                }
                Spacer(minLength: 6)
                if message.kind.category == .vehicle {
                    Pill(text: "爱车消息", icon: "car.fill", tint: Theme.accent, background: Theme.accentSoft)
                } else {
                    Pill(text: "系统通知", icon: "bell.fill", tint: Theme.inkSecondary, background: Color(hex: 0xF1F3F6))
                }
            }
            Text(message.title)
                .font(.mg(22, .bold))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .mgCard(padding: 18)
    }

    // MARK: 正文

    private func contentCard(_ message: VehicleMessage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(message.body)
                .font(.mg(14))
                .foregroundStyle(Theme.ink)
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)

            if let command = message.commandName {
                Divider().overlay(Theme.line)
                HStack {
                    Text("对应指令")
                        .font(.mg(12))
                        .foregroundStyle(Theme.tertiary)
                    Spacer()
                    Text(command)
                        .font(.mg(12, .semibold))
                        .foregroundStyle(Theme.ink)
                }
            }
        }
        .mgCard(padding: 18)
    }

    // MARK: 元信息

    private func metaCard(_ message: VehicleMessage) -> some View {
        VStack(spacing: 0) {
            metaRow("消息类型", message.kind.label)
            Divider().overlay(Theme.line)
            metaRow("关联车辆", message.vehicleName ?? "—")
            Divider().overlay(Theme.line)
            metaRow("接收时间", MGTimestamp.detail(message.date))
            Divider().overlay(Theme.line)
            metaRow("消息状态", message.isRead ? "已读" : "未读")
        }
        .mgCard(padding: 16)
    }

    private func metaRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
                .font(.mg(12))
                .foregroundStyle(Theme.tertiary)
            Spacer()
            Text(value)
                .font(.mg(12, .medium))
                .foregroundStyle(Theme.ink)
        }
        .padding(.vertical, 10)
    }
}
