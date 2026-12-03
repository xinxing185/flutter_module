import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

typedef FeedbackReceipt = ({String id, String ticketNo, DateTime createdAt});
typedef FeedbackReply = ({String body, DateTime sentAt});
typedef FeedbackDetail = ({
  String message,
  bool processed,
  List<FeedbackReply> replies,
});

class FeedbackApi {
  FeedbackApi._(this.configuration) {
    final path = _settingsFile;
    if (path.existsSync()) {
      _server = parseServerAddress(path.readAsStringSync());
    }
  }

  static const argumentKey = 'localFeedback';
  static const maxImages = 3;
  static const maxImageBytes = 2 * 1024 * 1024;
  static final _random = Random.secure();

  final Map<String, Object?> configuration;
  String? _requestPayload;
  String? _requestId;
  Uri? _server;

  static FeedbackApi? fromArguments(Object? arguments) {
    final values = arguments is Map ? arguments[argumentKey] : null;
    if (values is! Map) return null;
    final storage = values['storage'];
    if (storage is! String || storage.isEmpty) return null;
    final systemVersion = values['systemVersion'];
    return FeedbackApi._({
      'storage': storage,
      if (systemVersion is String && systemVersion.isNotEmpty)
        'systemVersion': systemVersion,
    });
  }

  String get serverAddress => _server?.authority ?? '';

  File get _settingsFile =>
      File('${configuration['storage']}/feedback-test-server.txt');
  File get _guestHistoryFile =>
      File('${configuration['storage']}/feedback-guest-history.json');

  static Uri? parseServerAddress(String input) {
    final normalized = input.trim();
    final match = RegExp(
      r'^([0-9]{1,3}(?:\.[0-9]{1,3}){3})(?::([0-9]{1,5}))?$',
    ).firstMatch(normalized);
    if (match == null) return null;
    final parts = match[1]!.split('.').map(int.parse).toList();
    if (parts.any((part) => part > 255)) return null;
    final port = int.parse(match[2] ?? '8876');
    final private =
        parts[0] == 10 ||
        parts[0] == 192 && parts[1] == 168 ||
        parts[0] == 172 && parts[1] >= 16 && parts[1] <= 31;
    if (!private || port < 1 || port > 65535) return null;
    return Uri(scheme: 'http', host: parts.join('.'), port: port);
  }

  void saveServerAddress(String value) {
    final server = parseServerAddress(value);
    if (server == null) throw const FormatException('Invalid LAN address');
    _settingsFile.writeAsStringSync(server.authority, flush: true);
    if (_server != server) {
      _requestPayload = null;
      _requestId = null;
    }
    _server = server;
  }

  Future<FeedbackReceipt> submit(Map<String, Object?> form) async {
    final payload = jsonEncode(form);
    if (_requestPayload != payload) {
      _requestPayload = payload;
      _requestId = _newRequestId();
    }
    final result = await _post('create', {
      ...form,
      'clientRequestId': _requestId,
    });
    final receipt = _receipt(result);
    _saveGuestReceipt(receipt);
    _requestPayload = null;
    _requestId = null;
    return receipt;
  }

  Future<List<FeedbackReceipt>> list() async => _guestReceipts();

  Future<FeedbackDetail> detail(String id) async {
    final data = await _post('detail', {'id': id});
    final status = _text(data, 'status');
    final replies = data['replies'];
    if ((status != 'pending' && status != 'processed') || replies is! List) {
      throw const FormatException('Invalid feedback detail');
    }
    return (
      message: _text(data, 'message'),
      processed: status == 'processed',
      replies: replies.map((value) {
        final reply = _object(value);
        return (body: _text(reply, 'body'), sentAt: _date(reply, 'sentAt'));
      }).toList(),
    );
  }

  Future<Map<String, Object?>> _post(
    String action,
    Map<String, Object?> body,
  ) async {
    final server = _server;
    if (server == null) {
      throw const FormatException('Feedback server is not configured');
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 5)
      ..findProxy = (_) => 'DIRECT';
    try {
      Future<Map<String, Object?>> request() async {
        final uri = server.replace(path: '/user/v1/feedback/$action');
        final request = await client.postUrl(uri);
        request.followRedirects = false;
        request.headers.contentType = ContentType.json;
        // 联调后台通过同一个字段展示系统类型和版本。
        final platform = switch (Platform.operatingSystem) {
          'android' => 'Android',
          'ios' => 'iOS',
          final name => name,
        };
        final systemVersion = configuration['systemVersion'];
        request.headers.set(
          'sysvr',
          systemVersion == null ? platform : '$platform $systemVersion',
        );
        request.headers.set('vr', 'debug');
        final bytes = utf8.encode(jsonEncode(body));
        request.contentLength = bytes.length;
        request.add(bytes);
        final response = await request.close();
        final text = await utf8.decoder.bind(response).join();
        final envelope = _object(jsonDecode(text));
        if (response.statusCode != HttpStatus.ok ||
            envelope['ret'] != 0 ||
            envelope['ret'] is! int) {
          throw const FormatException('Feedback request failed');
        }
        return _object(envelope['data']);
      }

      return await request().timeout(const Duration(seconds: 15));
    } finally {
      client.close(force: true);
    }
  }

  List<FeedbackReceipt> _guestReceipts() {
    final file = _guestHistoryFile;
    if (file.existsSync()) return _readGuestReceipts(file);

    // 首次读取时合并旧版回执，兼容固定文件名和按地址分文件的格式。
    final directory = file.parent;
    if (!directory.existsSync()) return [];
    final legacyName = RegExp(
      r'^feedback-lan-history(?:-(?:\d{1,3}\.){3}\d{1,3}-\d{1,5})?\.json$',
    );
    final entries = [
      for (final entry
          in directory.listSync(followLinks: false).whereType<File>())
        if (legacyName.hasMatch(entry.uri.pathSegments.last))
          ..._readGuestReceipts(entry),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final ids = <String>{};
    final receipts = entries.where((item) => ids.add(item.id)).toList();
    if (receipts.isNotEmpty) _writeGuestReceipts(receipts);
    return receipts;
  }

  List<FeedbackReceipt> _readGuestReceipts(File file) {
    final data = jsonDecode(file.readAsStringSync());
    if (data is! List) throw const FormatException('Invalid feedback history');
    return data.map(_receipt).toList();
  }

  void _saveGuestReceipt(FeedbackReceipt receipt) {
    final entries = _guestReceipts();
    _writeGuestReceipts([
      receipt,
      ...entries.where((item) => item.id != receipt.id),
    ]);
  }

  void _writeGuestReceipts(List<FeedbackReceipt> receipts) {
    // 本机仅保存回执。通过临时文件替换，避免写入中断破坏已有历史。
    final path = _guestHistoryFile.path;
    File('$path.tmp').writeAsStringSync(
      jsonEncode([
        for (final item in receipts)
          {
            'id': item.id,
            'ticketNo': item.ticketNo,
            'createdAt': item.createdAt.toIso8601String(),
          },
      ]),
      flush: true,
    );
    File('$path.tmp').renameSync(path);
  }

  static FeedbackReceipt _receipt(Object? value) {
    final data = _object(value);
    return (
      id: _text(data, 'id'),
      ticketNo: _text(data, 'ticketNo'),
      createdAt: _date(data, 'createdAt'),
    );
  }

  static Map<String, Object?> _object(Object? value) {
    if (value is! Map<String, Object?>) {
      throw const FormatException('Invalid feedback response');
    }
    return value;
  }

  static String _text(Map<String, Object?> data, String key) {
    final value = data[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Invalid $key');
    }
    return value;
  }

  static DateTime _date(Map<String, Object?> data, String key) =>
      DateTime.parse(_text(data, key));

  static String _newRequestId() {
    final bytes = List.generate(16, (_) => _random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
