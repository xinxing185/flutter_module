import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';

import 'feedback_api.dart';

enum FeedbackMediaError { readFailed, galleryUnavailable, tooMany }

class FeedbackAttachmentException implements Exception {
  const FeedbackAttachmentException();
}

class FeedbackController extends ChangeNotifier {
  FeedbackController({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  static const feedbackLimit = 150;

  final ImagePicker _picker;
  List<XFile> _attachments = const [];
  int? _rating;
  bool _loadingMedia = false;
  bool _submitting = false;
  bool _disposed = false;

  List<XFile> get attachments => _attachments;
  int? get rating => _rating;
  bool get loadingMedia => _loadingMedia;
  bool get submitting => _submitting;

  void selectRating(int rating) {
    if (_rating == rating) return;
    _rating = rating;
    notifyListeners();
  }

  void removeAttachment(XFile attachment) {
    _attachments = List.unmodifiable(
      _attachments.where((item) => item.path != attachment.path),
    );
    notifyListeners();
  }

  Future<FeedbackMediaError?> restoreAttachments() {
    // Android 可能在相册打开期间回收进程，重进页面后尝试找回选中的媒体。
    return _loadAttachments(() async {
      final result = await _picker.retrieveLostData();
      if (result.exception case final error?) throw error;
      return result.files ?? [];
    });
  }

  Future<FeedbackMediaError?> pickAttachments() {
    return _loadAttachments(
      () => _picker.pickMultiImage(requestFullMetadata: false),
    );
  }

  Future<FeedbackMediaError?> _loadAttachments(
    Future<List<XFile>> Function() load,
  ) async {
    if (_loadingMedia || _submitting || _disposed) return null;
    _loadingMedia = true;
    notifyListeners();
    try {
      final selected = await load();
      if (!_disposed && selected.isNotEmpty) {
        final paths = _attachments.map((attachment) => attachment.path).toSet();
        final next = [
          ..._attachments,
          ...selected.where((attachment) => paths.add(attachment.path)),
        ];
        if (next.length > FeedbackApi.maxImages) {
          return FeedbackMediaError.tooMany;
        }
        _attachments = List.unmodifiable(next);
      }
      return null;
    } on PlatformException {
      return _disposed ? null : FeedbackMediaError.readFailed;
    } on MissingPluginException {
      return _disposed ? null : FeedbackMediaError.galleryUnavailable;
    } finally {
      if (!_disposed) {
        _loadingMedia = false;
        notifyListeners();
      }
    }
  }

  static bool validEmail(String input) {
    final email = input.trim();
    final local = email.split('@').first;
    return email.length <= 254 &&
        local.length <= 64 &&
        !local.startsWith('.') &&
        !local.endsWith('.') &&
        !local.contains('..') &&
        RegExp(
          r"^[a-zA-Z0-9!#$%&'*+/=?^_`{|}~.-]+@(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,63}$",
        ).hasMatch(email);
  }

  bool canSubmit(String feedback, String email) =>
      feedback.trim().isNotEmpty &&
      validEmail(email) &&
      !_loadingMedia &&
      !_submitting;

  Future<FeedbackReceipt?> submit(
    FeedbackApi api, {
    required String feedback,
    required String email,
    required Map<String, String>? device,
  }) async {
    if (!canSubmit(feedback, email)) return null;
    _submitting = true;
    notifyListeners();
    try {
      final attachments = <Map<String, String>>[];
      for (final file in _attachments) {
        final mime = lookupMimeType(file.name);
        if ((mime != 'image/png' && mime != 'image/jpeg') ||
            await file.length() > FeedbackApi.maxImageBytes) {
          throw const FeedbackAttachmentException();
        }
        final bytes = await file.readAsBytes();
        if (bytes.length > FeedbackApi.maxImageBytes) {
          throw const FeedbackAttachmentException();
        }
        attachments.add({
          'fileName': file.name,
          'contentType': mime!,
          'base64': base64Encode(bytes),
        });
      }
      final receipt = await api.submit({
        'email': email.trim(),
        'message': feedback.trim(),
        'source': device == null ? 'app' : 'device',
        if (device != null) 'device': device,
        if (_rating case final rating?) 'rating': rating,
        'attachments': attachments,
      });
      _rating = null;
      _attachments = const [];
      return receipt;
    } finally {
      if (!_disposed) {
        _submitting = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
