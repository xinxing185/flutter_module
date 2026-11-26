import 'package:flutter/material.dart';
import 'package:flutter_boost/flutter_boost.dart';

/// 全局页面生命周期监听。
class AppLifecycleObserver with GlobalPageVisibilityObserver {
  AppLifecycleObserver({required this.onVisible});

  final VoidCallback onVisible;

  @override
  void onBackground(Route route) {
    super.onBackground(route);
    debugPrint('AppLifecycleObserver - ${route.settings.name} - onBackground');
  }

  @override
  void onForeground(Route route) {
    super.onForeground(route);
    onVisible();
    debugPrint('AppLifecycleObserver - ${route.settings.name} - onForeground');
  }

  @override
  void onPagePush(Route route) {
    super.onPagePush(route);
    debugPrint('AppLifecycleObserver - ${route.settings.name} - onPagePush');
  }

  @override
  void onPagePop(Route route) {
    super.onPagePop(route);
    debugPrint('AppLifecycleObserver - ${route.settings.name} - onPagePop');
  }

  @override
  void onPageHide(Route route) {
    super.onPageHide(route);
    debugPrint('AppLifecycleObserver - ${route.settings.name} - onPageHide');
  }

  @override
  void onPageShow(Route route) {
    super.onPageShow(route);
    onVisible();
    debugPrint('AppLifecycleObserver - ${route.settings.name} - onPageShow');
  }
}
