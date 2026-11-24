import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';

import '../../l10n/generated/app_localizations.dart';

class FeedbackTextInput extends StatelessWidget {
  const FeedbackTextInput({
    super.key,
    required this.controller,
    required this.maxLength,
  });

  final TextEditingController controller;
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final caption = theme.textTheme.bodySmall;
    final counterHeight = MediaQuery.textScalerOf(
      context,
    ).scale(caption?.fontSize ?? 12);
    return Stack(
      children: [
        TextField(
          controller: controller,
          style: TextStyle(color: theme.colorScheme.onSurface),
          minLines: 5,
          maxLines: 5,
          maxLength: maxLength,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
          decoration: InputDecoration(
            hintText: strings.feedbackHint,
            counterText: '',
            contentPadding: EdgeInsets.fromLTRB(14, 14, 14, counterHeight + 20),
          ),
        ),
        PositionedDirectional(
          end: 12,
          bottom: 12,
          child: IgnorePointer(
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, input, _) {
                final remaining = (maxLength - input.text.characters.length)
                    .clamp(0, maxLength);
                return Text(
                  '$remaining/$maxLength',
                  style: caption?.copyWith(
                    color: theme.inputDecorationTheme.hintStyle?.color,
                  ),
                  semanticsLabel: strings.feedbackRemaining(remaining),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class FeedbackRating extends StatelessWidget {
  const FeedbackRating({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final int? value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final highContrast = MediaQuery.highContrastOf(context);
    final controlBorder = _controlBorder(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var score = 1; score <= 5; score++)
          Semantics(
            selected: value == score,
            child: OutlinedButton(
              onPressed: () => onChanged(score),
              style: OutlinedButton.styleFrom(
                backgroundColor: value == score
                    ? colors.primaryContainer
                    : colors.surfaceContainerLow,
                foregroundColor: value == score && !highContrast
                    ? colors.primary
                    : colors.onSurfaceVariant,
                side: value == score
                    ? BorderSide(color: colors.primary)
                    : controlBorder,
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text('$score'),
            ),
          ),
      ],
    );
  }
}

class FeedbackAttachments extends StatelessWidget {
  const FeedbackAttachments({
    super.key,
    required this.attachments,
    required this.loading,
    required this.onPick,
    required this.onRemove,
  });

  static const _size = 90.0;
  // 给删除按钮预留外沿，确保超出缩略图的区域也可以点击。
  static const _inset = EdgeInsets.only(top: 6, right: 6);
  static const _borderRadius = BorderRadius.all(Radius.circular(12));

  final List<XFile> attachments;
  final bool loading;
  final VoidCallback onPick;
  final ValueChanged<XFile> onRemove;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        Padding(
          padding: _inset,
          child: SizedBox.square(
            dimension: _size,
            child: IconButton(
              tooltip: strings.feedbackPickMedia,
              onPressed: loading ? null : onPick,
              style: IconButton.styleFrom(
                backgroundColor: colors.surfaceContainerLow,
                disabledBackgroundColor: colors.surfaceContainerLow,
                foregroundColor: colors.onSurfaceVariant,
                side: _controlBorder(context),
                shape: const RoundedRectangleBorder(
                  borderRadius: _borderRadius,
                ),
              ),
              icon: loading
                  ? SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.primary,
                      ),
                    )
                  : const Icon(Icons.add),
            ),
          ),
        ),
        for (final attachment in attachments)
          _attachmentTile(attachment, strings, colors),
      ],
    );
  }

  Widget _attachmentTile(
    XFile attachment,
    AppLocalizations strings,
    ColorScheme colors,
  ) {
    final type = attachment.mimeType ?? lookupMimeType(attachment.name);
    final isVideo = type?.startsWith('video/') ?? false;
    return SizedBox.square(
      key: ValueKey(attachment.path),
      dimension: _size + _inset.top,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: _inset,
            child: ClipRRect(
              borderRadius: _borderRadius,
              child: ColoredBox(
                color: colors.surfaceContainerLow,
                child: isVideo
                    ? Center(
                        child: Icon(
                          Icons.videocam_outlined,
                          color: colors.onSurfaceVariant,
                          semanticLabel: attachment.name,
                        ),
                      )
                    : Image.file(
                        File(attachment.path),
                        fit: BoxFit.cover,
                        cacheWidth: 256,
                        semanticLabel: attachment.name,
                        errorBuilder: (_, _, _) => Center(
                          child: Icon(
                            Icons.broken_image_outlined,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topRight,
            child: IconButton(
              alignment: Alignment.topRight,
              padding: EdgeInsets.zero,
              tooltip: strings.feedbackRemoveMedia(attachment.name),
              onPressed: () => onRemove(attachment),
              icon: const CircleAvatar(
                radius: 11,
                backgroundColor: Colors.black54,
                child: Icon(Icons.close, size: 15, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

BorderSide _controlBorder(BuildContext context) {
  return MediaQuery.highContrastOf(context)
      ? BorderSide(color: Theme.of(context).colorScheme.onSurface)
      : BorderSide.none;
}
