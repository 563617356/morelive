# 真实网关协议说明（脱敏）

本文记录复刻版 Live 模式使用的 `mp.ebanma.com` 网关协议，来自对原版 MG Live 2.3.1 的抓包实测。
文中不含任何 token、密钥、账号、VIN、车牌等个人数据；Token 需由用户自己在运行时粘贴，仅保存在本机。

## 1. 网关与调用格式

- Base：`https://mp.ebanma.com/app-mp/`
- GET：`/app-mp/<path>?data=<urlencoded JSON>`
- POST：`/app-mp/<path>`，`Content-Type: application/x-www-form-urlencoded`，body 为 `data=<urlencoded JSON>`
- `data` 为 JSON 字符串（原包是带缩进与空格的 pretty JSON），固定包含 `appId: "MG"`、`timestamp`（毫秒字符串）、`token`
- 按接口附加：`vin`、`userId`、`brandCode: "2"`、`nonce`、`pageNo`、`pageSize`、`msgCat` 等
- 请求头：`token`、`userid`、`brandCode: 2`、`timestamp`，以及 `appId: MG`、`app-type: mgapp`、`versionCode: 2.2.9`、`channelID: MG`、`os: iOS`、`osVersion`、`Model`、`Accept-Language: zh-cn`、`X-client-id: App`、`Uuid`、`User-Agent`
- **`sign` 头非强制**：实测去掉 `sign` 与 `nonce` 后只读接口仍返回 200 与正常数据
- 业务错误：`{"err_resp": {"code": "...", "msg": "...", "desc": "..."}}`

| err_resp.code | 含义 | 处理 |
|---|---|---|
| `14101` | 登录态失效 | `LiveError.sessionExpired`，提示重新抓取 token |
| `14751` | 你无权使用车辆，请咨询车主或联系客服 | 原样显示在 HUD / 同步失败条（授权用户常见） |
| `500` | 后台出错，休息一下 | 多为参数缺失或服务端异常（如 `queryMsgV3` 不带 `msgCat`） |

## 2. 复刻版用到的接口

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | `user/2.0/findSimpleBoundVehicleList` | 已绑车辆：`data.list[*]` 含 `vin`、`model_name`、`vehicle_no`、`relation` |
| GET | `user/2.0/findBoundVehicleInfo` | 车型全名 `series_name`、车牌 `vehicle_no`、`relation`（1 车主 / 2 授权用户）、客服电话 |
| GET | `vp/1.2/getVehicleStatus` | 全量车况：`vehicle_value`（67 项数值）+ `vehicle_state`（48 项布尔）+ `vehicle_position` + `vehicle_alerts` + `update_time` |
| GET | `vp/1.2/requestVehicleStatus` | 请求车端刷新（返回 `data:null`，稍后重新拉取 `getVehicleStatus`） |
| GET | `msg/1.0/queryAllMsgV2` | 消息分类概览：`data[*]` 为 `{msgCat, latestMessage, totalCount}` |
| GET | `msg/1.1/queryMsgV3` | 某分类消息列表，**必须带 `msgCat`**（缺省返回 500）：`data[*]` 含 `msgCat / topicCode / msgTitle / msgContent / parameter / sendTime` |

### 车控指令（Live 模式 `GarageStore.send` 映射）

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

- 哨兵模式：`vp/1.0/getSentinelStatus` 对授权账号返回 `14751`，控制路径未验证；
- 充电控制：`charge/1.0/chargeControl` 参数未抓包验证；
- 充电上限：`charge/1.0/chargeSetting` 参数未验证；
- 已读同步：`msg/1.0/updateReadV2` 参数（`userId` + `brandCode` + `msgCat` 组合返回 500）未确认，已读仅记在本机。

## 3. `getVehicleStatus` 字段 → 界面字段映射

`vehicle_value`（数值，部分为千分比 / 0.01 单位）：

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
| `vehicle_alarm_status`、`battery_lattice_number` 等 | 告警位、电池串数等 | 暂未展示，保留在原始响应里 |

`vehicle_state`（布尔）：`lock` → `isLocked`；`door / driver_door / passenger_door / rear_left_door / rear_right_door` → `doorsClosed`；`window / driver_window / passenger_window / rear_left_window / rear_right_window / sunroof` → `windowsClosed`；`boot` → `trunkClosed`；`bonnet` → `frunkClosed / hoodClosed`；`can_bus`、`vehicle_battery_connected` → `isOnline`；`charge` → `isCharging`；`climate`、`air_clean` → `acOn / airClean`。

接口未提供、复刻版不编造的字段：保养剩余里程 / 天数、SOH、制动液、哨兵状态、充电上限。真实模式下这些位置显示「真实接口未提供 / 未接入」。

## 4. 消息字段 → 界面字段映射

| 接口字段 | 说明 | 映射 |
|---|---|---|
| `msgTitle` | 标题 | `VehicleMessage.title` |
| `msgContent` | 正文 | `VehicleMessage.body` |
| `sendTime` | `yyyy-MM-dd HH:mm:ss`（Asia/Shanghai） | `VehicleMessage.date`（解析失败回退 `parameter.push_time` 毫秒） |
| `topicCode` | 主题码，如 `SaicMALinkflow`（运营 / 系统通知） | 归类到 `MessageKind.system`，其余按标题 / 正文关键词归类 |
| `msgCat` | 分类；`1` 为系统 / 运营类（实测该分类为唯一有数据的分类） | 用于 `queryMsgV3` 分类拉取 |

消息接口不返回已读状态，真实模式下所有拉取到的消息按未读展示，「全部已读」只在本机生效。

## 5. 复刻版代码位置

- `MGLiveLite/Services/LiveConfig.swift`：配置模型（token / userId / vin / baseURL）与脱敏展示
- `MGLiveLite/Services/LiveAPIClient.swift`：请求构造、错误解析、各接口封装
- `MGLiveLite/Services/LiveMapper.swift`：车辆 / 消息字段映射与消息归类
- `MGLiveLite/Store/GarageStore.swift`：连接、刷新、快照持久化、真实指令下发
- `MGLiveLite/Views/Login/LiveConnectSheet.swift`：连接真实账号面板
