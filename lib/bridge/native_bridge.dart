import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/app_navigator.dart';

typedef HostUiConfig = ({
  String localeTag,
  double? fontScale,
  bool highContrast,
  String colorMode,
});

class NativeBridge {
  NativeBridge._();

  static const MethodChannel _channel = MethodChannel(
    'com.cudy.cloud/native_bridge',
  );

  static Future<void> init() {
    _channel.setMethodCallHandler(_handleNativeCall);
    return Future<void>.value();
  }

  static Future<HostUiConfig?> getHostUiConfig() async {
    final config = await _channel.invokeMapMethod<String, Object?>(
      'getHostUiConfig',
    );
    if (config == null) return null;

    final scale = (config['fontScale'] as num?)?.toDouble();
    return (
      localeTag: config['localeTag'] as String,
      fontScale: scale != null && scale.isFinite && scale > 0 ? scale : null,
      highContrast: config['highContrast'] as bool,
      colorMode: config['colorMode'] as String,
    );
  }

  static Future<void> sendRouteReady(String route) async {
    try {
      await _channel.invokeMethod<void>('onFlutterRouteReady', {
        'route': route,
      });
    } catch (error) {
      debugPrint('sendRouteReady error: $error');
    }
  }

  static Future<dynamic> _handleNativeCall(MethodCall call) async {
    switch (call.method) {
      case 'openFlutterRoute':
        final Map<String, dynamic> args = call.arguments is Map
            ? Map<String, dynamic>.from(call.arguments as Map)
            : <String, dynamic>{};
        final route = args['route'];
        if (route is! String || route.trim().isEmpty) {
          throw PlatformException(
            code: 'INVALID_ARGUMENT',
            message: 'openFlutterRoute requires a non-empty route name.',
          );
        }
        final bool withContainer = args['withContainer'] as bool? ?? false;
        final Map<String, dynamic> params = args['params'] is Map
            ? Map<String, dynamic>.from(args['params'] as Map)
            : <String, dynamic>{};

        await AppNavigator.push<void>(
          route,
          arguments: params,
          withContainer: withContainer,
          inheritDevice: false,
        );
        return {'success': true};
      default:
        throw PlatformException(
          code: 'UNIMPLEMENTED',
          message: 'Method ${call.method} is not implemented.',
        );
    }
  }
}
