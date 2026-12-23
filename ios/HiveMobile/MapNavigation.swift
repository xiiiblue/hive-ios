import Foundation
import UIKit
import WebKit

enum MapNavigation {
    static let handlerName = "hiveNavigation"

    static func bridgeScript(mobilePath: String) -> String {
        let quotedPath = (try? String(data: JSONEncoder().encode(mobilePath), encoding: .utf8)) ?? "\"/m/\""
        return """
        (() => {
            if (self !== top || !location.pathname.startsWith(\(quotedPath))) return;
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
        guard frame.isMainFrame, let url = frame.request.url, Addresses.allowed(url) else { return false }
        let expected = entry.address
        guard url.scheme?.lowercased() == expected.scheme?.lowercased(),
              url.host?.lowercased() == expected.host?.lowercased(),
              normalizedPort(of: url) == normalizedPort(of: expected) else { return false }
        return url.path.hasPrefix(expected.path)
    }

    private static func normalizedPort(of url: URL) -> Int? {
        if let port = url.port { return port }
        switch url.scheme?.lowercased() {
        case "https": return 443
        case "http": return 80
        default: return nil
        }
    }

    @MainActor
    static func availableApps() -> [String] {
        var apps: [String] = []
        let candidates: [(String, String)] = [
            ("amap", "iosamap://"),
            ("baidu", "baidumap://"),
            ("qqmap", "qqmap://"),
        ]
        for (id, scheme) in candidates {
            if let url = URL(string: scheme), UIApplication.shared.canOpenURL(url) {
                apps.append(id)
            }
        }
        apps.append("apple")
        return apps
    }

    static func navigationURL(from payload: [String: Any]) -> URL? {
        guard let app = payload["app"] as? String else { return nil }
        guard let gcjLat = finiteCoordinate(payload["gcjLat"], min: -90, max: 90),
              let gcjLng = finiteCoordinate(payload["gcjLng"], min: -180, max: 180),
              let bdLat = finiteCoordinate(payload["bdLat"], min: -90, max: 90),
              let bdLng = finiteCoordinate(payload["bdLng"], min: -180, max: 180) else { return nil }
        let rawName = (payload["name"] as? String) ?? "目的地"
        let cleaned = rawName
            .components(separatedBy: .newlines)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let name = String((cleaned.isEmpty ? "目的地" : cleaned).prefix(120))
        let mode = (payload["mode"] as? String) ?? "drive"
        guard ["drive", "walk", "ride", "transit"].contains(mode) else { return nil }

        switch app {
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
        guard let number = raw as? NSNumber else { return nil }
        let value = number.doubleValue
        guard value.isFinite, value >= min, value <= max else { return nil }
        return value
    }

    private static func formatCoord(_ value: Double) -> String {
        String(format: "%.6f", locale: Locale(identifier: "en_US_POSIX"), value)
    }
}
