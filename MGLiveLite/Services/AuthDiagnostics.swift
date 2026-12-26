import Foundation
import Combine

/// 登录链路诊断日志：记录网易易盾验证码回调与发码接口的每一步真实结果，
/// 展示在登录页「诊断日志」中（可复制 / 截图），方便无法连 Xcode 时排查。
///
/// 线程安全：`log` 可在任意线程调用；`@Published` 更新统一回到主线程。
final class AuthDiagnostics: ObservableObject {
    static let shared = AuthDiagnostics()

    @Published private(set) var lines: [String] = []

    private let limit = 200
    private let formatter: DateFormatter

    private init() {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        formatter = f
    }

    func log(_ message: String) {
        let line = "[\(formatter.string(from: Date()))] \(message)"
        if Thread.isMainThread {
            append(line)
        } else {
            DispatchQueue.main.async { [weak self] in self?.append(line) }
        }
    }

    func clear() {
        let work = { self.lines.removeAll() }
        if Thread.isMainThread { work() } else { DispatchQueue.main.async(execute: work) }
    }

    func snapshot() -> String {
        lines.joined(separator: "\n")
    }

    private func append(_ line: String) {
        lines.append(line)
        if lines.count > limit {
            lines.removeFirst(lines.count - limit)
        }
    }
}
