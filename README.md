# MG 爱车 · MGLiveLite

从逆向出的 **MG Live 2.3.1**（`com.saicmotor.mgapp`）重新复刻的精简版 iOS App：**只保留「爱车」与它的一切消息**，去掉商城、服务、发现（社区 / 直播 / 资讯）以及全部广告位。

- 技术栈：SwiftUI（iOS 16+）、Swift 5、XcodeGen、本地 Mock 数据
- 视觉来源：品牌红 `#F94239`（取自原包 Tab Lottie）、MiSans / Saira 字体（原包内置）、白色车身图与 3D 电池包图（原包 Flutter 充电中心资源）、消息空状态插画（原包 Flutter 消息提醒资源）
- 当前状态：代码静态检查通过（括号/引号配平），**未在 Xcode 中编译**（本机为 Windows）。首次在 Mac 上打开若有小问题，按 Xcode 报错微调即可。

---

## 1. 保留 / 移除范围

| | 内容 |
|---|---|
| ✅ 保留 | **爱车**：车辆主视觉（续航 / 电量 / 车锁 / 充电状态）、车身状态条、远程车控（8 项）、充电中心（上限 / 开始停止 / 进度模拟）、车辆健康（部件状态 + 胎压 + 保养提醒）、最近消息、车辆状态详情 Sheet（车身 / 舒适安全 / 胎压 / 车辆信息 / 刷新）、双车辆切换 |
| ✅ 保留 | **消息**：仅爱车消息（车辆告警 / 远程车控 / 充电提醒 / 保养提醒 / 系统升级 OTA / 哨兵模式）+ 系统通知（账号安全 / 系统通知）；分类筛选（全部 / 车辆 / 系统）、未读角标、全部已读、按时间分组（今天 / 昨天 / 近 7 天 / 更早）、消息详情（进入即已读） |
| ❌ 移除 | 商城 / 积分 / 优惠券 / 订单 / 商品支付（vmall、pmall、ebanma 商城、支付宝/微信/银联支付 SDK） |
| ❌ 移除 | 服务（服务网点、保养预约、维修、道路救援、试驾、充电站地图）与发现（社区、圈子、资讯、直播、视频、话题、排行榜） |
| ❌ 移除 | 广告（开屏 / Banner / 浮层 / 推荐位）、活动消息、订单消息、评论 / 点赞 / IM 消息、GrowingIO 埋点、推送 SDK、定位与通讯录等与爱车无关的权限 |

---

## 2. 运行

```bash
# 需要 macOS + Xcode 15 或更高版本
brew install xcodegen          # 若未安装
cd mglive-lite
xcodegen generate              # 生成 MGLiveLite.xcodeproj
open MGLiveLite.xcodeproj
```

1. 选择 `MGLiveLite` target → Signing & Capabilities → 选择你的 Team（`project.yml` 里 `DEVELOPMENT_TEAM` 留空）
2. 选 iPhone 模拟器，⌘R 运行

> Bundle ID：`com.mglive.lite`；显示名：`MG爱车`；最低系统：iOS 16.0；仅 iPhone 竖屏。

### 云编译（GitHub Actions）

推送到 `main` 或在 Actions 页手动运行 **Cloud Build iOS**，在 macOS 15 + Xcode 16.4 上自动完成：XcodeGen 生成工程 → iOS Simulator Release 编译 → iOS Device 无签名编译 → 打包 → 上传产物并更新预发布 `ci-latest`。

| 产物 | 说明 |
|---|---|
| [MGLiveLite-unsigned.ipa](https://github.com/563617356/morelive/releases/download/ci-latest/MGLiveLite-unsigned.ipa) | 真机无签名包（约 1.4 MB），需自签后安装 |
| [MGLiveLite-simulator.zip](https://github.com/563617356/morelive/releases/download/ci-latest/MGLiveLite-simulator.zip) | 模拟器 `.app`（约 1.8 MB），解压后 `xcrun simctl install booted MGLiveLite.app` |

Release 页：<https://github.com/563617356/morelive/releases/tag/ci-latest>；每次运行的 workflow 产物在 Actions 运行记录的 Artifacts 中保留 30 天。

---

## 3. 目录结构

```
mglive-lite/
├── project.yml                 # XcodeGen 工程描述
├── README.md
├── preview/preview.html        # HTML 静态 UI 预览（三屏：爱车 / 消息 / 状态+HUD）
├── tools/
│   ├── prepare_assets.py       # 从原 IPA 提取车身图、电池包图、消息空状态图、字体
│   ├── make_icon.py            # 生成 1024 App 图标
│   └── check_swift.py          # Windows 下的 Swift 括号配平静态检查
└── MGLiveLite/
    ├── Info.plist              # UIAppFonts 注册 MiSans / Saira；启动屏品牌红
    ├── App/
    │   ├── MGLiveLiteApp.swift # 入口 + TabBar 外观（白底 + #F94239 选中）
    │   └── RootView.swift      # 两个 Tab：爱车 / 消息（未读角标）
    ├── Theme/Theme.swift       # 色板、字体、时间格式化
    ├── Models/
    │   ├── Vehicle.swift       # 车辆状态模型 + 派生状态（续航、健康项、胎压告警）
    │   └── VehicleMessage.swift# 消息模型、8 种消息类型、分类
    ├── Store/GarageStore.swift # Mock 仓库：双车、14 条消息种子、车控执行、充电 tick
    ├── Views/
    │   ├── Components/MGCard.swift        # 卡片 / 区块标题 / 胶囊 / 圆形图标 / 按压样式
    │   ├── Car/
    │   │   ├── CarHomeView.swift          # 爱车主页
    │   │   ├── VehicleHeroCard.swift      # 深色主视觉卡片
    │   │   ├── StatusStrip.swift          # 车身状态横向条
    │   │   ├── QuickControlGrid.swift     # 远程车控 8 宫格
    │   │   ├── ChargingCard.swift         # 充电中心
    │   │   ├── VehicleHealthCard.swift    # 车辆健康 + 胎压 + 保养
    │   │   ├── RecentMessagesCard.swift   # 最近消息
    │   │   ├── VehicleStatusView.swift    # 车辆状态 Sheet
    │   │   └── CommandHUD.swift           # 指令执行 HUD
    │   └── Messages/
    │       ├── MessageCenterView.swift    # 消息中心
    │       ├── MessageRowView.swift       # 消息行
    │       └── MessageDetailView.swift    # 消息详情
    └── Resources/
        ├── Assets.xcassets/               # AccentColor / LaunchBackground / CarBody / MsgEmpty / BatteryGreen10..100 / AppIcon
        └── Fonts/                         # MiSans-Regular/Demibold/Bold、Saira-Regular/Medium/Bold
```

---

## 4. Mock 行为说明

- **双车辆**：`小白`（MG4 EV，68%、车窗未关、右前胎压 2.1 bar 告警）、`小紫`（MG Cyberster，86%、哨兵模式开启），右上角「切换车辆」切换。
- **14 条消息种子**：车辆 12 条 + 系统 2 条；未读 5 条（车 4 / 系统 1）→ Tab 角标与筛选计数。
- **车控指令**（`GarageStore.send`）：点击后弹 HUD，1s 后结算成功/失败，成功后自动写入一条未读消息（类型 = 远程车控 / 充电 / 哨兵），1.6s 后自动收起。
  - 上锁/解锁、寻车、空调、后备箱、车窗、座椅加热、方向盘加热、哨兵模式
- **充电模拟**：选择上限 80/90/100%；「立即充电」后每 2 秒 +1% 电量并扣减剩余分钟，达到上限自动停止并写入「充电完成」消息；「停止充电」立即结束。
- **车辆状态 Sheet**：「刷新」触发 HUD 并更新 `lastUpdated`。
- **已读**：点进消息详情即标为已读；「全部已读」清空未读。

---

## 5. 与原包（MG Live 2.3.1）的对应关系

| 复刻内容 | 原包依据 |
|---|---|
| 品牌红 `#F94239` | `tab_*_selected.bundle/*.json`（Lottie）主色 |
| MiSans / Saira | `MGTheme.bundle/fonts/*`、`Antonio-*.ttf`（图标字标用 Antonio） |
| 白色车身图 `CarBody` | Flutter `saic_flutter_power_center/assets/images/body_car.png` |
| 3D 电池包 `BatteryGreen10..100` | Flutter `zone_power_center/.../battery/battery_green_*.png`（按 alpha 裁剪） |
| 消息空状态 `MsgEmpty` | Flutter `saic_flutter_vehicle_message_reminding/.../message_reminding_empty_data_source.png` |
| 车辆状态字段 | `vp/1.1/getVehicleStatus`、`vp/1.2/requestVehicleStatus`、`car/vehicle/getEntireCarInfo` |
| 车控动作 | `vp/1.1/requestLock`、`requestUnlockVehicle`、`requestFindVehicle`、`requestBlow`、`requestOpenWindow`、`requestCloseWindow`、`requestUnlockBoot`、`requestTurnOnAc/Off`、`requestHeatedSeat`、`requestTurnOn/OffHeatedSteeringControl`、`sentinelCtrlReq` |
| 充电 | `charge/1.0/chargeControl`、`chargeSetting`、`heatBatteryPack`、`getCommandStatus` |
| 消息 | `msg/1.1/queryMsgV3`、`msg/1.0/queryAllMsgV2`、`msg/1.0/updateReadV2` |
| 消息类型 | `MGMessageCenterModule.bundle/messageCenter_type_*`（仅保留 love_car / system 两类语义） |
| 车控文案（错误码） | `Localizable.strings` 的 `vehicleControl_*`（1~1003） |

---

## 6. 后续接真实接口（可选）

Mock 全部收敛在 `GarageStore` 一处，接入真实接口只需替换它：

1. 新建 `APIClient`，实现原包签名（`X-App-Sign` / `X-App-Nonce` / `X-App-Timestamp` + `SignSecretKey`），或直接从原包 `MGBaseURLConfig.plist` 的 `ServerURL`（`https://mp.ebanma.com/app-mp/`）起步；
2. 把 `GarageStore.vehicles / messages / send(_:) / tickCharging()` 换成网络请求 + 轮询 `vp/1.1/getVehicleStatus`；
3. 车辆状态卡片的字段保持不变，UI 无需改动。

---

## 7. 已知限制

- 未编译验证（Windows 环境无 Xcode）；如遇 Swift 编译器版本差异导致的报错，优先检查 SF Symbols 名称（最低要求 iOS 16 符号集）与自定义字体名称。
- 数字钥匙（CarKey / NFC）、蓝牙控车、哨兵视频、OTA、地图、语音等依赖系统能力或硬件的内容不在本次复刻范围。
- 所有车辆数据、消息、指令结果均为本地 Mock，不访问任何线上接口。
