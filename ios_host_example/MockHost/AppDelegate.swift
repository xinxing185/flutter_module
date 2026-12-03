import UIKit
import CudyFlutter

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        NSLog("[MockHost][Startup] AppDelegate didFinishLaunching")
        let home = HelloWorldViewController()
        let navigation = UINavigationController(rootViewController: home)
        navigation.setNavigationBarHidden(true, animated: false)
        home.initializeFlutter = { [weak application, weak navigation] in
            guard let application, let navigation else { return nil }
            return FlutterModuleHelper(
                application: application,
                navigation: navigation,
                readHostUiConfig: { [weak navigation] in
                    let traits = navigation?.visibleViewController?.traitCollection ?? navigation?.traitCollection
                    return HostUiConfig(
                        localeTag: Locale.preferredLanguages.first ?? "en",
                        // Flutter 按系统 Dynamic Type 缩放，MockHost 没有独立字号设置。
                        fontScale: nil,
                        highContrast: traits?.accessibilityContrast == .high,
                        colorMode: traits?.userInterfaceStyle == .dark ? "dark" : "light"
                    )
                },
                openHostRoute: AppRouter.open
            )
        }
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = navigation
        self.window = window
        window.makeKeyAndVisible()
        return true
    }
}
