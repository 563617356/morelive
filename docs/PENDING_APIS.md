# 待补接口与权限清单（未抓到 / 需车主权限）

本文汇总复刻版 Live 模式目前**还拿不到或还没法验证**的接口、参数与权限，以及各自的阻塞原因和补齐办法。所有内容均为协议层面的梳理，**不含 token、VIN、车牌、userId、手机号**等个人数据。

数据来源：原包静态逆向出的 627 条 `api_paths`（`MG Live 2.3.1`）+ 2026-12-21 路由器协作抓包实测的 102 条请求（流程见 [`CAPTURE_PLAYBOOK.md`](CAPTURE_PLAYBOOK.md)）+ **2026-12-25 车主账号（`relation=1`）抓包实测的 35 条请求 / 14 个接口**。

> ### 2026-12-26 更新：登录链路已抓到并接入验证码登录
>
> 用临时 `domains='*'` 抓到原版 `MGProject_PD/2.2.9`（iOS 18.0）的手机号验证码登录完整链路，**登录/账号接口在 `capi-pv.saicmotor.com/app-mp/`**（不是 `mp.ebanma.com`）：
>
> - `POST uais/1.1/graphicVerificationV2`：发送短信验证码；入参 `data` 含 `NECaptchaValidate`（网易易盾图形验证）、`brandCode=2`、`mobilePhone`（加密串）、`captchaId`；成功返回 `{"data":{"send":"true"}}`。复刻版已内置易盾 SDK 3.8.7 并还原手机号加密（`+[RMHelper encryptText:error:]`：AES-128-CBC/PKCS7，密钥 `RMR3mP1qR7xL2nVz`，随机 IV，`URLEncode(base64(IV‖CT))`）与 `Sign`（HMAC-SHA256，密钥 `7348a8950be64ed280e88ce9`），**已接入 `LiveAuthService.sendCode`**（2026-12-26 逆向自 2.3.1 解密 IPA）。
> - `POST uais/1.0/quickLoginByVcodeV2`：验证码登录；入参 `data` 为明文 JSON（`phone` / `vcode` / `uuid` / `deviceId` / `platformType` / `os_version` 等）；响应 `data.loginData` 返回 `token`、`user_id`、`expiry_time`（毫秒）。实测不带 `Sign` 头也能调用；**已接入 `LiveAuthService`**。
> - 登录后账号侧接口：`GET user/1.1/getOutSideServiceToken`、`POST user/2.0/findUserInfo`、`POST uais/1.1/fetchCcmUserInfoV2`、`POST user/1.0/registDeviceIdV2`（复刻版未依赖，仅记录）。
>
> ### 2026-12-25 更新：车主账号（`relation = "1"`）实测结果
>
> 本轮用**车主账号**抓包，以下旧结论被更新（完整字段见 [`LIVE_API.md`](LIVE_API.md)）：
>
> - `POST vp/1.0/getSentinelStatus`（原包 URL 为 `/app-mp//vp/1.0/getSentinelStatus`，双斜杠）：返回 **200**，`data` 中 `parkingPhotoSwitchStatus / remoteInspectStatus / updateTime / monitorFailureType / monitorStatus` **全为 `null`**（不再返回 `14751`）。已接入只读展示，控制接口 `sentinelCtrlReq` 仍未验证。
> - `GET facade/1.0/queryCombinationPlanV2`：返回 **200**，`data: []`（不再返回 `14751`）；`GET facade/1.0/getVehResType`：返回 200，`data: []`。
> - `GET user/1.0/bluetoothAndDigitalKeys`：返回 1 把蓝牙钥匙，`status = 3`、`enable = true`、`is_enable = true`、`key_privilege = null`、`if_remote_control_park = false`、`secret_key` / `aes_key` 已下发、`digital_key_list = []`；有效期 `key_start_time` / `key_end_time` 为毫秒时间戳。
> - `GET vehicle/6.0/getFuncByVin`：返回 **166 项**，全部 `permission = "1"`、`support = true`、`isEnable = 1`。
> - `POST user/1.1/checkRealNameStatus`：body 为平铺表单 `token=...&vin=...`，返回 `flag = true` 与脱敏 `engerNo`。
> - `GET user/1.0/checkTtsAuthority`：返回 200，`data: ""`；`GET grant/1.0/supplementGranteeUserId`：返回 200，`data: null`。
> - `GET mqttpublish/1.0/mqttAuthApi` 与 `POST mqttpublish/1.1/mqttAuthApi`：返回临时 `accessKeyId / accessKeySecret / clientId`；复刻版只记录可用性与 clientId，不保存凭据、不建立连接。
> - `GET vehicle/2.0/getImgResourceByVinWithOstype`（`ostype=IOS`、`appVersion=2.0`）：返回 OSS 上 `carbody-img/<hash>.zip` 链接，已接入链接展示，zip 解压取首图未接入。
> - `vp/1.2/getVehicleStatus`：`vehicle_position`、`vehicle_security`、`vehicle_alerts` 及 `vehicle_value` 扩展字段（`vehicle_battery_prc`、`charge_status`、`power_mode`、`battery_lattice_number`、`vehicle_alarm_status`、`fota_status`、`speed`、`heading`、`pm25`、`remote_climate_status`、`last_key_seen`）已映射展示。
> - **仍未验证**：`charge/1.0/chargeControl`、`charge/1.0/chargeSetting`、`vp/1.0/sentinelCtrlReq`、`msg/1.0/updateReadV2` 的真实参数与成功体；`chargeStatus` 等状态码语义未确认，界面只展示原始码。

当前实测账号的情况（**2026-12-21 的授权账号**）：**车辆 MG ES5，`relation = "2"`（授权用户，非车主），`key_privilege = 0`**。该账号下只读车况 / 消息类接口正常，凡涉及车辆控制或车主专属数据的接口返回：

```json
{"err_resp": {"code": "14751", "msg": "你无权使用车辆，请咨询车主或联系客服", "desc": "..."}}
```

> 2026-12-25 已用车主账号验证：上表在 `relation = 1` 下多数返回 200 与空数据（见顶部更新块），车控成功体仍未录制。

---

## 1. 需要「车主权限」（`relation = 1`）才能获取 / 验证的接口

> 说明：下表状态写「未抓到 / 未验证」的路径来自静态逆向或界面操作推测，**没有在真实车主账号上取过成功响应**，参数与返回体均未确认。用授权账号调用只会拿到 `14751`，拿不到成功体。

### 1.1 远程车控（全部 `14751`）

| 方法 | 路径 | 界面动作 | 复刻版接入 | 状态 |
|---|---|---|---|---|
| GET/POST | `vp/1.1/requestLock` | 上锁 | ✅ 已接入（Live 发真实请求） | 路径已确认；成功体未见过（授权账号被拒） |
| GET/POST | `vp/1.1/requestUnlockVehicle` | 解锁 | ✅ 已接入 | 同上 |
| GET/POST | `vp/1.1/requestFindVehicle` | 寻车 | ✅ 已接入 | 同上 |
| GET/POST | `vp/1.1/requestTurnOnAc` / `requestTurnOffAc` | 开 / 关空调 | ✅ 已接入 | 同上 |
| GET/POST | `vp/1.1/requestOpenWindow` / `requestCloseWindow` | 开 / 关车窗 | ✅ 已接入 | 同上 |
| GET/POST | `vp/1.1/requestUnlockBoot` | 开后备箱 | ✅ 已接入 | 同上 |
| GET/POST | `vp/1.1/requestHeatedSeat` / `requestStopHeatedSeat` | 座椅加热 开 / 关 | ✅ 已接入 | 同上 |
| GET/POST | `vp/1.0/requestTurnOnHeatedSteeringControl` / `requestTurnOffHeatedSteeringControl` | 方向盘加热 开 / 关 | ✅ 已接入 | 同上 |
| — | `vp/1.1/requestBlow` / `requestStopBlow`（及 `vp/1.0/requestBlowV2` 等） | 鸣笛 / 闪灯 | ❌ 未接入 | 静态逆向可见，参数与成功判定未抓 |
| — | `vp/1.1/requestTurnOnAcHeating` 等细分空调模式、`requestTurnOffAirClean`、`requestUpdateAcTemperature` | 空调细分 | ❌ 未接入 | 仅路径 |
| — | `vp/1.0/requestStartPowerLiftGate` / `requestStopPowerLiftGate` | 电动尾门 | ❌ 未接入 | 仅路径 |
| — | `vp/1.0/requestVentedSeat` / `requestStopVentedSeat` | 座椅通风 | ❌ 未接入 | 仅路径 |
| — | `vp/1.0/vehTemParkingReq` | 临时驻车 | ❌ 未接入 | 仅路径 |

> 车控类接口的真实困难不是路径而是**成功响应体**：成功时返回什么结构（是 `data:null` 还是带任务 ID、需要轮询 `getControlStatus`？）、执行结果怎么查，都还没见过。

### 1.2 哨兵模式 / 车辆安全

| 方法 | 路径 | 用途 | 状态 |
|---|---|---|---|
| POST | `vp/1.0/getSentinelStatus` | 哨兵状态 | ✅ 已接入只读。授权账号曾返回 `14751`；**车主账号实测返回 200，但 5 个字段全为 `null`**（见顶部更新块），返回体结构已确认 |
| — | `vp/1.0/sentinelCtrlReq` | 哨兵开关控制 | ❌ 未抓，参数未确认（Live 模式 HUD 明确提示未接入） |
| — | `vp/1.0/getSentinelResult` | 哨兵执行结果 | 仅路径 |
| — | `vp/1.0/getSentinelAlert`、`vp/1.0/requestSentinelAlertList` | 哨兵告警列表 | 仅路径 |
| — | `vp/1.0/requestSentinelShoutOutOssUrl`、`vp/1.0/sendSentinelShoutOutResult` | 哨兵远程喊话 | 仅路径 |
| — | `vp/1.0/getStolenStatus`、`vp/1.0/getStolenAlbum` | 防盗 / 被盗相册 | 仅路径 |
| — | `vp/1.0/requestRemoteInspect`、`vp/1.0/getRemoteInspectUrl` | 远程巡检 | 仅路径 |
| — | `vp/1.0/getParkPhotosUrl` | 停车照片 | 仅路径 |
| — | `vp/1.0/getPrivacyStatus` | 隐私状态 | 仅路径 |

### 1.3 充电控制（参数未确认 + 授权账号被拒）

| 方法 | 路径 | 用途 | 状态 |
|---|---|---|---|
| — | `charge/1.0/chargeControl` | 开始 / 停止充电 | 路径已知，**指令参数从未抓到**（抓包期间没有真实点过，且授权账号无权限），复刻版 UI 上「开始 / 停止充电」在 Live 模式明确提示未接入 |
| — | `charge/1.0/chargeSetting` | 充电上限（80/90/100%） | 同上，参数未确认（字段名可能是 `chargeUpperLimit` / `soc` 之类，未经证实） |
| — | `charge/1.0/getCommandStatus` | 充电指令执行结果 | 仅路径 |
| — | `charge/1.0/heatBatteryPack` | 电池预热 | 仅路径 |
| — | `charge/1.0/reserveChargeSetting` | 预约充电 | 仅路径 |
| — | `saicpower/1.0/finishCharge`、`scanCharge`、`getChargeAuth`、`timerUpdateCharge` | 公共桩 / 扫码充电 | 仅路径（属「服务」范围，复刻版已移除） |

### 1.4 组合场景 / 一键备车

| 方法 | 路径 | 用途 | 状态 |
|---|---|---|---|
| GET | `facade/1.0/queryCombinationPlanV2` | 组合场景方案 | ✅ 已接入只读。授权账号返回 `14751`；**车主账号实测返回 200、`data: []`** |
| — | `vp/1.0/requestTurnOnCombinationControl` / `requestTurnOffCombinationControl` | 执行 / 取消组合场景 | ❌ 仅路径(未接入) |

### 1.5 车主专属的消息与数据

| 项目 | 现象 | 原因 |
|---|---|---|
| 车辆告警类消息（`msgCat = 2..10`） | 逐一实测 `queryMsgV3?msgCat=2..10` 全部返回 `data: []` | 该账号只有 `msgCat=1`（系统 / 运营）的 1 条积分到期通知；车辆告警、远程车控结果、充电提醒、保养提醒、OTA 等消息**只有车主账号才会收到**，字段结构与 `msgCat` 对应关系未知 |
| `vehicle_alerts`（`getVehicleStatus` 内） | 本次样本为空 | 同上 |
| 保养数据（`as/1.0/findMaintainPlan`、`car/vehicle/getEntireCarInfo` 等） | 未抓 | 需要车主 + 有保养记录；复刻版真实模式下「保养剩余里程 / 天数」显示「真实接口未提供」 |
| SOH / 电池健康度 | 未在 `vehicle_value` 中找到可靠字段 | 需对照原包「车辆健康」页实测抓包确认 |

---

## 2. 已抓到路径 / 已试出请求，但**参数或语义未确认**的接口

| 接口 | 现象 | 缺少什么 | 怎么补 |
|---|---|---|---|
| `msg/1.0/updateReadV2` | 带 `userId + brandCode + msgCat + token` 返回 `500 后台出错，休息一下`（`resp_body` 124B 错误体） | 缺必填参数（很可能是消息 ID / 类型字段，如 `msgId`、`msgCat` 语义不是分类而是「全部/单条」之类） | 在原 App 里**真正点一次「全部已读」或进入消息详情**并抓包看真实 URL；本次抓包中该请求是我的测试请求，不是 App 发出的 |
| `vp/1.2/requestVehicleStatus` | 返回 `200` + `data: null` | 刷新是异步的；未确认是否需要轮询 `getVehicleStatus` 及建议间隔 | 连续抓「刷新车况」后的请求序列 |
| `msg/1.1/queryMsgV3` 的 `msgCat` 枚举 | 1 有数据，2–10 空 | 2–10 各代表什么分类（车辆 / 充电 / 暖冬 / OTA…）未确认 | 车主账号抓包 + 对比 App 消息页分类 Tab |
| `msg/1.1/queryMsgV2`、`msg/1.1/queryMsgV2`（旧版） | `queryMsgV2` 不带 `msgCat` 返回 500 | 同 `msgCat` | 同上，或在静态逆向里找调用点的常量 |
| `facade/1.0/getWeather` | 返回 200，但数据字段多为 `null` | 是否需要城市 / 经纬度参数才返回真实天气 | 对比 App 打开天气卡片时的请求参数 |
| `user/1.0/bluetoothAndDigitalKeys` | 返回蓝牙钥匙列表（`tbox_mac`、`key_privilege`、`status`、`secret_key` / `aes_key` 等） | 车主账号已实测（`status=3`、`enable=true`、`key_privilege=null`、`if_remote_control_park=false`）；已做只读摘要展示，**不保存密钥**；蓝牙控车本身需要 BLE 链路 | 已完成只读映射；蓝牙控车不接入 |
| `mqttpublish/1.0/mqttAuthApi` / `1.1` | 返回阿里云 MQTT 临时凭据（`accessKeyId` / `accessKeySecret` / `clientId`） | 复刻版只探测可用性并记录 clientId，不保存凭据、不建连（实时状态推送 / 车控结果回推） | 若要做实时刷新再接，需 MQTT 客户端与 topic 订阅规则 |
| `vehicle/6.0/getFuncByVin` | 车主账号实测返回 166 项功能权限（`functionCode / support / permission / isEnable`），全部 `permission="1"`、`support=true`、`isEnable=1` | ✅ 已接入只读展示（总数 / 启用数 / 权限码展开）；权限码与 8 宫格按钮的对应关系未确认，暂不据此隐藏按钮 | 可按原包映射表再补「按权限隐藏」 |

---

## 3. 真实登录链路（2026-12-26 已联调）

账号网关：`https://capi-pv.saicmotor.com/app-mp/`（与车况网关 `mp.ebanma.com` 不同）；登录换到的 `token` / `user_id` 同时在两个网关通用。

| 方法 | 路径 | 用途 | 状态 |
|---|---|---|---|
| POST | `uais/1.1/graphicVerificationV2` | 发送短信验证码（需易盾图形验证 + 加密手机号） | ✅ 已接入 `LiveAuthService.sendCode`：内置易盾 SDK 取 `NECaptchaValidate` → 手机号 AES-128-CBC 加密（`RMR3mP1qR7xL2nVz`）→ 带 `Sign` 调用 |
| POST | `uais/1.0/quickLoginByVcodeV2` | 验证码登录（明文 `data` JSON） | ✅ 已接入 `LiveAuthService`：返回 `data.loginData.token / user_id / expiry_time`；实测不校验 `Sign` |
| GET | `user/1.1/getOutSideServiceToken` | 外部服务 JWT | 仅记录，未接入 |
| POST | `user/2.0/findUserInfo` | 用户资料 | 仅记录，未接入 |
| POST | `uais/1.1/fetchCcmUserInfoV2` | CCM 用户信息（积分 / 等级） | 仅记录，未接入 |
| POST | `user/1.0/registDeviceIdV2` | 登录后注册设备 ID | 仅记录，未接入 |
| — | `uais/1.0/mpOneClickLogin` | 一键登录（运营商取号） | 未接入：需运营商 + 原包签名 SDK |
| — | `uais/1.0/verifyCode2Mobile` | 旧发送验证码路径 | 已探测存在但返回 `14752 用户无操作权限`，不使用 |
| — | `user/1.0/loginV2` | 账号密码登录 | 仅路径 |
| — | `thirdToken/1.0/thirdLogin` | 第三方登录（微信 / Apple） | 仅路径 |
| — | （退出登录） | 使 token 失效 | 未确认路径；复刻版退出仅清本地 |

登录成功后 `AuthStore.login` 在写入会话前调用 `GarageStore.connectLive(LiveConfig(token:userId:))`，因此真实验证码登录会直接切换到真实车况与消息；连接失败不会留下「已登录但仍是 Mock 数据」的会话。发送验证码按钮在真实模式下为「获取验证码」：点击后弹出网易易盾图形验证，通过后自动发码并进入 6 位验证码输入。

---

## 4. 复刻版不接入 / 超出范围的能力（含 iOS 端权限）

以下内容在静态逆向 / 原包 entitlements 中存在，但**不属于「爱车 + 消息」复刻范围**，或需要 Apple 特批权限，本仓库有意不实现：

### 4.1 iOS 端权限 / 能力（来自原包 entitlements，Team `DAM47E27G9`）

| 权限 / 能力 | 原包用途 | 复刻版 |
|---|---|---|
| `com.apple.developer.carkey.session`（CarKey 数字钥匙） | 手机当车钥匙（NFC / UWB 解锁） | ❌ 需 Apple 特批 + 车厂合作，未实现 |
| `com.apple.developer.contactless-payment-pass-provisioning` | 数字钥匙 / 支付卡配发 | ❌ 未实现 |
| `com.apple.developer.networking.HotspotConfiguration` | 车机热点连接（车载 Wi-Fi） | ❌ 未实现 |
| `com.apple.developer.siri` + Siri Extension App Group | 语音控车（「嘿 Siri，打开空调」） | ❌ 未实现 |
| `aps-environment: production`（推送） | 车辆告警 / 车控结果推送 | ❌ 已移除（复刻版靠打开 App 轮询） |
| Associated Domains（`h5.saicmg.com` 等 Universal Link） | 活动 / 商城 H5 跳转 | ❌ 已随商城 / 发现一起移除 |
| 蓝牙后台 / 定位 / 通讯录 / 相册等 | 蓝牙钥匙、附近充电桩、社区发帖 | ❌ 已移除 |

### 4.2 范围外接口（不打算复刻）

| 模块 | 例子 | 原因 |
|---|---|---|
| 商城 / 积分 / 支付 | `vmall`、`pmall`、`ebanma` 商城、支付宝 / 微信 / 银联 | 需求明确移除 |
| 服务 | 保养预约 `saicmaintain/*`、道路救援、试驾、网点 | 需求明确移除 |
| 发现 / 社区 / 直播 | 资讯、视频、话题、排行榜 | 需求明确移除 |
| OTA | `fota/1.0/*`（`versionDetection`、`requestUpgradeNow` 等） | 需要车机配合，超出复刻范围 |
| 广告 / 埋点 | 开屏、Banner、GrowingIO | 需求明确移除 |
| 实时推送 | `mqttpublish`、MQTT 长连接 | 可选扩展，未做 |

---

## 5. 补齐这些缺口需要的条件（按性价比排序）

| 顺序 | 条件 | 能解锁什么 | 怎么操作 |
|---|---|---|---|
| ① | **车主账号（`relation = 1`）的 token** | 车控成功体、`getFuncByVin` 权限差异、`vehicle_alerts`、充电控制、哨兵开关 | ✅ 2026-12-25 已用车主账号补抓一轮只读接口（见顶部更新块）；车控 / 充电 / 哨兵控制成功体仍未录制，需按 ③ 实际点按 |
| ② | **在原 App 真正点一次「全部已读」+ 打开一条消息详情** | `updateReadV2` 的真实参数 | 路由器协作抓包链路 + 手机操作，5 分钟 |
| ③ | **在原 App 真正点一次「开始充电 / 设置充电上限 / 哨兵开关」**（需车主账号） | `chargeControl`、`chargeSetting`、`sentinelCtrlReq` 的参数与成功响应 | 同 ①，抓包时特意点这几个按钮 |
| ④ | ~~抓一次 App 发短信验证码 → 输码登录~~ | 发码与登录均已接入：解密 IPA 2.3.1 还原易盾 + 手机号 AES 加密 + `Sign` | ✅ 2026-12-26 已完成抓包、逆向与接入（见顶部更新块） |
| ⑤ | 对照原包「车辆健康 / 保养」页抓包 | 保养剩余、SOH 等字段 | 同 ① |

---

## 6. 复刻版当前的降级行为（不编造数据）

- 未接入的动作（哨兵模式、开始 / 停止充电、充电上限）在 Live 模式下**明确提示「未接入」**，不伪装成功；
- 车控指令被服务端拒绝时（如 `14751`），HUD 原样显示服务端错误文案；
- 接口未提供的字段（保养剩余里程 / 天数、SOH、制动液、充电上限；`getSentinelStatus` 车主账号返回 200 但 5 个字段均为 `null`）显示「真实接口未提供 / 未接入」，不推断为已开启；
- 已读状态在 Live 模式仅记录在本机（因为 `updateReadV2` 参数未确认），不调用该接口。
