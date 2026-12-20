import SwiftUI

/// 车控指令执行 HUD：发送中 → 成功 / 失败，自动消失
struct CommandHUD: View {
    let execution: CommandExecution

    var body: some View {
        ZStack {
            Color.black.opacity(0.32)
                .ignoresSafeArea()

            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(badgeSoft)
                        .frame(width: 66, height: 66)

                    switch execution.phase {
                    case .sending:
                        ProgressView()
                            .controlSize(.large)
                            .tint(Theme.accent)
                    case .success:
                        Image(systemName: "checkmark")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(Theme.green)
                    case .failure:
                        Image(systemName: "xmark")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(Theme.accent)
                    }
                }

                Text(execution.title)
                    .font(.mg(16, .bold))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)

                Text(execution.detail)
                    .font(.mg(12))
                    .foregroundStyle(Theme.inkSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(22)
            .frame(width: 256)
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(0.2), radius: 28, x: 0, y: 14)
            )
        }
    }

    private var badgeSoft: Color {
        switch execution.phase {
        case .sending: return Theme.accentSoft
        case .success: return Theme.greenSoft
        case .failure: return Theme.accentSoft
        }
    }
}

#Preview {
    ZStack {
        Color.gray
        CommandHUD(execution: CommandExecution(title: "解锁车辆", icon: "lock.open.fill", phase: .sending, detail: "正在发送指令…"))
    }
}
