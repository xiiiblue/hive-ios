import Foundation

@main
struct StartupTests {
    @MainActor
    static func main() throws {
        let suite = "HiveMobileStartupTests-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let old = UUID()
        let active = Environment(id: UUID(), name: "保留", address: URL(string: "https://example.org/m/")!)
        defaults.set(try JSONEncoder().encode([active]), forKey: "environments")
        defaults.set(active.id.uuidString, forKey: "activeEnvironment")
        defaults.set([old.uuidString, active.id.uuidString], forKey: "retiredProfiles")
        var calls: [UUID] = []
        var finish: (@MainActor @Sendable (Error?) -> Void)?
        let store = Connections(defaults: defaults) { id, completion in
            calls.append(id)
            finish = completion
        }
        precondition(store.active == active && calls.isEmpty)
        store.webViewCreated()
        store.webViewCreated()
        precondition(calls == [old])
        finish?(NSError(domain: "test", code: 1))
        store.webViewCreated()
        precondition(calls == [old, old])
        finish?(nil)
        store.webViewCreated()
        precondition(calls.count == 2 && store.active == active)
        precondition(defaults.stringArray(forKey: "retiredProfiles") == [])

        // 没有任何环境时，重新启动也不能提前调用WebKit。
        defaults.removeObject(forKey: "environments")
        defaults.set([old.uuidString], forKey: "retiredProfiles")
        let empty = Connections(defaults: defaults) { _, _ in preconditionFailure("提前清理") }
        precondition(empty.active == nil)
    }
}
