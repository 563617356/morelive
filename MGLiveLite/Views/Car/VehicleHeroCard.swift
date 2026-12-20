import SwiftUI

/// 爱车页主视觉卡片：深色渐变 + 原包白色车身图 + 续航 / 电量 / 车锁 / 充电状态
struct VehicleHeroCard: View {
    let vehicle: Vehicle

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(vehicle.nickname)
                            .font(.mg(20, .bold))
                            .foregroundStyle(.white)
                        Text(vehicle.plate)
                            .font(.mg(11, .semibold))
                            .foregroundStyle(.white.opacity(0.88))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(.white.opacity(0.14)))
                    }
                    Text(vehicle.modelName)
                        .font(.mg(12))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 6) {
                    if vehicle.isCharging {
                        Pill(text: "充电中 \(String(format: "%.1f", vehicle.chargePowerKw))kW", icon: "bolt.fill", tint: .white, background: Theme.green.opacity(0.9))
                    }
                    HStack(spacing: 6) {
                        if !vehicle.isOnline {
                            Pill(text: "离线", icon: "wifi.slash", tint: .white, background: Theme.amber.opacity(0.9))
                        }
                        Pill(
                            text: vehicle.lockStateText,
                            icon: vehicle.isLocked ? "lock.fill" : "lock.open.fill",
                            tint: .white,
                            background: vehicle.isLocked ? Color.white.opacity(0.14) : Theme.accent.opacity(0.92)
                        )
                    }
                }
            }

            // 车身图
            ZStack {
                Ellipse()
                    .fill(Theme.accent.opacity(0.30))
                    .frame(width: 240, height: 56)
                    .blur(radius: 38)
                    .offset(y: 10)
                Image("CarBody")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 150)
                    .shadow(color: .black.opacity(0.28), radius: 14, x: 0, y: 10)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 6)
            .padding(.bottom, 4)

            // 续航 + 电量
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(vehicle.rangeKm)")
                            .font(.digits(46, .bold))
                            .foregroundStyle(.white)
                            .contentTransition(.numericText())
                        Text("km")
                            .font(.mg(13, .semibold))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    Text("当前续航")
                        .font(.mg(11))
                        .foregroundStyle(.white.opacity(0.45))
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 7) {
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text("\(vehicle.soc)")
                            .font(.digits(20, .bold))
                            .foregroundStyle(.white)
                            .contentTransition(.numericText())
                        Text("%")
                            .font(.digits(12, .medium))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.14)).frame(width: 112, height: 6)
                        Capsule()
                            .fill(vehicle.isCharging ? Theme.green : Theme.accent)
                            .frame(width: max(6, 112 * CGFloat(vehicle.soc) / 100.0), height: 6)
                    }
                    Text("总里程 \(vehicle.odometerKm.formatted()) km")
                        .font(.mg(11))
                        .foregroundStyle(.white.opacity(0.5))
                }
            }
            .padding(.top, 2)
        }
        .padding(20)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Theme.graphite, Theme.graphiteLight],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Circle()
                    .fill(Theme.accent.opacity(0.55))
                    .frame(width: 230, height: 230)
                    .blur(radius: 85)
                    .offset(x: 120, y: -130)
                Circle()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 180, height: 180)
                    .blur(radius: 60)
                    .offset(x: -130, y: 120)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        )
        .shadow(color: Color.black.opacity(0.18), radius: 20, x: 0, y: 12)
        .animation(.easeInOut(duration: 0.25), value: vehicle.rangeKm)
    }
}

#Preview {
    VehicleHeroCard(vehicle: Vehicle(nickname: "小白", modelName: "MG4 EV 2026款 520km 四驱性能版", plate: "粤B·D56218", soc: 68))
        .padding()
        .background(Theme.bg)
}
