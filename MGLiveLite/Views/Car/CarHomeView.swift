import SwiftUI

/// 爱车 Tab：车辆主视觉 → 车身状态条 → 远程车控 → 充电中心 → 车辆健康 → 最近消息
struct CarHomeView: View {
    @EnvironmentObject private var store: GarageStore
    @State private var showStatus = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        header
                        VehicleHeroCard(vehicle: store.vehicle)
                        StatusStrip(vehicle: store.vehicle) {
                            showStatus = true
                        }
                        QuickControlGrid()
                        ChargingCard()
                        VehicleHealthCard()
                        RecentMessagesCard()
                        footer
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 28)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showStatus) {
                VehicleStatusView()
                    .environmentObject(store)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("爱车")
                    .font(.mg(28, .bold))
                    .foregroundStyle(Theme.ink)
                Text("\(store.vehicles.count) 台已绑定车辆 · 本地演示数据")
                    .font(.mg(11))
                    .foregroundStyle(Theme.tertiary)
            }
            Spacer(minLength: 8)
            vehicleSwitcher
        }
        .padding(.top, 6)
    }

    private var vehicleSwitcher: some View {
        Menu {
            ForEach(store.vehicles) { vehicle in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        store.selectVehicle(vehicle.id)
                    }
                } label: {
                    if vehicle.id == store.selectedVehicleID {
                        Label("\(vehicle.nickname) · \(vehicle.modelName)", systemImage: "checkmark.circle.fill")
                    } else {
                        Label("\(vehicle.nickname) · \(vehicle.modelName)", systemImage: "car.fill")
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "car.2.fill")
                    .font(.system(size: 12, weight: .semibold))
                Text("切换车辆")
                    .font(.mg(12, .semibold))
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(Capsule().fill(Color.white))
            .overlay(Capsule().stroke(Color(hex: 0xEEF0F4), lineWidth: 0.6))
        }
    }

    private var footer: some View {
        VStack(spacing: 4) {
            Text("已精简：仅保留爱车与消息 · 无商城 / 服务 / 发现 / 广告")
                .font(.mg(11))
                .foregroundStyle(Theme.tertiary)
            Text("Mock 数据 · 更新于 \(MGTimestamp.detail(store.vehicle.lastUpdated))")
                .font(.mg(11))
                .foregroundStyle(Theme.tertiary)
        }
        .multilineTextAlignment(.center)
        .padding(.top, 6)
    }
}

#Preview {
    CarHomeView()
        .environmentObject(GarageStore())
}
