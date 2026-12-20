import SwiftUI

/// 消息列表行
struct MessageRowView: View {
    let message: VehicleMessage

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack(alignment: .topTrailing) {
                IconCircle(
                    systemName: message.kind.icon,
                    tint: message.kind.tint,
                    soft: message.kind.soft,
                    size: 40
                )
                if !message.isRead {
                    Circle()
                        .fill(Theme.accent)
                        .frame(width: 9, height: 9)
                        .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
                        .offset(x: 1, y: -1)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(message.title)
                        .font(.mg(14, message.isRead ? .medium : .semibold))
                        .foregroundStyle(message.isRead ? Theme.inkSecondary : Theme.ink)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(MGTimestamp.rowText(message.date))
                        .font(.mg(10))
                        .foregroundStyle(Theme.tertiary)
                }

                Text(message.body)
                    .font(.mg(12))
                    .foregroundStyle(Theme.tertiary)
                    .lineLimit(2)
                    .lineSpacing(2)
                    .multilineTextAlignment(.leading)

                HStack(spacing: 6) {
                    Text(message.kind.label)
                        .font(.mg(10, .semibold))
                        .foregroundStyle(message.kind.tint)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(message.kind.soft))
                    if let name = message.vehicleName {
                        Text(name)
                            .font(.mg(10))
                            .foregroundStyle(Theme.tertiary)
                    }
                }
                .padding(.top, 1)
            }
        }
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }
}
