# MG 爱车 · MGLiveLite

从逆向出的 **MG Live 2.3.1**（`com.saicmotor.mgapp`）重新复刻的精简版 iOS App：**先登录，再只保留「爱车」与它的一切消息**，去掉商城、服务、发现（社区 / 直播 / 资讯）以及全部广告位。

- 技术栈：SwiftUI（iOS 16+）、Swift 5、XcodeGen、本地 Mock 数据（含 Mock 鉴权）；**可选真实网关（Live）**——粘贴抓包得到的 token 即可读取真实车况与真实消息
- 视觉来源：品牌红 `#F94239`（取自原包 Tab Lottie）、MiSans / Saira 字体（原包内置）、白色车身图与 3D 电池包图（原包 Flutter 充电中心资源）、消息空状态插画（原包 Flutter 消息提醒资源）、登录页渐变背景与紫色 MG07 主视觉（原包 `MGLoginModule.bundle`）
- 当前状态：GitHub Actions（macOS 15 + Xcode 16.4）云编译通过，模拟器与真机无签名构建均成功，产物见下方下载链接。

---

## 1. 保留 / 移除范围

| | 内容 |
|---|---|
| ✅ 保留 | **登录 / 账号**：未登录先进入登录页（一键登录主页面 + 手机号验证码登录两段式），协议勾选与《用户协议》《隐私政策》弹窗；**手机号验证码登录已对接真实账号网关**（App 内直发验证码：内置网易易盾图形验证 + 加密手机号调 `capi-pv.saicmotor.com` 的 `graphicVerificationV2`，再调 `quickLoginByVcodeV2` 登录；登录成功后自动拉取真实车况与消息）；保留 **「已抓取 Token？连接真实账号」入口**（粘贴 token / userId / 可选 VIN）与本地演示；登录态持久化（UserDefaults，有效期取服务端 `expiry_time`），爱车页右上角头像进入「账号」面板查看登录方式 / 时间 / 有效期 / 绑定车辆、切换数据来源（Mock ⇄ 真实接口）并退出登录；退出即清除 Token 与演示车控状态 |
| ✅ 保留 | **爱车**：车辆主视觉（续航 / 电量 / 车锁 / 充电状态）、车身状态条、远程车控（8 项）、充电中心（上限 / 开始停止 / 进度模拟）、车辆健康（部件状态 + 胎压 + 保养提醒）、最近消息、车辆状态详情 Sheet（车身 / 舒适安全 / 胎压 / 车辆信息 / 刷新）、双车辆切换；**真实模式下**：下拉刷新、同步状态条、账号限制提示（如「授权用户无车控权限」）、真实车控指令（由服务端决定成功或拒绝）；车辆状态 Sheet 追加 **位置与隐私**（GPS / 定位授权 / 隐私 / 告警）、**扩展车况**（12V 电量、充电 / 报警 / FOTA 等原始状态码、车速、PM2.5）、**车辆档案**（车系、客服电话、实名核验、PIN 状态）、**蓝牙钥匙**（状态 / 有效期 / 遥控泊车，不展示密钥）、**能力与资源**（166 项功能权限、组合场景、TTS、MQTT 可用性、车图资源包链接） |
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
├── preview/preview.html        # HTML 静态 UI 预览（登录 ×2 + 爱车 / 消息 / 状态+HUD）
├── docs/LIVE_API.md            # 真实网关协议说明（脱敏，无任何 token / 密钥）
├── docs/CAPTURE_PLAYBOOK.md    # 路由器协作抓包流程（DNS 劫持 + 复用可信 CA 做 MITM + 反向隧道 + 还原）
├── docs/PENDING_APIS.md        # 待补接口与权限清单（含 2026-12-25 车主账号实测更新与剩余缺口）
├── tools/
│   ├── prepare_assets.py       # 从原 IPA 提取车身图、电池包图、消息空状态图、登录页背景/主视觉、字体
│   ├── make_icon.py            # 生成 1024 App 图标
│   ├── check_swift.py          # Windows 下的 Swift 括号配平静态检查
│   └── capture/                # 抓包脚本（已脱敏：mitm_proxy.py / tunnel.py / router_side.sh；CA 与抓包产物仅本机）
└── MGLiveLite/
    ├── Info.plist              # UIAppFonts 注册 MiSans / Saira；启动屏品牌红
    ├── App/
    │   ├── MGLiveLiteApp.swift # 入口 + TabBar 外观（白底 + #F94239 选中）+ 前后台会话校验
    │   └── RootView.swift      # 未登录 → LoginView；已登录 → 爱车 / 消息两个 Tab
    ├── Theme/Theme.swift       # 色板、主按钮渐变、字体、时间格式化
    ├── Models/
    │   ├── Vehicle.swift       # 车辆状态模型 + 派生状态（续航、健康项、胎压告警）
    │   ├── LiveExtras.swift    # 扩展接口模型：功能权限 / 蓝牙钥匙摘要 / 实名 / 哨兵 / PIN / 扩展车况
    │   ├── VehicleMessage.swift# 消息模型、8 种消息类型、分类
    │   └── UserSession.swift   # 登录会话模型（脱敏手机号、登录方式、有效期）
    ├── Services/
    │   ├── AuthService.swift   # 鉴权协议 + LiveAuthService（易盾图形验证 + 发码 + 验证码登录）+ MockAuthService（演示）
    │   ├── MGLoginCrypto.swift # 原版登录链路加密：手机号 AES-128-CBC（RMR3mP1qR7xL2nVz）+ Sign（HMAC-SHA256）
    │   ├── YiDunCaptcha.swift  # 网易易盾验证码封装（captchaId / 10s 超时，同原版 MGSafetyAuth）
    │   ├── LiveConfig.swift    # 真实网关配置（token / userId / VIN），只存本机
    │   ├── LiveAPIClient.swift # 真实网关客户端（GET/POST data=JSON、token 头、err_resp 解析）
    │   └── LiveMapper.swift    # 真实响应 → Vehicle / VehicleMessage 字段映射
    ├── Store/
    │   ├── AuthStore.swift     # 登录态仓库：真实验证码登录（并自动连接 Live）/ 演示登录 / Token 登录 / 退出 / 过期校验 / 持久化
    │   └── GarageStore.swift   # 状态仓库：Mock 双车 + 14 条消息种子 + 车控模拟；Live 连接 / 刷新 / 快照 / 真实指令
    ├── Views/
    │   ├── Components/MGCard.swift        # 卡片 / 区块标题 / 胶囊 / 圆形图标 / 按压样式
    │   ├── Login/LoginView.swift          # 一键登录主页 + 手机号/验证码登录 + 协议弹窗 + 验证码输入框
    │   ├── Login/LiveConnectSheet.swift   # 连接真实账号（粘贴 token / userId / VIN）
    │   ├── Profile/AccountSheet.swift     # 账号面板（登录信息 + 数据来源切换 + 退出登录）
    │   ├── Car/
    │   │   ├── CarHomeView.swift          # 爱车主页（头部含账号头像入口）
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
        ├── Assets.xcassets/               # AccentColor / LaunchBackground / CarBody / MsgEmpty / BatteryGreen10..100 / LoginBg / LoginHero / AppIcon
        └── Fonts/                         # MiSans-Regular/Demibold/Bold、Saira-Regular/Medium/Bold
```

---

## 4. 登录与 Mock 行为说明

- **登录（未登录先拦截）**：`RootView` 监听 `AuthStore.isLoggedIn`，未登录只显示 `LoginView`，看不到爱车与消息。
  - **手机号验证码登录（默认真实）**：`AuthStore` 默认使用 `LiveAuthService`。输入 11 位手机号 → 点「获取验证码」→ 弹出**网易易盾**图形验证（`captchaId b4800c43901c4113856a95938560ae0a`，10s 超时）→ 通过后 App 调 `POST https://capi-pv.saicmotor.com/app-mp/uais/1.1/graphicVerificationV2`（`mobilePhone` 为 AES-128-CBC 密文，带 `Sign`）发送短信 → 填入 6 位验证码 → 调 `POST uais/1.0/quickLoginByVcodeV2` → 用响应 `data.loginData.token` / `user_id` 自动连接 `mp.ebanma.com` 拉取真实车况与消息 → 成功后保存会话并进入爱车页。若连接真实数据失败，不会建立「已登录但仍是 Mock 数据」的会话。
  - **手机号加密与签名（逆向自原版 2.3.1）**：`MGLoginCrypto.encryptPhone` = `URLEncode(base64(随机 IV(16B) ‖ AES-128-CBC/PKCS7(手机号)))`，密钥 `RMR3mP1qR7xL2nVz`（原版 `+[RMHelper encryptText:error:]`）；`Sign` = `base64url_nopad(HMAC-SHA256("7348a8950be64ed280e88ce9", sorted(["/app-mp/<path>", Timestamp, dataJSON, "mgapp"]).joined()))`。算法已用抓包密文与签名逐字节校验。
  - **一键登录**：真实模式未接入（点击提示 `AuthError.carrierFailed`）；原版依赖运营商取号 SDK，复刻版不实现。
  - **演示模式（Mock）**：`AuthStore(service: MockAuthService())` 用于预览 / 演示：验证码固定 `123456` 并自动填入，一键登录用 `138****8000`；默认构建不再使用 Mock 登录。
  - **协议前置**：未勾选《用户协议》《隐私政策》时点登录会提示，协议可点开查看说明文本。
  - **会话持久化**：登录成功后写入 UserDefaults（`mglive.auth.session.v1`），保存手机号 / userId / token / 登录方式 / 服务端 `expiry_time`；重启自动恢复，回到前台校验过期；手机号格式、验证码错误（服务端 50080 等）均有错误提示。
  - **退出登录**：爱车页右上角头像 → 账号面板 → 退出登录（二次确认）→ 清除会话、停止充电计时器、重置演示车辆与消息，回到登录页。
- **双车辆**：`小白`（MG4 EV，68%、车窗未关、右前胎压 2.1 bar 告警）、`小紫`（MG Cyberster，86%、哨兵模式开启），右上角「切换车辆」切换。
- **14 条消息种子**：车辆 12 条 + 系统 2 条；未读 5 条（车 4 / 系统 1）→ Tab 角标与筛选计数。
- **车控指令**（`GarageStore.send`）：点击后弹 HUD，1s 后结算成功/失败，成功后自动写入一条未读消息（类型 = 远程车控 / 充电 / 哨兵），1.6s 后自动收起。
  - 上锁/解锁、寻车、空调、后备箱、车窗、座椅加热、方向盘加热、哨兵模式
- **充电模拟**：选择上限 80/90/100%；「立即充电」后每 2 秒 +1% 电量并扣减剩余分钟，达到上限自动停止并写入「充电完成」消息；「停止充电」立即结束。
- **车辆状态 Sheet**：「刷新」触发 HUD 并更新 `lastUpdated`。
- **已读**：点进消息详情即标为已读；「全部已读」清空未读。

---

## 5. 真实接口（Live，可选）

登录默认直连真实网关：手机号验证码登录成功后会自动切到真实车况与消息；也可以在账号面板随时「切回本地演示」。

### 5.1 怎么拿到 token / userId

- **方式一（推荐）**：登录页 →「其他手机号登录」→ 输入手机号 →「获取验证码」→ 过网易易盾图形验证（短信由 `uais/1.1/graphicVerificationV2` 发出）→ 填入 6 位验证码登录。登录接口是账号网关 `capi-pv.saicmotor.com/app-mp/uais/1.0/quickLoginByVcodeV2`，响应 `data.loginData.token` 为 token、`data.loginData.user_id` 为 userId。
- **方式二（粘贴）**：在 `capi-pv.saicmotor.com` 的 `quickLoginByVcodeV2`（或业务网关 `mp.ebanma.com` 的 `user/1.0/loginV2`）响应里取 `token` / `user_id`，登录页点 **「已抓取 Token？连接真实账号」** 粘贴（token 形如 `xxxx-prod_SAIC`，userId 为 14 位数字）→「连接并登录」。
- 已登录用户也可以在「账号」面板 →「数据来源」→「连接真实账号」进入同一面板。

> 注：「发送验证码」接口 `uais/1.1/graphicVerificationV2` 依赖网易易盾图形验证（已内置 SDK 3.8.7，`Vendor/`）与加密手机号（已还原）；「一键登录」依赖运营商 SDK，仍未接入。

### 5.2 连接后会发生什么

`GarageStore.connectLive` 依次调用（全部只读，不伪造签名）：

| 接口 | 用途 |
|---|---|
| `GET user/2.0/findSimpleBoundVehicleList` | 已绑定车辆（VIN / 车型 / 车牌 / 关系 / 绑定时间 / 物料码） |
| `GET user/2.0/findBoundVehicleInfo` | 车型全名、车牌、`relation`（1 车主 / 2 授权用户）、客服电话、实名 / PIN 状态 |
| `GET vp/1.2/getVehicleStatus` | 全量车况（`vehicle_value` 67 项数值 + `vehicle_state` 48 项布尔 + `vehicle_position` / `vehicle_security` / `vehicle_alerts`） |
| `GET vehicle/6.0/getFuncByVin` | 功能权限清单（实测 166 项） |
| `GET user/1.0/bluetoothAndDigitalKeys` | 蓝牙钥匙摘要（状态 / 有效期 / 遥控泊车；不保存 `secret_key` / `aes_key`） |
| `GET vehicle/2.0/getImgResourceByVinWithOstype` | 车图资源包 OSS 链接 |
| `POST user/1.1/checkRealNameStatus` | 实名核验（平铺表单 `token` + `vin`） |
| `POST vp/1.0/getSentinelStatus` | 哨兵状态（车主账号返回 200 但字段全为 `null`，如实展示为空） |
| `GET facade/1.0/queryCombinationPlanV2`、`facade/1.0/getVehResType` | 组合场景 / 资源类型（实测均返回 `[]`） |
| `GET user/1.0/checkTtsAuthority`、`grant/1.0/supplementGranteeUserId` | TTS 权限、补充授权用户 |
| `GET mqttpublish/1.0/mqttAuthApi`、`POST mqttpublish/1.1/mqttAuthApi` | MQTT 临时凭据可用性探测（不保存凭据、不建连） |
| `GET msg/1.0/queryAllMsgV2` → `msg/1.1/queryMsgV3` | 真实消息（按分类 `msgCat` 拉取） |

- 成功后写入本机 `UserDefaults`（`mglive.live.config.v1` / `mglive.live.snapshot.v1`），冷启动先展示上次快照（含扩展信息），再自动刷新；
- 扩展接口逐项容错：任一子接口失败只丢弃该子项（如权限、蓝牙钥匙、哨兵），不影响车况与消息主链路；成功结果按 VIN 缓存在快照的 `extras` 字段；
- 车辆状态映射见 `Services/LiveMapper.swift`：`battery_pack_prc` 千分比 → 电量、`driving_range` → 续航、`vehicle_state.lock` → 车锁、`*_tyre_pressure`（kPa/100）→ 胎压、`vehicle_battery`（0.01V）→ 12V 电瓶、`update_time`（毫秒）→ 更新时间；扩展映射（`vehicle_position` / `vehicle_security` / `vehicle_alerts`、`vehicle_battery_prc`、`charge_status`、`battery_lattice_number` 等）写入 `Models/LiveExtras.swift` 的 `VehicleExtras`；
- 消息映射：`msgTitle / msgContent / sendTime / topicCode` → 复刻版 `VehicleMessage`，按关键词归类到 8 种消息类型；
- 真实模式下的车控指令（`GarageStore.send` → `sendLive`）：映射到 `vp/1.1/requestLock`、`requestUnlockVehicle`、`requestFindVehicle`、`requestTurnOnAc/Off`、`requestOpenWindow/CloseWindow`、`requestUnlockBoot`、`requestHeatedSeat/StopHeatedSeat`、`vp/1.0/requestTurnOn/OffHeatedSteeringControl`，**能否成功以服务端返回为准**（如授权用户会被 `14751 你无权使用车辆` 拒绝，HUD 会原样显示该错误）；
- 尚未接入真实指令的动作（哨兵模式、开始/停止充电、充电上限）会明确提示「未接入」，不会假装成功；
- 「账号」面板可随时 **切回本地演示** 或 **断开真实账号并清除 Token**；退出登录同样会清除 Token 与快照。

### 5.3 安全与边界

- Token 只保存在本机 `UserDefaults`，**不写入代码仓库、不进入构建产物**，仓库内没有任何密钥或 token；`LiveConfig` 只保存用户自己粘贴的会话凭据。
- 已读状态在真实模式下仅记录在本机（`msg/1.0/updateReadV2` 的参数未完全确认，不做调用）。
- 真实接口字段语义来自抓包实测，详见 [`docs/LIVE_API.md`](docs/LIVE_API.md)。
- 抓包链路（路由器 DNS 劫持 + 复用 iPhone 已信任的 wloc** 自签 CA 现场签叶子证书 + SSH 反向隧道 + 本机代理 + DoH 回源）的可复用步骤与踩坑记录见 [`docs/CAPTURE_PLAYBOOK.md`](docs/CAPTURE_PLAYBOOK.md)；脚本在 `tools/capture/`（已脱敏，CA 私钥与抓包原始 JSON 不入库）。
- 尚未抓到、或需要车主账号（`relation = 1`）权限才能验证的接口 / 权限 / 登录链路，以及各自的补齐办法见 [`docs/PENDING_APIS.md`](docs/PENDING_APIS.md)。

---

## 6. 与原包（MG Live 2.3.1）的对应关系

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
| 登录页背景 `LoginBg` | `MGLoginModule.bundle/MGLoginModule_login_backgroundImage@3x.png` |
| 一键登录主视觉 `LoginHero` | `MGLoginModule.bundle/MGLoginModule_login_ip_oneLogin@3x.png`（紫色 MG07） |
| 登录模块类结构 | `MGLoginViewController` / `MGLoginInputCodeViewController` / `MGOneClickLoginManager` / `MGLoginPresenter` → 一键登录 + 验证码两段式 |
| 登录接口 | `uais/1.1/graphicVerificationV2`（发码，已接入：易盾 + AES 手机号 + Sign）、`uais/1.0/quickLoginByVcodeV2`（登录，已接入）、`uais/1.0/mpOneClickLogin`、`user/1.0/loginV2`、`thirdToken/1.0/thirdLogin` |
| 车控文案（错误码） | `Localizable.strings` 的 `vehicleControl_*`（1~1003） |

---

## 7. 后续扩展（可选）

- ~~**App 内发送验证码**~~：已完成——内置易盾 SDK 3.8.7 + `MGLoginCrypto`（AES-128-CBC 手机号 / HMAC-SHA256 Sign）。
- **一键登录**：需运营商取号 SDK 与原包签名，复刻版未实现。
- **Token 刷新 / 服务端退出登录**：当前仅使用 `quickLoginByVcodeV2` 返回的 token 与其 `expiry_time`；过期后需重新用验证码登录。
- **未接入的指令**：在 `GarageStore.liveCommandPath` 里补路径、在 `LiveAPIClient` 补参数即可（目前哨兵与充电控制留空，避免误报成功）。
- **已读同步**：确认 `msg/1.0/updateReadV2` 参数后，在 `GarageStore.markRead / markAllRead` 中调用。
- **Mock 全部收敛在** `AuthStore`（鉴权）与 `GarageStore`（车况 / 消息 / 指令）两处。

---

## 8. 已知限制

- 云编译已验证模拟器与真机编译通过（Xcode 16.4）；真机产物为**无签名 IPA**，需用 Sideloadly / 爱思助手 / AltStore 自签安装。
- 真实模式会真实发送短信（易盾图形验证 → `graphicVerificationV2`）；仅 `MockAuthService` 演示模式固定 `123456` / `138****8000`，登录态存 UserDefaults 而非 Keychain。
- 真实模式（Live）需要你自己抓包提供 token；token 过期（服务端 `14101`）后需要重新抓取；该账号若为「授权用户」则车控类接口会被拒绝，仅只读车况与消息可用。
- 真实接口未返回的字段（保养剩余里程/天数、SOH、充电上限；`getSentinelStatus` 车主账号返回 200 但 5 个字段全为 `null`）在真实模式下显示为「未提供 / 未接入」，不做编造；扩展接口的状态码（`status=3`、`charge_status=1009`、`realname_status=3` 等）只展示原始值，不臆测语义；
- 数字钥匙（CarKey / NFC）、蓝牙控车、哨兵视频、OTA、地图、语音等依赖系统能力或硬件的内容不在本次复刻范围。
- Mock 模式下所有车辆数据、消息、指令结果均为本地数据，不访问任何线上接口；只有切换或连接到真实账号后才会访问 `mp.ebanma.com`。
