import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_boost/flutter_boost.dart';

import '../bridge/native_bridge.dart';
import '../common/pages/unknown_route_page.dart';
import '../core/app_navigator.dart';
import '../core/device_page_params.dart';
import '../core/device_page_scope.dart';
import '../features/feedback/feedback_page.dart';
import '../features/feedback/feedback_api.dart';
import '../features/feedback/feedback_history_page.dart';
import '../features/demo/flutter_demo_page.dart';
import '../features/demo/device_api_test_page.dart';

class AppRoutes {
  static const String root = '/';
  static const String unknown = 'unknown';
  static const String feedback = 'feedback';
  static const String feedbackHistory = 'feedbackHistory';
  static const String flutterDemo = 'flutterDemo';
  static const String deviceApiTest = 'deviceApiTest';
}

class NativeRoutes {
  static const String test = 'native/test';
  static const String deviceDetail = 'native/deviceDetail';
}

class AppRouter {
  AppRouter._();

  static final Map<String, FlutterBoostRouteFactory> _routerMap = {
    AppRoutes.root: (settings, isContainerPage, uniqueId) {
      // FlutterBoost 启动时需要一个容器，业务路由由宿主打开。
      return _materialRoute(settings, (_) => const SizedBox.shrink());
    },
    AppRoutes.unknown: (settings, isContainerPage, uniqueId) {
      return _materialRoute(
        settings,
        (_) => UnknownRoutePage(routeName: settings.name ?? ''),
      );
    },
    AppRoutes.feedback: (settings, isContainerPage, uniqueId) {
      return _materialRoute(
        settings,
        (_) => FeedbackPage(
          api: kDebugMode
              ? FeedbackApi.fromArguments(settings.arguments)
              : null,
        ),
        readyRoute: AppRoutes.feedback,
      );
    },
    AppRoutes.feedbackHistory: (settings, isContainerPage, uniqueId) {
      final api = kDebugMode
          ? FeedbackApi.fromArguments(settings.arguments)
          : null;
      if (api == null) {
        return _materialRoute(
          settings,
          (_) => const UnknownRoutePage(routeName: AppRoutes.feedbackHistory),
        );
      }
      return _materialRoute(settings, (_) => FeedbackHistoryPage(api: api));
    },
    AppRoutes.flutterDemo: (settings, isContainerPage, uniqueId) {
      final Map<String, dynamic> params = _argumentsAsMap(settings.arguments);
      return _materialRoute(
        settings,
        (_) => FlutterDemoPage(source: params['source'] as String? ?? 'native'),
        readyRoute: AppRoutes.flutterDemo,
      );
    },
    AppRoutes.deviceApiTest: (settings, isContainerPage, uniqueId) {
      return _materialRoute(
        settings,
        (_) => const DeviceApiTestPage(),
        readyRoute: AppRoutes.deviceApiTest,
      );
    },
  };

  static Route<dynamic>? routeFactory(
    RouteSettings settings,
    bool isContainerPage,
    String? uniqueId,
  ) {
    final FlutterBoostRouteFactory? routeFactory = _routerMap[settings.name];
    if (routeFactory == null) {
      if (AppNavigator.isNativeRoute(settings.name)) {
        return null;
      }

      return _routerMap[AppRoutes.unknown]!(
        settings,
        isContainerPage,
        uniqueId,
      );
    }
    return routeFactory(settings, isContainerPage, uniqueId);
  }

  static Map<String, dynamic> _argumentsAsMap(Object? arguments) {
    return arguments is Map
        ? Map<String, dynamic>.from(arguments)
        : <String, dynamic>{};
  }

  static MaterialPageRoute<dynamic> _materialRoute(
    RouteSettings settings,
    WidgetBuilder builder, {
    String? readyRoute,
  }) {
    final device = DevicePageParams.fromRouteArguments(settings.arguments);
    return MaterialPageRoute<dynamic>(
      settings: settings,
      builder: (context) {
        Widget page = Builder(builder: builder);
        if (readyRoute != null) {
          page = _RouteReady(routeName: readyRoute, child: page);
        }
        if (device != null) {
          page = DevicePageScope(device: device, child: page);
        }
        return page;
      },
    );
  }
}

class _RouteReady extends StatefulWidget {
  const _RouteReady({required this.routeName, required this.child});

  final String routeName;
  final Widget child;

  @override
  State<_RouteReady> createState() => _RouteReadyState();
}

class _RouteReadyState extends State<_RouteReady> {
  @override
  void initState() {
    super.initState();
    // 只在当前路由实例首次挂载时通知宿主。
    unawaited(NativeBridge.sendRouteReady(widget.routeName));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
