import Foundation

@main
struct AddressTests {
    static func main() {
        func check(_ input: String, _ expected: String?) {
            let result = try? Addresses.mobile(input).absoluteString
            precondition(result == expected, "地址校验失败：\(input) -> \(String(describing: result))")
        }
        check("10.10.51.8", "https://10.10.51.8/m/")
        check("https://example.com:443/demo", "https://example.com/demo/m/")
        for value in ["ftp://example.com", "http://user@example.com", "http://example.com:0", "http://example.com:65536", "http://example.com?a=b", "http://example.com/#abc"] {
            check(value, nil)
        }
        for value in ["http://10.10.51.8", "http://example.org:8888/base", "http://[::1]:8080"] {
            check(value, value + "/m/")
        }
        check("HTTP://10.10.51.8:80/m/", "http://10.10.51.8/m/")
        check("http://localhost:18765", "http://localhost:18765/m/")
    }
}
