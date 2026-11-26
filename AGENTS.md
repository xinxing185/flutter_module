# AGENTS.md

## Context

This Flutter Module is embedded into the native Android app at `../CloudApp` (module: `module_flutter`) using `flutter_boost` v4.6.5 for hybrid Flutter-Native navigation.

## Rules

- **Navigation**: Always use `AppNavigator` (`lib/core/app_navigator.dart`) for all push/pop/replacement. Never call `Navigator` directly.
- **Routes**: Define route names in `AppRoutes` (`lib/app/app_router.dart`). Register new pages in `AppRouter._routerMap`.
- **Startup route**: `AppRoutes.root` is the empty FlutterBoost startup route. The host supplies the initial business route explicitly.
- **Native routes**: Route names starting with `native/` are automatically delegated to the native side. Use `AppNavigator.openNative()` for these.
- **Native communication**: Use `NativeBridge` (`lib/bridge/native_bridge.dart`) for Flutter↔Native MethodChannel communication.
- **Page lifecycle**: `AppRouter` sends `NativeBridge.sendRouteReady()` once when a registered route that requires notification mounts. Feature pages own their business initialization and resource cleanup.
- **Lifecycle observer**: Global lifecycle logging is handled by `AppLifecycleObserver` — do not add duplicate global observers.

## Widgets and UI Style

- 创建 Widget 前先检查 `lib/widget/`、`lib/common/` 和 Flutter 自带组件。能通过统一主题满足样式和交互要求时，直接复用原生组件。
- 对跨页面重复的页面结构和交互模式，沉淀通用布局与自定义控件，例如页面容器、表单行、按钮、开关、空态和加载态。跨功能复用的控件放在 `lib/widget/`，仅供单个页面使用的 Widget 留在所属功能目录。新增组件前先确认现有组件能否复用或扩展。
- 应用共享色值按用途命名，集中定义在 `lib/app/app_colors.dart`。`lib/app/app_theme.dart` 将颜色映射到 `ColorScheme`、文字和 Material 组件主题，由 `lib/app/my_app.dart` 加载。页面背景、标题栏、普通文本、输入框和主按钮通过 `Theme.of(context)` 读取应用主题。业务控件独有的颜色在所属功能内定义为具名常量。项目特有的共享颜色角色可通过 `ThemeExtension` 补充。接入深浅色模式时，在应用层为同一套颜色角色提供不同配色，并统一决定主题模式。
- 用户可见文案统一定义在 `lib/l10n/` 的 ARB 文件中，通过 `AppLocalizations` 读取。标题、按钮、错误提示和无障碍描述都使用资源，动态文案使用占位符。
- 跨页面共用的间距、圆角和尺寸在主题或共享组件中统一定义。组件私有的布局尺寸留在组件内部。页面优先使用控件的默认样式，确有多种设计时再提供明确的变体。
- 通用 Widget 通过参数接收显示数据和状态，通过回调上报用户操作。请求、导航和业务状态由所属页面或功能层管理。公开参数只覆盖已有使用场景，并保留控件的点击区域、语义和禁用行为。
- 新页面优先使用 `AppPageScaffold` 处理标题、返回和底部安全区。将有业务规则的异步操作和状态收敛到所属功能，页面负责展示、输入和事件转发。

## Build

- `flutter pub get` to install dependencies
- Build as part of the host Android app at `../CloudApp` — this module is not run standalone
