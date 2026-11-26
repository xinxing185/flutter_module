import 'dart:convert';

import 'package:flutter/services.dart';
import '../core/device_page_params.dart';

class DeviceRequestTarget {
  const DeviceRequestTarget({
    this.deviceId,
    this.cloudId,
    this.deviceMode,
    this.messageBySystem,
  });

  factory DeviceRequestTarget.fromPageParams(DevicePageParams device) {
    return DeviceRequestTarget(
      deviceId: device.deviceId,
      cloudId: device.cloudId,
      deviceMode: device.deviceMode,
      messageBySystem: device.messageBySystem,
    );
  }

  final String? deviceId;
  final String? cloudId;
  final int? deviceMode;
  final bool? messageBySystem;

  Map<String, Object?> toMap() => {
    if (deviceId != null) 'device_id': deviceId,
    if (cloudId != null) 'device_cloud_id': cloudId,
    if (deviceMode != null) 'device_mode': deviceMode,
    if (messageBySystem != null) 'device_msg_though_by_sys': messageBySystem,
  };
}

class NetworkBridge {
  NetworkBridge._();

  static const _channel = MethodChannel('com.cudy.cloud/network');

  static Future<Object?> deviceRequest({
    required DeviceRequestTarget device,
    required String method,
    List<Object?>? params,
  }) {
    return _request('deviceRequest', {
      'device': device.toMap(),
      'method': method,
      if (params != null) 'params': params,
    });
  }

  static Future<Object?> cloudRequest({required String path, Object? body}) {
    return _request('cloudRequest', {
      'path': path,
      if (body != null) 'body': body,
    });
  }

  static Future<Object?> _request(
    String method,
    Map<String, Object?> args,
  ) async {
    final json = await _channel.invokeMethod<String>(method, args);
    if (json == null) throw const FormatException('Missing network response');
    return jsonDecode(json);
  }
}
