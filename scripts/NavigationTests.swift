import Foundation

@main
struct NavigationTests {
    static func main() throws {
        let entry = Environment(id: UUID(), name: "示例", address: try Addresses.mobile("https://work.example/site"))
        for path in ["https://work.example/site/m/", "https://work.example:443/site/m/panels/example"] {
            precondition(MapNavigation.allows(URL(string: path)!, entry: entry))
        }
        for path in ["https://other.example/site/m/", "https://work.example:8080/site/m/",
                     "https://work.example/site/mobile", "https://work.example/site/m/../admin",
                     "https://work.example/m/", "https://user@work.example/site/m/"] {
            precondition(!MapNavigation.allows(URL(string: path)!, entry: entry))
        }
        let payload: [String: Any] = ["gcjLat": 36.6, "gcjLng": 117.1, "bdLat": 36.61, "bdLng": 117.11,
                                      "name": "东门&mode=walk|西门", "mode": "ride", "app": "amap"]
        func route(_ key: String, _ value: Any) -> URL? {
            var copy = payload
            copy[key] = value
            return MapNavigation.navigationURL(from: copy)
        }
        for invalid in [true, "36", 91, Double.nan, Double.infinity, NSNull()] as [Any] {
            precondition(route("gcjLat", invalid) == nil)
        }
        precondition(route("app", "browser") == nil && route("mode", "other") == nil)
        precondition(route("url", "https://example.org/") == nil)
        for (app, scheme, host) in [("amap", "iosamap", "path"), ("baidu", "baidumap", "map"),
                                    ("qqmap", "qqmap", "map"), ("apple", "https", "maps.apple.com"),
                                    ("web-amap", "https", "uri.amap.com"), ("web-baidu", "https", "api.map.baidu.com"),
                                    ("web-qqmap", "https", "apis.map.qq.com")] {
            let url = route("app", app)!
            precondition(url.scheme == scheme && url.host == host)
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
            precondition(!items.contains { $0.name == "mode" && $0.value == "walk" })
            if app == "apple" { precondition(items.contains { $0.name == "mode" && $0.value == "cycling" }) }
        }
    }
}
