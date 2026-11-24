import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

enum FeedbackMediaError { readFailed, galleryUnavailable }

class FeedbackController extends ChangeNotifier {
  FeedbackController({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  static const feedbackLimit = 150;

  final ImagePicker _picker;
  List<XFile> _attachments = const [];
  int? _rating;
  bool _loadingMedia = false;
  bool _disposed = false;

  List<XFile> get attachments => _attachments;
  int? get rating => _rating;
  bool get loadingMedia => _loadingMedia;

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
      () => _picker.pickMultipleMedia(requestFullMetadata: false),
    );
  }

  Future<FeedbackMediaError?> _loadAttachments(
    Future<List<XFile>> Function() load,
  ) async {
    if (_loadingMedia || _disposed) return null;
    _loadingMedia = true;
    notifyListeners();
    try {
      final selected = await load();
      if (!_disposed && selected.isNotEmpty) {
        final paths = _attachments.map((attachment) => attachment.path).toSet();
        _attachments = List.unmodifiable([
          ..._attachments,
          ...selected.where((attachment) => paths.add(attachment.path)),
        ]);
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

  bool canSubmit(String feedback) {
    return _rating != null && feedback.trim().isNotEmpty && !_loadingMedia;
  }

  bool submit(String feedback) {
    if (!canSubmit(feedback)) return false;

    // 目前仅演示提交后的状态，由页面同步清空输入框。
    _rating = null;
    _attachments = const [];
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
