import Combine
import UIKit

@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        application.shortcutItems = [
            UIApplicationShortcutItem(
                type: EnvironmentShortcutScene.switchType,
                localizedTitle: "切换环境",
                localizedSubtitle: nil,
                icon: UIApplicationShortcutIcon(systemImageName: "arrow.left.arrow.right"),
                userInfo: nil
            )
        ]
        return true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting session: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        if session.role == .windowApplication {
            configuration.delegateClass = EnvironmentShortcutScene.self
        }
        return configuration
    }
}

@MainActor
final class EnvironmentShortcutScene: NSObject, UIWindowSceneDelegate, ObservableObject {
    static let switchType = "io.github.xiiiblue.hivemobile.switch-environment"
    @Published var switchRequested = false

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        switchRequested = options.shortcutItem?.type == Self.switchType
    }

    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        let handled = shortcutItem.type == Self.switchType
        if handled { switchRequested = true }
        completionHandler(handled)
    }
}
