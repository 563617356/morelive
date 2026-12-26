import SwiftUI

/// 车辆切换面板：列出账号下已绑定车辆，点选后切换并收起。
/// 真实账号通常只绑定 1 台车，这里也会明确提示，而不是让菜单看起来没反应。
struct VehiclePickerSheet: View {
    @EnvironmentObject private var store: GarageStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    ForEach(store.vehicles) { vehicle in
                        vehicleRow(vehicle)
                    }

                    if store.vehicles.count <= 1 {
                        Text("当前账号仅绑定 1 台车辆。登录其他账号或账号下绑定多台车后可在这里切换。")
                            .font(.mg(12))
                            .foregroundStyle(Theme.tertiary)
                            .multilineTextAlignment(.center)
                            .lineSpacing(3)
                            .padding(.horizontal, 12)
                            .padding(.top, 4)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("切换车辆")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .font(.mg(14, .semibold))
                        .foregroundStyle(Theme.accent)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func vehicleRow(_ vehicle: Vehicle) -> some View {
        let selected = vehicle.id == store.selectedVehicleID
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                store.selectVehicle(vehicle.id)
            }
            dismiss()
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(selected ? Theme.accentSoft : Color(hex: 0xF1F3F6))
                        .frame(width: 46, height: 46)
                    Image(systemName: "car.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(selected ? Theme.accent : Theme.inkSecondary)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(vehicle.nickname.isEmpty ? vehicle.modelName : vehicle.nickname)
                        .font(.mg(15, .bold))
                        .foregroundStyle(Theme.ink)
                    Text(vehicle.modelName)
                        .font(.mg(12))
                        .foregroundStyle(Theme.inkSecondary)
                        .lineLimit(1)
                    if !vehicle.plate.isEmpty {
                        Text(vehicle.plate)
                            .font(.digits(12, .medium))
                            .foregroundStyle(Theme.tertiary)
                    }
                }

                Spacer(minLength: 8)

                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(selected ? Theme.accent : Color(hex: 0xD9DEE6))
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(selected ? Theme.accent.opacity(0.45) : Color(hex: 0xEEF0F4), lineWidth: selected ? 1.2 : 0.6)
            )
        }
        .buttonStyle(PressableCardButtonStyle())
    }
}

#Preview {
    VehiclePickerSheet()
        .environmentObject(GarageStore())
}
