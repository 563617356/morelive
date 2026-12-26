# 真实网关协议说明（脱敏）

本文记录复刻版 Live 模式使用的 `mp.ebanma.com` 网关协议，来自对原版 MG Live 2.3.1 的抓包实测（2026-12-21 授权用户 `relation=2` + 2026-12-25 车主用户 `relation=1`）。
文中不含任何 token、密钥、账号、VIN、车牌、手机号等个人数据；Token 需由用户自己在运行时粘贴，仅保存在本机。

## 1. 网关与调用格式

- Base：`https://mp.ebanma.com/app-mp/`
- GET：`/app-mp/<path>?data=<urlencoded JSON>`
- POST：`/app-mp/<path>`，`Content-Type: application/x-www-form-urlencoded`，body 为 `data=<urlencoded JSON>`
- **例外 1**：`POST user/1.1/checkRealNameStatus` 的 body 是平铺表单 `token=<token>&vin=<VIN>`（不包 `data=`）
- **例外 2**：`POST /app-mp//vp/1.0/getSentinelStatus` 原包路径带双斜杠（`baseURL` 以 `/` 结尾，客户端再以 `/` 开头的 path 拼接还原）
- `data` 为 JSON 字符串（原包是带缩进与空格的 pretty JSON），固定包含 `appId: "MG"`、`timestamp`（毫秒字符串）、`token`
- 按接口附加：`vin`、`userId`、`brandCode: "2"`、`nonce`、`pageNo`、`pageSize`、`msgCat`、`ostype`、`appVersion`、`appkey`、`clientId` 等
- 请求头：`token`、`userid`、`brandCode: 2`、`timestamp`，以及 `appId: MG`、`app-type: mgapp`、`versionCode: 2.2.9`、`channelID: MG`、`os: iOS`、`osVersion`、`Model`、`Accept-Language: zh-cn`、`X-client-id: App`、`Uuid`、`User-Agent`
- **`sign` 头非强制**：实测去掉 `sign` 与 `nonce` 后只读接口仍返回 200 与正常数据
- 业务错误：`{"err_resp": {"code": "...", "msg": "...", "desc": "..."}}`

| err_resp.code | 含义 | 处理 |
|---|---|---|
| `14101` | 登录态失效 | `LiveError.sessionExpired`，提示重新抓取 token |
| `14751` | 你无权使用车辆，请咨询车主或联系客服 | 原样显示在 HUD / 同步失败条（授权用户常见） |
| `500` | 后台出错，休息一下 | 多为参数缺失或服务端异常（如 `queryMsgV3` 不带 `msgCat`） |

## 1.1 账号网关与登录（2026-12-26 实测）

- Base：`https://capi-pv.saicmotor.com/app-mp/`（登录 / 账号接口；登录换到的 `token` / `user_id` 同样可用于 `mp.ebanma.com` 车况接口）
- 发送验证码：`POST uais/1.1/graphicVerificationV2`
  - body：`data=<urlencoded JSON>`，字段：`NECaptchaValidate`（网易易盾图形验证 token）、`captchaId`、`brandCode: 2`、`mobilePhone`（加密串）
  - 响应：`{"data":{"send":"true"}}`；校验失败返回 `err_resp.code = 21102 校验失败`
  - 手机号加密（原版 `+[RMHelper encryptText:error:]`，逆向自 2.3.1 解密 IPA）：`URLEncode(base64(IV(16B 随机) ‖ AES-128-CBC/PKCS7(手机号 UTF-8)))`，密钥 `RMR3mP1qR7xL2nVz`（已用抓包密文解密出明文手机号验证）
  - `Sign` 头：`base64url_nopad(HMAC-SHA256("7348a8950be64ed280e88ce9", sorted(["/app-mp/uais/1.1/graphicVerificationV2", Timestamp, dataJSON, "mgapp"]).joined()))`，并带 `X-Saic-Security-Version: v1`
  - 网易易盾：`captchaId = b4800c43901c4113856a95938560ae0a`，`timeout = 10s`，`alpha = 0.7`，`mode = 2`，`lang = 1`（中文），`frame = CGRectZero`（原版 `MGSafetyAuth` 的 `-manager` 配置）
  - 复刻版已内置易盾 SDK 3.8.7（`Vendor/VerifyCode.xcframework`），`LiveAuthService.sendCode` 先弹易盾取 `NECaptchaValidate`，再用 `MGLoginCrypto` 加密手机号并签名调本接口
- 验证码登录：`POST uais/1.0/quickLoginByVcodeV2`
  - body：`data=<urlencoded JSON>`（明文），关键字段：`phone`、`vcode`、`uuid`、`deviceId`、`mobile_type` / `mobile_brand`（机型标识）、`phoneName`、`app_version: "3"`、`appType: "MG"`、`platformType: "ios"`、`brandCode: 2`、`os_version`、`sid: ""`
  - 请求头：`Uuid`、`timestamp`、`X-Client-Id: App`、`Watch-Man-Check-Flag: T`、`Watch-Man-Check-Type: IOS`、`Watch-Man-Mobile` 等；实测**不校验 `Sign` 头**
  - 成功响应：`data.loginData` 含 `token`（`*-prod_SAIC`）、`user_id`、`mobile`、`user_name`、`expiry_time`（毫秒）、`loginResult: true`；顶层另有 `mv_code`
  - 失败响应：`err_resp`（例：无效手机号 / 验证码返回 `code: 50080` 及中文提示）
- 复刻版接入：`LiveAuthService.sendCode` = 易盾取 validate → `graphicVerificationV2`；`LiveAuthService.login` 调 `quickLoginByVcodeV2` → `AuthStore.login` 在写入会话前用 `token` + `user_id` 调 `GarageStore.connectLive` → 真实车况。
- 登录后账号侧（仅记录，未接入）：`GET user/1.1/getOutSideServiceToken`（外部服务 JWT）、`POST user/2.0/findUserInfo`、`POST uais/1.1/fetchCcmUserInfoV2`、`POST user/1.0/registDeviceIdV2`。

## 2. 接口总览

### 2.1 已接入的只读接口（客户端 + 映射 + 界面）

| 方法 | 路径 | 关键参数 | 实测返回（车主账号） | 复刻版用途 |
|---|---|---|---|---|
| GET | `user/2.0/findSimpleBoundVehicleList` | — | `data.list[*]`：`vin / model_name / vehicle_no / relation / relation_list / bind_vehicle_time / material_code` | 已绑车辆列表、绑定时间 |
| GET | `user/2.0/findBoundVehicleInfo` | `vin` | `series_name`、`series_code`、`vehicle_series_id`、`model_name`、`vehicle_no`、`relation`（1 车主 / 2 授权）/ `relation_list`、`phone_number`（客服）、`whether_real_name_authentication`、`realname_status`、`vehicle_pin_code_flag`、`pin_status_list[*]`（`config_type`、`config_status`）、`vehicle_project_code`、`lite` / `is_lite` | 车辆档案、客服电话、实名 / PIN 状态 |
| GET | `vp/1.2/getVehicleStatus` | `vin` | `vehicle_position` + `vehicle_security` + `vehicle_alerts` + `vehicle_value`（67 项）+ `vehicle_state`（48 项）+ `update_time` | 车况主数据 + 位置 / 隐私 / 告警 / 扩展字段 |
| GET | `vp/1.2/requestVehicleStatus` | `vin`、`nonce` | `data: null`（异步，随后重拉 `getVehicleStatus`） | 刷新车况 |
| GET | `vehicle/6.0/getFuncByVin` | `vin` | `data[*]`：`functionCode`（如 `1-1-1-2-0`）、`permission`、`support`、`isEnable`、`isShowLogo`、`preInspection`、`sort`；车主账号样本 166 项全部 `permission="1"`、`support=true`、`isEnable=1` | 功能权限总数 / 启用数 / 权限码列表（仅展示，不做猜测性隐藏） |
| GET | `user/1.0/bluetoothAndDigitalKeys` | `userId` | `data.bluetooth_key_list[*]`：`license_no`、`key_start_time` / `key_end_time`（毫秒）、`tbox_mac`、`key_reference`、`status`（样本 `3`）、`enable` / `is_enable`、`if_remote_control_park`、`key_privilege`（样本 `null`）、`secret_key`、`aes_key`；`digital_key_list`（样本 `[]`） | 只映射状态 / 有效期 / 遥控泊车 / 是否下发密钥；**不保存 `secret_key`、`aes_key`、`owner_mobile`** |
| GET | `vehicle/2.0/getImgResourceByVinWithOstype` | `vin`、`ostype=IOS`、`appVersion=2.0` | `data.url`：阿里云 OSS 上的 `carbody-img/<hash>.zip` | 车图资源包链接（界面可打开；zip 解压取首图暂未接入） |
| POST | `user/1.1/checkRealNameStatus` | 平铺表单 `token`、`vin` | `data.flag`（是否已实名）、`data.engerNo`（服务端脱敏，形如 `A12****7`）、`data.vin` | 实名核验展示 |
| POST | `vp/1.0/getSentinelStatus`（原包双斜杠 `//vp/...`） | `vin`、`userId` | 车主账号返回 200，`data`：`parkingPhotoSwitchStatus / remoteInspectStatus / updateTime / monitorFailureType / monitorStatus` 全为 `null` | 哨兵状态（返回空字段时如实显示，不编造开启状态） |
| GET | `facade/1.0/queryCombinationPlanV2` | `userId`、`vin`、`brandCode=2` | 车主账号返回 200，`data: []` | 组合场景方案数量 |
| GET | `facade/1.0/getVehResType` | `vin` | 车主账号返回 200，`data: []` | 车辆资源类型数量 |
| GET | `user/1.0/checkTtsAuthority` | — | 车主账号返回 200，`data: ""` | TTS 权限（空串 = 未开通） |
| GET | `grant/1.0/supplementGranteeUserId` | `brandCode=2` | `data: null` | 补充授权用户（无） |
| GET | `mqttpublish/1.0/mqttAuthApi` | `clientId`（`GID_ios_mg@@@<Uuid>`）、`vin`、`appVersion=2.3.1` | `data.data`：`accessKeyId`、`accessKeySecret`、`clientId`（MQTT 临时凭据） | 只记录「可用性 + clientId」，丢弃临时凭据 |
| POST | `mqttpublish/1.1/mqttAuthApi` | `appkey=MG`、`clientId` | 同上（1.1 版本） | 同上 |
| GET | `msg/1.0/queryAllMsgV2` | `userId`、`brandCode=2` | `data[*]`：`{msgCat, latestMessage, totalCount}` | 消息分类概览 |
| GET | `msg/1.1/queryMsgV3` | `userId`、`brandCode=2`、`pageNo`、`pageSize`、`msgCat` | `data[*]`：`msgCat / topicCode / msgTitle / msgContent / parameter / sendTime` | 消息列表（**必须带 `msgCat`**，缺省 500） |

> 说明：`queryAllMsgV2` / `queryMsgV3` 的返回结构与 2026-12-21 一致；`mqttpublish` 的返回为双层 `data.data`，映射时单独处理。

### 2.2 车控指令（Live 模式 `GarageStore.send` 映射）

| 界面动作 | 路径 |
|---|---|
| 上锁 / 解锁 | `vp/1.1/requestLock` / `vp/1.1/requestUnlockVehicle` |
| 寻车 | `vp/1.1/requestFindVehicle` |
| 开启 / 关闭空调 | `vp/1.1/requestTurnOnAc` / `vp/1.1/requestTurnOffAc` |
| 开启 / 关闭车窗 | `vp/1.1/requestOpenWindow` / `vp/1.1/requestCloseWindow` |
| 开启后备箱 | `vp/1.1/requestUnlockBoot` |
| 座椅加热 开 / 关 | `vp/1.1/requestHeatedSeat` / `vp/1.1/requestStopHeatedSeat` |
| 方向盘加热 开 / 关 | `vp/1.0/requestTurnOnHeatedSteeringControl` / `vp/1.0/requestTurnOffHeatedSteeringControl` |

`data` 里带 `vin`、`userId`、`brandCode: "2"`。返回值与成功判定以服务端为准；授权用户会被 `14751` 拒绝。

**未接入（界面会明确提示，不假装成功）**

- 哨兵模式控制：`vp/1.0/sentinelCtrlReq` 参数未验证（`getSentinelStatus` 已接入只读，车主账号实测字段全为 null）；
- 充电控制：`charge/1.0/chargeControl` 参数未抓包验证；
- 充电上限：`charge/1.0/chargeSetting` 参数未验证；
- 已读同步：`msg/1.0/updateReadV2` 参数未确认，已读仅记在本机；
- 车图 zip 解压出首图：只接入 OSS 链接展示；
- MQTT 长连接订阅：只接入临时凭据可用性探测，不建立连接、不落盘凭据。

## 3. `getVehicleStatus` 字段 → 模型映射

### 3.1 顶层结构

| 顶层 key | 内容 | 映射 |
|---|---|---|
| `vehicle_value` | 67 项数值 | `Vehicle` 主字段 + `VehicleExtras` 扩展字段 |
| `vehicle_state` | 48 项布尔 | `Vehicle` 车身 / 空调 / 在线状态 |
| `vehicle_position` | `latitude`（字符串）、`longitude`（字符串）、`altitude`、`satellites`、`gps_status`、`gps_time`（毫秒）、`hdop` | `VehicleExtras.latitude/longitude/altitude/satellites/gpsStatus/gpsTime/hdop` |
| `vehicle_security` | `position_authorization_status`、`privacy_status` | `VehicleExtras.positionAuthorized / privacyEnabled` |
| `vehicle_alerts` | 数组（样本 `[]`） | `VehicleExtras.alerts`（空数组时为「无」） |
| `update_time` | 毫秒时间戳 | `Vehicle.lastUpdated` |

### 3.2 `vehicle_value` 主映射（`Vehicle`，原已接入）

| 接口字段 | 含义 | 映射 |
|---|---|---|
| `battery_pack_prc` | 动力电池电量（千分比，如 596 = 59.6%） | `Vehicle.soc = round(x/10)` |
| `driving_range` / `battery_pack_range` | 续航 km | `rangeKm`（`fullRangeKm` 按 `range*100/soc` 反推） |
| `odometer` | 总里程 km | `odometerKm` |
| `front_left_tyre_pressure` 等 4 项 | 胎压 kPa | `tirePressures = kPa/100`（bar） |
| `vehicle_battery` | 12V 电瓶（0.01V，如 1230 = 12.30V） | `batteryVoltage` |
| `climate_on_off_status`、`target_temperature` | 空调开关与设定温度 | `acOn`、`acTemperature` |
| `localfront_left_seat_heat_level`、`steer_heat_level` | 座椅 / 方向盘加热档位 | `seatHeatingLevel`、`steeringHeating` |
| `chrgng_rmnng_time` | 充电剩余分钟（`1023` 为无效值） | `chargeRemainingMinutes` |
| `update_time` | 毫秒时间戳 | `lastUpdated` |

### 3.3 `vehicle_value` 扩展映射（`VehicleExtras`，2026-12-25 新增）

| 接口字段 | 样本值 | 展示 |
|---|---|---|
| `vehicle_battery_prc` | 700 | 12V 电量 = `700/10 = 70%`（原始值一并标注） |
| `charge_status` | 1009 | 充电状态码（原始值） |
| `power_mode` | 0 | 电源模式（原始码） |
| `battery_lattice_number` | 3 | 电池串数 |
| `vehicle_alarm_status` | 2 | 整车报警状态码（原始码） |
| `fota_status` | 0 | FOTA 状态码（原始码） |
| `speed` / `heading` | 0 / 0 | 车速 km/h、航向角° |
| `exterior_pm25` / `interior_pm25` | 0 / 0 | 车内外 PM2.5 |
| `remote_climate_status` | 0 | 远程空调状态码 |
| `last_key_seen` | 23899 | 原始数值（语义未确认，不按时间戳解析） |

> 其余字段（`bms_charge_status`、`battery_pack_fault_status`、`pwr_lftgt_pos`、`charge_door_position_status` 等）保留在原始响应里，未做展示。

### 3.4 `vehicle_state` 映射

`lock` → `isLocked`；`door / driver_door / passenger_door / rear_left_door / rear_right_door` → `doorsClosed`；`window / driver_window / passenger_window / rear_left_window / rear_right_window / sunroof` → `windowsClosed`；`boot` → `trunkClosed`；`bonnet` → `frunkClosed / hoodClosed`；`can_bus`、`vehicle_battery_connected` → `isOnline`；`charge` → `isCharging`；`climate`、`air_clean` → `acOn / airClean`。

接口未提供、复刻版不编造的字段：保养剩余里程 / 天数、SOH、制动液、哨兵开关状态、充电上限。真实模式下这些位置显示「真实接口未提供 / 未接入」。

## 4. 扩展接口映射与安全边界

### 4.1 车辆档案（`findBoundVehicleInfo` + `findSimpleBoundVehicleList`）

- `series_name` + `vehicle_series_id` → 车系（如 `MG ES5 · ID 34575`）
- `vehicle_project_code` → 项目代码；`phone_number` → 客服电话；`bind_vehicle_time` → 绑定时间
- `whether_real_name_authentication` → 实名认证（车辆档案）；`realname_status`（样本 `3`）→ 原始状态码
- `vehicle_pin_code_flag` → PIN 码是否设置；`pin_status_list[*]` → `config_type` / `config_status` 原样展示（样本 2 项 `config_status=-1`，语义未确认）
- `lite` / `is_lite` → 是否精简版车辆

### 4.2 功能权限（`vehicle/6.0/getFuncByVin`）

`VehicleExtras.functionPermissions` 保存 `functionCode / permission / support / isEnable`；界面显示总数、`isEnable && support` 数量，并可展开查看全部权限码。**不根据权限码猜测对应到 8 宫格按钮**，以免误隐藏。

### 4.3 蓝牙钥匙（`user/1.0/bluetoothAndDigitalKeys`）

- 仅映射：`license_no`（不落盘展示，避免多余个人数据）、`status`、`enable` / `is_enable`、`key_start_time` / `key_end_time`、`if_remote_control_park`、是否存在 `secret_key`
- **`secret_key`、`aes_key`、`owner_mobile`、`owner_name` 一律不进入模型、不写入快照、不输出到界面或日志**
- `status=3` 的语义、`digital_key_list` 结构本轮样本为空，未确认；界面只显示「状态码 3」

### 4.4 实名核验（`POST user/1.1/checkRealNameStatus`）

平铺表单 `token` + `vin`，返回 `flag` 与已脱敏的 `engerNo`；只保存 `verified` 与脱敏串用于展示，不保存原始证件信息（接口本身也未返回）。

### 4.5 哨兵（`POST vp/1.0/getSentinelStatus`）

车主账号返回 200，`parkingPhotoSwitchStatus / remoteInspectStatus / updateTime / monitorFailureType / monitorStatus` 全为 `null`。模型 `SentinelSummary.hasData=false`，界面显示「接口返回空字段（未开通或未上报）」；不做「已开启」推断。

### 4.6 能力探测

| 接口 | 实测 | 界面 / 模型 |
|---|---|---|
| `facade/1.0/queryCombinationPlanV2` | 200，`data: []` | `combinationPlanCount = 0` |
| `facade/1.0/getVehResType` | 200，`data: []` | `resourceTypeCount = 0` |
| `user/1.0/checkTtsAuthority` | 200，`data: ""` | `ttsAuthorized = false` |
| `grant/1.0/supplementGranteeUserId` | 200，`data: null` | `supplementGranteeUserId = nil` |
| `mqttpublish/1.0/mqttAuthApi` / `1.1` | 200，返回临时 `accessKeyId/accessKeySecret/clientId` | 只保存 `mqttReady` + `clientId`，临时凭据丢弃 |

### 4.7 车图资源包（`vehicle/2.0/getImgResourceByVinWithOstype`）

`ostype=IOS`、`appVersion=2.0`，返回 OSS 上 `carbody-img/<hash>.zip`。当前只保存链接并在「能力与资源」中提供「打开车图资源包」；未内置 zip 解压与首图替换。

## 5. 消息字段 → 界面字段映射

| 接口字段 | 说明 | 映射 |
|---|---|---|
| `msgTitle` | 标题 | `VehicleMessage.title` |
| `msgContent` | 正文 | `VehicleMessage.body` |
| `sendTime` | `yyyy-MM-dd HH:mm:ss`（Asia/Shanghai） | `VehicleMessage.date`（解析失败回退 `parameter.push_time` 毫秒） |
| `topicCode` | 主题码，如 `SaicMALinkflow`（运营 / 系统通知） | 归类到 `MessageKind.system`，其余按标题 / 正文关键词归类 |
| `msgCat` | 分类；`1` 为系统 / 运营类（实测该分类为唯一有数据的分类） | 用于 `queryMsgV3` 分类拉取 |

消息接口不返回已读状态，真实模式下所有拉取到的消息按未读展示，「全部已读」只在本机生效。

## 6. 复刻版代码位置

- `MGLiveLite/Services/LiveConfig.swift`：配置模型（token / userId / vin / baseURL）与脱敏展示
- `MGLiveLite/Services/LiveAPIClient.swift`：请求构造（`data=` JSON / 平铺表单）、错误解析、全部接口封装
- `MGLiveLite/Services/LiveMapper.swift`：车辆 / 消息 / 扩展字段映射与消息归类
- `MGLiveLite/Models/LiveExtras.swift`：`VehicleExtras`、`FunctionPermission`、`BluetoothKeySummary`、`RealNameSummary`、`SentinelSummary`、`MqttCredentialSummary`
- `MGLiveLite/Store/GarageStore.swift`：连接、刷新、扩展接口拉取、快照持久化、真实指令下发
- `MGLiveLite/Views/Car/VehicleStatusView.swift`：位置与隐私 / 扩展车况 / 车辆档案 / 蓝牙钥匙 / 能力与资源卡片
- `MGLiveLite/Views/Profile/AccountSheet.swift`：真实模式车辆档案摘要
- `MGLiveLite/Views/Login/LiveConnectSheet.swift`：连接真实账号面板
