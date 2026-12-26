# Vendor

第三方二进制依赖（仅供本地复刻学习使用，版权归原厂商所有）。

## VerifyCode.xcframework（网易易盾验证码 iOS SDK 3.8.7）

- 来源：<https://github.com/yidun/NTESVerifyCode>，tag `3.8.7`（CocoaPods `NTESVerifyCode` 同版本）
- 文件：
  - `VerifyCode.xcframework`（静态 framework，含 `ios-arm64` 真机与 `ios-arm64_x86_64-simulator` 模拟器切片）
  - `NTESVerifyCodeResources.bundle`（验证码 H5 资源包，需随 App 拷贝进 Bundle）
- 接入：`project.yml` 里作为 target 依赖（`embed: false`，静态链接）并追加
  `OTHER_LDFLAGS: -ObjC`、`WebKit` / `JavaScriptCore` / `SystemConfiguration` 系统框架。
- 用途：复刻版内置易盾图形验证，取 `NECaptchaValidate` 后直连原版发码接口
  `uais/1.1/graphicVerificationV2`（captchaId `b4800c43901c4113856a95938560ae0a`，10s 超时，与原版 `MGSafetyAuth` 一致）。
