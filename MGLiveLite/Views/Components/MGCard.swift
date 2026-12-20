import SwiftUI

// MARK: - 卡片样式

struct CardBackground: ViewModifier {
    var radius: CGFloat = 24
    var padding: CGFloat = 18

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(0.045), radius: 16, x: 0, y: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Color(hex: 0xEEF0F4), lineWidth: 0.6)
            )
    }
}

extension View {
    func mgCard(padding: CGFloat = 18, radius: CGFloat = 24) -> some View {
        modifier(CardBackground(radius: radius, padding: padding))
    }
}

// MARK: - 区块标题

struct SectionHeader: View {
    let title: String
    var subtitle: String?
    var actionTitle: String?
    var action: (() -> Void)?

    init(title: String, subtitle: String? = nil, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.actionTitle = actionTitle
        self.action = action
    }

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.mg(17, .bold))
                    .foregroundStyle(Theme.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(.mg(11))
                        .foregroundStyle(Theme.tertiary)
                }
            }
            Spacer(minLength: 8)
            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: 2) {
                        Text(actionTitle).font(.mg(12, .medium))
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(Theme.inkSecondary)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - 胶囊标签

struct Pill: View {
    let text: String
    var icon: String?
    var tint: Color = Theme.inkSecondary
    var background: Color = Color(hex: 0xF1F3F6)

    init(text: String, icon: String? = nil, tint: Color = Theme.inkSecondary, background: Color = Color(hex: 0xF1F3F6)) {
        self.text = text
        self.icon = icon
        self.tint = tint
        self.background = background
    }

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon).font(.system(size: 10, weight: .bold))
            }
            Text(text).font(.mg(11, .semibold)).lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Capsule(style: .continuous).fill(background))
    }
}

// MARK: - 圆形图标

struct IconCircle: View {
    let systemName: String
    var tint: Color = Theme.accent
    var soft: Color = Theme.accentSoft
    var size: CGFloat = 38

    var body: some View {
        ZStack {
            Circle().fill(soft).frame(width: size, height: size)
            Image(systemName: systemName)
                .font(.system(size: size * 0.44, weight: .semibold))
                .foregroundStyle(tint)
        }
    }
}

// MARK: - 按压反馈

struct PressableCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
