import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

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
}
