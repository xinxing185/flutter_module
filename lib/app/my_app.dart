import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_boost/flutter_boost.dart';

import '../bridge/native_bridge.dart';
import '../core/app_lifecycle_observer.dart';
import '../l10n/generated/app_localizations.dart';
import 'app_router.dart';
import 'app_theme.dart';

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AppLifecycleObserver _observer;
  HostUiConfig? _hostConfig;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _observer = AppLifecycleObserver(onVisible: _refreshHostConfig);
    PageVisibilityBinding.instance.addGlobalObserver(_observer);
    unawaited(_refreshHostConfig());
  }

  @override
  void dispose() {
    PageVisibilityBinding.instance.removeGlobalObserver(_observer);
    super.dispose();
  }

  Future<void> _refreshHostConfig() async {
    final requestId = ++_requestId;
    try {
      final config = await NativeBridge.getHostUiConfig();
      // 容器切换和回前台可能连续触发，只接受最后一次读取结果。
      if (mounted && requestId == _requestId && config != _hostConfig) {
        setState(() => _hostConfig = config);
      }
    } on MissingPluginException {
      // 兼容未接入配置协议的宿主，使用 Flutter 平台默认值。
    } on PlatformException catch (error) {
      debugPrint('getHostUiConfig failed: ${error.code}');
    }
  }

  Locale? _hostLocale(String? tag) {
    if (tag == null || tag.isEmpty || tag == 'und') return null;
    final parts = tag.split('-');
    final subtags = parts.skip(1);
    final script = subtags
        .where((part) => RegExp(r'^[A-Za-z]{4}$').hasMatch(part))
        .firstOrNull;
    final region = subtags
        .where((part) => RegExp(r'^([A-Za-z]{2}|[0-9]{3})$').hasMatch(part))
        .firstOrNull;
    return Locale.fromSubtags(
      languageCode: parts.first,
      scriptCode: script,
      countryCode: region,
    );
  }

  Widget _appBuilder(Widget home) {
    final config = _hostConfig;
    final hostHighContrast = config?.highContrast;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: hostHighContrast == true
          ? AppTheme.highContrastLight
          : AppTheme.light,
      highContrastTheme: hostHighContrast == false
          ? AppTheme.light
          : AppTheme.highContrastLight,
      locale: _hostLocale(config?.localeTag),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      // TODO(theme): 当前暂不支持暗黑模式，后续接入 darkTheme 时再处理 colorMode == 'dark'。
      themeMode: config?.colorMode == 'light'
          ? ThemeMode.light
          : ThemeMode.system,
      builder: (context, _) {
        final media = MediaQuery.of(context);
        final scale = config?.fontScale;
        return MediaQuery(
          data: media.copyWith(
            textScaler: scale == null
                ? media.textScaler
                : TextScaler.linear(scale),
            highContrast: hostHighContrast ?? media.highContrast,
          ),
          child: home,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return FlutterBoostApp(
      AppRouter.routeFactory,
      appBuilder: _appBuilder,
      initialRoute: AppRoutes.root,
    );
  }
}
