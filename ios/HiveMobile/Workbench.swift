import SwiftUI
import UIKit
import WebKit

final class ExportedFile: Identifiable {
    let url: URL
    private let directory: URL
    init(url: URL, directory: URL) { self.url = url; self.directory = directory }
    deinit { try? FileManager.default.removeItem(at: directory) }
}

struct ExportPicker: UIViewControllerRepresentable {
    let file: ExportedFile
    let end: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(end: end) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forExporting: [file.url], asCopy: true)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let end: () -> Void
        init(end: @escaping () -> Void) { self.end = end }
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { end() }
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { end() }
    }
}

struct Workbench: UIViewRepresentable {
    // 与移动工作台首次加载的theme-color一致，之后跟随网页的亮暗主题。
    static let canvas = UIColor(red: 245/255, green: 245/255, blue: 247/255, alpha: 1)
    static let hapticHandlerName = "hiveHaptic"

    static func isDarkColor(_ color: UIColor) -> Bool {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        if color.getRed(&r, green: &g, blue: &b, alpha: &a) {
            return (0.299 * r + 0.587 * g + 0.114 * b) < 0.5
        }
        var white: CGFloat = 1
        if color.getWhite(&white, alpha: &a) {
            return white < 0.5
        }
        return false
    }

    // 原生WKWebView没有Safari底部网址栏，显式锁定全面屏Dock距底高度，避免被网页端的手机浏览器媒体查询覆盖。
    static let dockLayout = """
    if (document.documentElement.classList.contains('mobile-app')) {
        const style = document.createElement('style');
        style.textContent = `
            html:root.mobile-app.mobile-app {
                --mobile-dock-bottom: max(12px, calc(env(safe-area-inset-bottom, 0px) - 14px));
                --mobile-dock-clearance: calc(76px + var(--mobile-dock-bottom));
            }
        `;
        document.head.append(style);
    }
    """
    let entry: Environment
    @Binding var status: String?
    @Binding var pageColor: UIColor?
    let webViewCreated: () -> Void
    let export: (ExportedFile) -> Void
    let reportDownloadError: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(entry: entry, status: $status, export: export, reportDownloadError: reportDownloadError)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.addUserScript(WKUserScript(
            source: MapNavigation.bridgeScript(entry: entry),
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true,
            in: .page
        ))
        configuration.userContentController.addUserScript(WKUserScript(
            source: Self.dockLayout, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: .defaultClient
        ))
        configuration.userContentController.addScriptMessageHandler(
            context.coordinator, contentWorld: .page, name: MapNavigation.handlerName
        )
        configuration.userContentController.add(
            context.coordinator, contentWorld: .page, name: Self.hapticHandlerName
        )
        configuration.websiteDataStore = WKWebsiteDataStore(forIdentifier: entry.id)
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.isOpaque = false
        view.backgroundColor = Self.canvas
        view.scrollView.backgroundColor = Self.canvas
        view.navigationDelegate = context.coordinator
        view.uiDelegate = context.coordinator
        view.allowsBackForwardNavigationGestures = true
        view.scrollView.contentInsetAdjustmentBehavior = .never
        context.coordinator.observeTheme(of: view, color: $pageColor)
        view.load(URLRequest(url: entry.address))
        webViewCreated()
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}

    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
        coordinator.close()
        view.configuration.userContentController.removeScriptMessageHandler(forName: MapNavigation.handlerName, contentWorld: .page)
        view.configuration.userContentController.removeScriptMessageHandler(forName: Self.hapticHandlerName, contentWorld: .page)
        view.navigationDelegate = nil
        view.uiDelegate = nil
        view.stopLoading()
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate, WKScriptMessageHandler, WKScriptMessageHandlerWithReply {
        private let entry: Environment
        private let status: Binding<String?>
        private let export: (ExportedFile) -> Void
        private let reportDownloadError: (String) -> Void
        private var downloads: [WKDownload: ExportedFile] = [:]
        private var valid = true

        init(entry: Environment, status: Binding<String?>, export: @escaping (ExportedFile) -> Void, reportDownloadError: @escaping (String) -> Void) {
            self.entry = entry
            self.status = status
            self.export = export
            self.reportDownloadError = reportDownloadError
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard valid,
                  message.name == Workbench.hapticHandlerName,
                  let view = message.webView, view.window != nil,
                  view.window?.windowScene?.activationState == .foregroundActive,
                  let url = view.url, MapNavigation.allows(url, entry: entry),
                  MapNavigation.isAuthorized(frame: message.frameInfo, entry: entry),
                  let style = message.body as? String else {
                return
            }
            switch style {
            case "selection":
                UISelectionFeedbackGenerator().selectionChanged()
            case "light":
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            case "medium":
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            case "warning":
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
            default:
                break
            }
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage,
            replyHandler: @escaping (Any?, String?) -> Void
        ) {
            guard valid,
                  message.name == MapNavigation.handlerName,
                  let view = message.webView, view.window != nil,
                  let url = view.url, MapNavigation.allows(url, entry: entry),
                  MapNavigation.isAuthorized(frame: message.frameInfo, entry: entry),
                  let body = message.body as? [String: Any],
                  let action = body["action"] as? String else {
                replyHandler(nil, "MAP_NAVIGATION_UNAUTHORIZED")
                return
            }
            switch action {
            case "available":
                replyHandler(MapNavigation.availableApps(), nil)
            case "open":
                guard let payload = body["payload"] as? [String: Any],
                      let url = MapNavigation.navigationURL(from: payload) else {
                    replyHandler(false, nil)
                    return
                }
                guard view.window?.windowScene?.activationState == .foregroundActive else {
                    replyHandler(false, nil)
                    return
                }
                UIApplication.shared.open(url, options: [:]) { success in
                    replyHandler(success, nil)
                }
            default:
                replyHandler(nil, "MAP_NAVIGATION_INVALID_ACTION")
            }
        }

        private weak var confirmation: UIAlertController?
        private var confirmReply: ((Bool) -> Void)?

        private func finishConfirmation(_ allowed: Bool) {
            let reply = confirmReply
            confirmReply = nil
            confirmation = nil
            reply?(allowed && valid)
        }

        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            guard valid, confirmReply == nil, MapNavigation.isAuthorized(frame: frame, entry: entry),
                  let presenter = webView.window?.rootViewController, presenter.presentedViewController == nil else {
                completionHandler(false)
                return
            }
            let alert = UIAlertController(title: entry.name, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "取消", style: .cancel) { [weak self] _ in self?.finishConfirmation(false) })
            alert.addAction(UIAlertAction(title: "确定", style: .default) { [weak self] _ in self?.finishConfirmation(true) })
            confirmReply = completionHandler
            confirmation = alert
            presenter.present(alert, animated: true)
        }

        private var themeObservation: NSKeyValueObservation?

        func observeTheme(of view: WKWebView, color: Binding<UIColor?>) {
            themeObservation = view.observe(\.themeColor, options: [.initial, .new]) { [weak self] view, _ in
                DispatchQueue.main.async { [weak self, weak view] in
                    guard self?.valid == true, let view else { return }
                    let resolved = view.themeColor
                    color.wrappedValue = resolved
                    let backdrop = resolved ?? Workbench.canvas
                    view.backgroundColor = backdrop
                    view.scrollView.backgroundColor = backdrop
                }
            }
        }

        func close() {
            themeObservation?.invalidate()
            themeObservation = nil
            valid = false
            confirmation?.dismiss(animated: false)
            finishConfirmation(false)
            for download in downloads.keys { download.cancel { _ in } }
            downloads.removeAll()
        }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            let url = action.request.url
            if action.shouldPerformDownload, url?.scheme == "blob" || url.map(Addresses.allowed) == true {
                decisionHandler(.download)
            } else if url.map(Addresses.allowed) == true {
                decisionHandler(.allow)
            } else {
                decisionHandler(.cancel)
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            if response.isForMainFrame, let http = response.response as? HTTPURLResponse, http.statusCode >= 400 {
                status.wrappedValue = "工作台返回HTTP \(http.statusCode)"
                decisionHandler(.cancel)
            } else {
                let disposition = (response.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition")
                decisionHandler(!response.canShowMIMEType || disposition?.lowercased().hasPrefix("attachment") == true ? .download : .allow)
            }
        }

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if navigationAction.targetFrame == nil, navigationAction.request.url.map(Addresses.allowed) == true {
                webView.load(navigationAction.request)
            }
            return nil
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) { status.wrappedValue = nil }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { failed(error) }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { failed(error) }
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { status.wrappedValue = "工作台页面已关闭" }

        private func failed(_ error: Error) {
            guard (error as NSError).code != NSURLErrorCancelled, status.wrappedValue == nil else { return }
            status.wrappedValue = "无法连接工作台"
        }

        func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
            download.delegate = self
        }

        func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
            download.delegate = self
        }

        func download(_ download: WKDownload, decideDestinationUsing response: URLResponse, suggestedFilename: String,
                      completionHandler: @escaping (URL?) -> Void) {
            guard valid else { completionHandler(nil); return }
            let directory = FileManager.default.temporaryDirectory.appendingPathComponent("hive-download-" + UUID().uuidString)
            let leaf = suggestedFilename.split(whereSeparator: { $0 == "/" || $0 == "\\" }).last.map(String.init) ?? ""
            let safeName = String(leaf.filter { !$0.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) }.prefix(120))
            let name = ["", ".", ".."].contains(safeName) ? "HiveOS文件" : safeName
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
                let file = ExportedFile(url: directory.appendingPathComponent(name), directory: directory)
                downloads[download] = file
                completionHandler(file.url)
            } catch {
                completionHandler(nil)
                reportDownloadError("无法暂存下载的文件")
            }
        }

        func downloadDidFinish(_ download: WKDownload) {
            if let file = downloads.removeValue(forKey: download), valid { export(file) }
        }

        func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
            downloads.removeValue(forKey: download)
            if valid { reportDownloadError("文件下载失败") }
        }
    }
}
