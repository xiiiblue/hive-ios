import Foundation
#if canImport(UIKit)
import UIKit
#endif
import WebKit

enum MapNavigation {
    static let handlerName = "hiveNavigation"

    static func bridgeScript(entry: Environment) -> String {
        guard let data = try? JSONEncoder().encode(entry.address.absoluteString),
              let quoted = String(data: data, encoding: .utf8) else { return "" }
        return """
        (() => {
            const root = new URL(\(quoted));
            if (self !== top || location.origin !== root.origin || !location.pathname.startsWith(root.pathname)) return;
            const call = (payload) => window.webkit.messageHandlers.\(handlerName).postMessage(payload);
            Object.defineProperty(window, 'hiveNativeNavigation', {
                configurable: false,
                writable: false,
                value: Object.freeze({
                    availableApps: async () => {
                        const apps = await call({ action: 'available' });
                        return Array.isArray(apps) ? apps : [];
                    },
                    open: async (payload) => {
                        const result = await call({ action: 'open', payload });
                        return result === true;
                    }
                })
            });
        })();
        """
    }

    static func isAuthorized(frame: WKFrameInfo, entry: Environment) -> Bool {
        guard frame.isMainFrame, let url = frame.request.url else { return false }
        let source = frame.securityOrigin
        return source.protocol.lowercased() == entry.address.scheme?.lowercased() &&
            source.host.lowercased() == entry.address.host?.lowercased() &&
            (source.port == 0 ? (source.protocol == "https" ? 443 : 80) : source.port) == normalizedPort(of: entry.address) &&
            allows(url, entry: entry)
    }

    static func allows(_ url: URL, entry: Environment) -> Bool {
        guard Addresses.allowed(url) else { return false }
        let expected = entry.address
        guard url.scheme?.lowercased() == expected.scheme?.lowercased(),
              url.host?.lowercased() == expected.host?.lowercased(),
              normalizedPort(of: url) == normalizedPort(of: expected) else { return false }
        // URL.path会去掉尾部斜杠，导致/misc也命中/m/。
        let root = expected.path(percentEncoded: true)
        return root.hasSuffix("/m/") && url.standardized.path(percentEncoded: true).hasPrefix(root)
    }

    private static func normalizedPort(of url: URL) -> Int? {
        if let port = url.port { return port }
        switch url.scheme?.lowercased() {
        case "https": return 443
        case "http": return 80
        default: return nil
        }
    }

    #if canImport(UIKit)
    @MainActor
    static func availableApps() -> [String] {
        var apps: [String] = []
        let candidates: [(String, String)] = [
            ("amap", "iosamap://"),
            ("baidu", "baidumap://"),
            ("qqmap", "qqmap://"),
            ("apple", "maps://"),
        ]
        for (id, scheme) in candidates {
            if let url = URL(string: scheme), UIApplication.shared.canOpenURL(url) {
                apps.append(id)
            }
        }
        return apps
    }
    #endif

    static func navigationURL(from payload: [String: Any]) -> URL? {
        guard let app = payload["app"] as? String,
              Set(payload.keys).isSubset(of: ["app", "gcjLat", "gcjLng", "bdLat", "bdLng", "name", "mode"]),
              payload["name"] == nil || payload["name"] is String,
              payload["mode"] == nil || payload["mode"] is String else { return nil }
        guard let gcjLat = finiteCoordinate(payload["gcjLat"], min: -90, max: 90),
              let gcjLng = finiteCoordinate(payload["gcjLng"], min: -180, max: 180),
              let bdLat = finiteCoordinate(payload["bdLat"], min: -90, max: 90),
              let bdLng = finiteCoordinate(payload["bdLng"], min: -180, max: 180) else { return nil }
        let rawName = (payload["name"] as? String) ?? "目的地"
        guard rawName.utf16.count <= 120 else { return nil }
        let cleaned = rawName
            .components(separatedBy: .newlines)
            .joined(separator: " ")
            .replacingOccurrences(of: "|", with: "｜")
            .replacingOccurrences(of: ",", with: "，")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let name = String((cleaned.isEmpty ? "目的地" : cleaned).prefix(120))
        let mode = (payload["mode"] as? String) ?? "drive"
        guard ["drive", "walk", "ride", "transit"].contains(mode) else { return nil }

        let gcj = "\(formatCoord(gcjLat)),\(formatCoord(gcjLng))"
        let bd = "\(formatCoord(bdLat)),\(formatCoord(bdLng))"
        func web(_ host: String, _ path: String, _ items: [(String, String)]) -> URL? {
            var parts = URLComponents()
            parts.scheme = "https"
            parts.host = host
            parts.path = path
            parts.queryItems = items.map { URLQueryItem(name: $0.0, value: $0.1) }
            return parts.url
        }

        switch app {
        case "web-amap":
            let travel = ["drive": "car", "transit": "bus"][mode] ?? mode
            return web("uri.amap.com", "/navigation", [
                ("to", "\(formatCoord(gcjLng)),\(formatCoord(gcjLat)),\(name)"),
                ("mode", travel), ("coordinate", "gaode"), ("callnative", "0")])
        case "web-baidu":
            let travel = ["drive": "driving", "walk": "walking", "ride": "riding"][mode] ?? mode
            return web("api.map.baidu.com", "/direction", [
                ("destination", "latlng:\(bd)|name:\(name)"), ("mode", travel),
                ("coord_type", "bd09ll"), ("output", "html"), ("src", "webapp.hive.mobile")])
        case "web-qqmap":
            let travel = ["ride": "bike", "transit": "bus"][mode] ?? mode
            return web("apis.map.qq.com", "/uri/v1/routeplan", [
                ("to", name), ("tocoord", gcj), ("type", travel), ("referer", "HiveMobile")])
        case "amap":
            let tValue: String
            switch mode {
            case "transit": tValue = "1"
            case "walk": tValue = "2"
            case "ride": tValue = "3"
            default: tValue = "0"
            }
            var parts = URLComponents()
            parts.scheme = "iosamap"
            parts.host = "path"
            parts.queryItems = [
                URLQueryItem(name: "sourceApplication", value: "HiveMobile"),
                URLQueryItem(name: "dlat", value: formatCoord(gcjLat)),
                URLQueryItem(name: "dlon", value: formatCoord(gcjLng)),
                URLQueryItem(name: "dname", value: name),
                URLQueryItem(name: "dev", value: "0"),
                URLQueryItem(name: "t", value: tValue),
            ]
            return parts.url

        case "baidu":
            let baiduMode: String
            switch mode {
            case "walk": baiduMode = "walking"
            case "ride": baiduMode = "riding"
            case "transit": baiduMode = "transit"
            default: baiduMode = "driving"
            }
            var parts = URLComponents()
            parts.scheme = "baidumap"
            parts.host = "map"
            parts.path = "/direction"
            parts.queryItems = [
                URLQueryItem(name: "destination", value: "name:\(name)|latlng:\(formatCoord(bdLat)),\(formatCoord(bdLng))"),
                URLQueryItem(name: "coord_type", value: "bd09ll"),
                URLQueryItem(name: "mode", value: baiduMode),
                URLQueryItem(name: "src", value: "ios.hive.mobile"),
            ]
            return parts.url

        case "qqmap":
            let qqType: String
            switch mode {
            case "walk": qqType = "walk"
            case "ride": qqType = "bike"
            case "transit": qqType = "bus"
            default: qqType = "drive"
            }
            var parts = URLComponents()
            parts.scheme = "qqmap"
            parts.host = "map"
            parts.path = "/routeplan"
            parts.queryItems = [
                URLQueryItem(name: "type", value: qqType),
                URLQueryItem(name: "to", value: name),
                URLQueryItem(name: "tocoord", value: "\(formatCoord(gcjLat)),\(formatCoord(gcjLng))"),
                URLQueryItem(name: "referer", value: "HiveMobile"),
            ]
            return parts.url

        case "apple":
            if mode == "ride" {
                return web("maps.apple.com", "/directions", [("destination", gcj), ("mode", "cycling")])
            }
            let dirflg: String
            switch mode {
            case "walk": dirflg = "w"
            case "transit": dirflg = "r"
            default: dirflg = "d"
            }
            var parts = URLComponents()
            parts.scheme = "https"
            parts.host = "maps.apple.com"
            parts.path = "/"
            parts.queryItems = [
                URLQueryItem(name: "daddr", value: "\(formatCoord(gcjLat)),\(formatCoord(gcjLng))"),
                URLQueryItem(name: "q", value: name),
                URLQueryItem(name: "dirflg", value: dirflg),
            ]
            return parts.url

        default:
            return nil
        }
    }

    private static func finiteCoordinate(_ raw: Any?, min: Double, max: Double) -> Double? {
        guard let number = raw as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        let value = number.doubleValue
        guard value.isFinite, value >= min, value <= max else { return nil }
        return value
    }

    private static func formatCoord(_ value: Double) -> String {
        String(format: "%.6f", locale: Locale(identifier: "en_US_POSIX"), value)
    }
}
