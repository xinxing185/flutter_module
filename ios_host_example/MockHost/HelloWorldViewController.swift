import UIKit
import CudyFlutter

final class HelloWorldViewController: UIViewController {
    var initializeFlutter: (() -> FlutterModuleHelper?)?

    private var flutterModule: FlutterModuleHelper?
    private var pendingFlutterPage: (route: String, arguments: [String: Any], requestedAt: TimeInterval)?
    private var startupDisplayLink: CADisplayLink?
    private var hasPassedDisplayFrame = false
    private let flutterLoadingIndicator = UIActivityIndicatorView(style: .medium)
    private let flutterLoadingLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let title = UILabel()
        title.text = "Hello World"
        title.font = .preferredFont(forTextStyle: .largeTitle)
        title.adjustsFontForContentSizeCategory = true
        title.textAlignment = .center
        let menu = UIStackView(arrangedSubviews: [title])
        menu.axis = .vertical
        menu.spacing = 16
        menu.translatesAutoresizingMaskIntoConstraints = false
        let entries = [
            ("Flutter Demo", "open-flutter-demo", #selector(openDemo)),
            ("Device API Test", "open-device-api-test", #selector(openDeviceApiTest)),
            ("Suggestions & Feedback", "open-feedback", #selector(openFeedback))
        ]
        for (title, identifier, action) in entries {
            let button = UIButton(type: .system)
            button.setTitle(title, for: .normal)
            button.accessibilityIdentifier = identifier
            button.addTarget(self, action: action, for: .touchUpInside)
            menu.addArrangedSubview(button)
        }
        view.addSubview(menu)

        flutterLoadingLabel.text = "Loading Flutter…"
        flutterLoadingLabel.font = .preferredFont(forTextStyle: .footnote)
        flutterLoadingLabel.adjustsFontForContentSizeCategory = true
        flutterLoadingLabel.numberOfLines = 0
        flutterLoadingLabel.isHidden = true
        flutterLoadingLabel.accessibilityIdentifier = "flutter-loading"
        let loading = UIStackView(arrangedSubviews: [flutterLoadingIndicator, flutterLoadingLabel])
        loading.alignment = .center
        loading.spacing = 8
        loading.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(loading)

        NSLayoutConstraint.activate([
            menu.centerXAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerXAnchor),
            menu.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
            menu.leadingAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            menu.trailingAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            loading.topAnchor.constraint(equalTo: menu.bottomAnchor, constant: 16),
            loading.centerXAnchor.constraint(equalTo: menu.centerXAnchor),
            loading.leadingAnchor.constraint(greaterThanOrEqualTo: menu.leadingAnchor),
            loading.trailingAnchor.constraint(lessThanOrEqualTo: menu.trailingAnchor)
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard initializeFlutter != nil, startupDisplayLink == nil else { return }

        NSLog("[MockHost][Startup] Native home did appear")
        let displayLink = CADisplayLink(target: self, selector: #selector(initializeFlutterAfterDisplayFrame(_:)))
        startupDisplayLink = displayLink
        displayLink.add(to: .main, forMode: .default)
    }

    @objc private func initializeFlutterAfterDisplayFrame(_ displayLink: CADisplayLink) {
        // CADisplayLink 在绘制前回调，先留一帧给首页或 loading 显示。
        guard hasPassedDisplayFrame else {
            hasPassedDisplayFrame = true
            return
        }

        displayLink.invalidate()
        let startedAt = ProcessInfo.processInfo.systemUptime
        NSLog("[MockHost][Startup] Flutter initialization started")
        flutterModule = initializeFlutter?()
        initializeFlutter = nil
        startupDisplayLink = nil
        let elapsed = (ProcessInfo.processInfo.systemUptime - startedAt) * 1_000
        NSLog("[MockHost][Startup] Flutter initialization %@ in %.0f ms", flutterModule == nil ? "failed" : "finished", elapsed)

        guard let pendingPage = pendingFlutterPage else { return }
        pendingFlutterPage = nil
        flutterLoadingIndicator.stopAnimating()
        flutterLoadingLabel.isHidden = true
        guard let flutterModule else { return }

        let wait = (ProcessInfo.processInfo.systemUptime - pendingPage.requestedAt) * 1_000
        NSLog("[MockHost][Startup] Opening queued Flutter route %@ after %.0f ms", pendingPage.route, wait)
        flutterModule.openFlutterPage(pendingPage.route, arguments: pendingPage.arguments)
    }

    private func openFlutterPage(_ route: String, arguments: [String: Any]) {
        if let flutterModule {
            NSLog("[MockHost][Startup] Opening Flutter route %@ with initialized engine", route)
            flutterModule.openFlutterPage(route, arguments: arguments)
            return
        }

        // 等待时保留第一次点击，避免连续点击后打开多个容器。
        guard initializeFlutter != nil, pendingFlutterPage == nil else { return }
        pendingFlutterPage = (route, arguments, ProcessInfo.processInfo.systemUptime)
        flutterLoadingLabel.isHidden = false
        flutterLoadingIndicator.startAnimating()
        hasPassedDisplayFrame = false
        NSLog("[MockHost][Startup] Queued Flutter route %@ while initializing", route)
    }

    @objc private func openDemo() {
        openDevicePage("flutterDemo", extras: ["source": "ios mock"])
    }

    @objc private func openDeviceApiTest() {
        openDevicePage("deviceApiTest", extras: ["enableNotification": true])
    }

    @objc private func openFeedback() {
        var arguments: [String: Any] = [:]
        #if DEBUG
        do {
            // 访客反馈凭证只保存在当前安装的沙盒中。
            let fileManager = FileManager.default
            let library = try fileManager.url(for: .libraryDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            var storage = library.appendingPathComponent("FeedbackTest", isDirectory: true)
            try fileManager.createDirectory(at: storage, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try storage.setResourceValues(values)
            arguments["localFeedback"] = [
                "storage": storage.path,
                "systemVersion": UIDevice.current.systemVersion
            ]
        } catch {
            NSLog("Feedback test storage setup failed: %@", error.localizedDescription)
        }
        #endif
        openFlutterPage("feedback", arguments: arguments)
    }

    private func openDevicePage(_ route: String, extras: [String: Any]) {
        var arguments = extras
        arguments["device"] = [
            "device_version": "ios-mock",
            "device_id": "ios-mock-A",
            "device_cloud_id": NSNull(),
            "device_cloud_bind_type": 0,
            "device_mac": "00:00:00:00:00:01",
            "device_name": "ios-mock-A",
            "device_host": "mock",
            "device_mode": 0,
            "device_workmode": "router",
            "device_model": "iOS Mock",
            "device_rom": "mock",
            "device_hardware": "1.0",
            "device_msg_though_by_sys": false
        ]
        openFlutterPage(route, arguments: arguments)
    }
}
