import Foundation
import CommonCrypto
import Security

/// 原版 MG Live 2.3.1 登录链路用到的加解密 / 签名工具。
///
/// 逆向自原版 `MGProject_PD` 2.3.1（已解密 IPA）：
/// - 手机号：`+[RMHelper encryptText:error:]` → `URLEncode(base64(IV ‖ AES-128-CBC/PKCS7(明文)))`，
///   密钥为原包常量 `RMR3mP1qR7xL2nVz`，IV 为 16 字节随机数，结果再做一次 URL 编码
///   （`+` `/` `=` → `%2B` `%2F` `%3D`）。
/// - 请求签名：`base64url_nopad(HMAC-SHA256(key: "7348a8950be64ed280e88ce9",
///   msg: sorted(["/app-mp/<path>", timestamp, dataJSON, "mgapp"]).joined()))`。
/// - 以上实现已用抓包 #48（`graphicVerificationV2`）逐字节验证：用密钥解出 `tc34…` 密文得到明文手机号，
///   签名头 `Sign` 与本地重算结果一致。
enum MGLoginCrypto {

    /// `RMHelper.encryptText:error:` 的 AES-128 密钥（原包常量，长度必须为 16 字节）
    static let phoneKey = "RMR3mP1qR7xL2nVz"
    /// 签名头 `Sign` 的 HMAC-SHA256 密钥（`app-type: mgapp`）
    static let signKey = "7348a8950be64ed280e88ce9"

    // MARK: 手机号加密

    /// 加密手机号，得到 `graphicVerificationV2` 的 `mobilePhone` 字段值。
    /// - Returns: `URLEncode(base64(随机 IV(16B) ‖ AES-128-CBC/PKCS7(手机号 UTF-8)))`
    static func encryptPhone(_ phone: String) throws -> String {
        guard let plain = phone.data(using: .utf8), !plain.isEmpty else {
            throw AuthError.invalidPhone
        }
        guard let key = phoneKey.data(using: .utf8), key.count == kCCKeySizeAES128 else {
            throw AuthError.sendCodeFailed
        }

        var iv = [UInt8](repeating: 0, count: kCCBlockSizeAES128)
        guard SecRandomCopyBytes(kSecRandomDefault, iv.count, &iv) == errSecSuccess else {
            throw AuthError.sendCodeFailed
        }

        var out = [UInt8](repeating: 0, count: plain.count + kCCBlockSizeAES128)
        var moved = 0
        let status: CCCryptorStatus = key.withUnsafeBytes { keyPtr in
            iv.withUnsafeBytes { ivPtr in
                plain.withUnsafeBytes { dataPtr in
                    out.withUnsafeMutableBytes { outPtr in
                        CCCrypt(
                            CCOperation(kCCEncrypt),
                            CCAlgorithm(kCCAlgorithmAES),
                            CCOptions(kCCOptionPKCS7Padding),
                            keyPtr.baseAddress, key.count,
                            ivPtr.baseAddress,
                            dataPtr.baseAddress, plain.count,
                            outPtr.baseAddress, outPtr.count,
                            &moved
                        )
                    }
                }
            }
        }
        guard status == CCCryptorStatus(kCCSuccess), moved > 0 else {
            throw AuthError.sendCodeFailed
        }

        let payload = Data(iv) + Data(out.prefix(moved))
        return percentEncode(payload.base64EncodedString())
    }

    // MARK: 请求签名

    /// 计算请求头 `Sign`。
    /// - Parameters:
    ///   - path: 带 `/app-mp/` 前缀的接口路径，例如 `/app-mp/uais/1.1/graphicVerificationV2`
    ///   - timestamp: 毫秒时间戳字符串（与 `Timestamp` 头一致）
    ///   - json: 表单 `data` 参数的原始 JSON 字符串（未 URL 编码）
    static func sign(path: String, timestamp: String, json: String, appType: String = "mgapp") -> String {
        let message = [path, timestamp, json, appType].sorted().joined()
        let mac = hmacSHA256(key: signKey, message: message)
        return mac.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func hmacSHA256(key: String, message: String) -> Data {
        let keyData = Data(key.utf8)
        let msgData = Data(message.utf8)
        var digest = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        keyData.withUnsafeBytes { keyPtr in
            msgData.withUnsafeBytes { msgPtr in
                CCHmac(
                    CCHmacAlgorithm(kCCHmacAlgSHA256),
                    keyPtr.baseAddress, keyData.count,
                    msgPtr.baseAddress, msgData.count,
                    &digest
                )
            }
        }
        return Data(digest)
    }

    // MARK: 编码

    /// 与原版 `-[NSString URLEncodedString]` 一致：仅保留 RFC 3986 unreserved 字符，其余全部百分号编码。
    static func percentEncode(_ string: String) -> String {
        var allowed = CharacterSet()
        allowed.insert(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return string.addingPercentEncoding(withAllowedCharacters: allowed) ?? string
    }
}
