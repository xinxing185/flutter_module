import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../widget/app_page_scaffold.dart';
import 'feedback_controller.dart';
import 'feedback_widgets.dart';

class FeedbackPage extends StatefulWidget {
  const FeedbackPage({super.key});

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  final _controller = FeedbackController();
  final _feedbackText = TextEditingController();
  final _contactText = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      unawaited(_restoreAttachments());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _feedbackText.dispose();
    _contactText.dispose();
    super.dispose();
  }

  Future<void> _restoreAttachments() async {
    final error = await _controller.restoreAttachments();
    _showMediaError(error);
  }

  Future<void> _pickAttachments() async {
    FocusScope.of(context).unfocus();
    final error = await _controller.pickAttachments();
    _showMediaError(error);
  }

  void _showMediaError(FeedbackMediaError? error) {
    if (!mounted || error == null) return;
    final strings = AppLocalizations.of(context)!;
    _showMessage(switch (error) {
      FeedbackMediaError.readFailed => strings.feedbackMediaReadFailed,
      FeedbackMediaError.galleryUnavailable =>
        strings.feedbackGalleryUnavailable,
    });
  }

  void _submit() {
    if (!_controller.submit(_feedbackText.text)) return;

    FocusScope.of(context).unfocus();
    _feedbackText.clear();
    _contactText.clear();
    _showMessage(AppLocalizations.of(context)!.feedbackSubmitted);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final textTheme = Theme.of(context).textTheme;
    final heading = textTheme.titleSmall;
    final caption = textTheme.bodySmall;

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => AppPageScaffold(
        title: Text(strings.feedbackTitle),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            Text(strings.feedbackRating, style: heading),
            const SizedBox(height: 10),
            FeedbackRating(
              value: _controller.rating,
              onChanged: _controller.selectRating,
            ),
            const SizedBox(height: 22),
            Text(strings.feedbackLabel, style: heading),
            const SizedBox(height: 10),
            FeedbackTextInput(
              controller: _feedbackText,
              maxLength: FeedbackController.feedbackLimit,
            ),
            const SizedBox(height: 18),
            Text(strings.feedbackAttachments, style: heading),
            const SizedBox(height: 8),
            Text(strings.feedbackAttachmentsHint, style: caption),
            const SizedBox(height: 12),
            FeedbackAttachments(
              attachments: _controller.attachments,
              loading: _controller.loadingMedia,
              onPick: _pickAttachments,
              onRemove: _controller.removeAttachment,
            ),
            const SizedBox(height: 22),
            Text(strings.feedbackContact, style: heading),
            const SizedBox(height: 10),
            TextField(
              controller: _contactText,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                hintText: strings.feedbackContactHint,
              ),
            ),
            const SizedBox(height: 12),
            Text(strings.feedbackThanks, style: caption),
          ],
        ),
        footer: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: SizedBox(
            width: double.infinity,
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _feedbackText,
              builder: (context, input, child) => FilledButton(
                onPressed: _controller.canSubmit(input.text) ? _submit : null,
                child: child,
              ),
              child: Text(strings.feedbackSubmit),
            ),
          ),
        ),
      ),
    );
  }
}
