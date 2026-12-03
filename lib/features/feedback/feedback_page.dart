import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../app/app_router.dart';
import '../../core/app_navigator.dart';
import '../../core/device_page_scope.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../widget/app_page_scaffold.dart';
import 'feedback_api.dart';
import 'feedback_controller.dart';
import 'feedback_widgets.dart';

class FeedbackPage extends StatefulWidget {
  const FeedbackPage({super.key, this.api});

  final FeedbackApi? api;

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  final _controller = FeedbackController();
  final _feedbackText = TextEditingController();
  final _contactText = TextEditingController();
  late final _serverText = TextEditingController(
    text: widget.api?.serverAddress,
  );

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
    _serverText.dispose();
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
      FeedbackMediaError.tooMany => strings.feedbackAttachmentsHint,
    });
  }

  void _saveServerAddress() {
    final api = widget.api;
    if (api == null) return;
    final strings = AppLocalizations.of(context)!;
    if (FeedbackApi.parseServerAddress(_serverText.text) == null) {
      _showMessage(strings.feedbackServerInvalid);
      return;
    }
    try {
      api.saveServerAddress(_serverText.text);
      setState(() => _serverText.text = api.serverAddress);
    } on FileSystemException {
      _showMessage(strings.feedbackServerSaveFailed);
    }
  }

  Future<void> _submit() async {
    final api = widget.api;
    if (api == null) return;
    final device = DevicePageScope.maybeOf(context);
    final contextFields = {
      'model': device?.model,
      'hardwareVersion': device?.hardware,
      'firmwareVersion': device?.version,
    };
    FocusScope.of(context).unfocus();
    try {
      final receipt = await _controller.submit(
        api,
        feedback: _feedbackText.text,
        email: _contactText.text,
        device: device == null
            ? null
            : {
                for (final entry in contextFields.entries)
                  if (entry.value case final value? when value.isNotEmpty)
                    entry.key: value,
              },
      );
      if (!mounted || receipt == null) return;
      _feedbackText.clear();
      _contactText.clear();
      _showMessage(
        AppLocalizations.of(context)!.feedbackReceipt(receipt.ticketNo),
      );
    } on FeedbackAttachmentException {
      if (mounted) {
        _showMessage(AppLocalizations.of(context)!.feedbackAttachmentsHint);
      }
    } on Exception {
      if (mounted) {
        _showMessage(AppLocalizations.of(context)!.feedbackSubmitFailed);
      }
    }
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
        body: AbsorbPointer(
          absorbing: _controller.submitting,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              if (widget.api case final api?) ...[
                Text(strings.feedbackServerAddress, style: heading),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _serverText,
                        autocorrect: false,
                        enableSuggestions: false,
                        keyboardType: TextInputType.url,
                        onSubmitted: (_) => _saveServerAddress(),
                        decoration: InputDecoration(
                          hintText: strings.feedbackServerHint,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: _saveServerAddress,
                      child: Text(strings.feedbackServerSave),
                    ),
                  ],
                ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: api.serverAddress.isEmpty
                        ? null
                        : () => AppNavigator.push<void>(
                            AppRoutes.feedbackHistory,
                            arguments: {
                              FeedbackApi.argumentKey: api.configuration,
                            },
                            inheritDevice: false,
                          ),
                    child: Text(strings.feedbackHistory),
                  ),
                ),
              ] else
                Text(strings.feedbackServiceUnavailable, style: caption),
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
                keyboardType: TextInputType.emailAddress,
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
        ),
        footer: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: SizedBox(
            width: double.infinity,
            child: ListenableBuilder(
              listenable: Listenable.merge([
                _feedbackText,
                _contactText,
                _serverText,
              ]),
              builder: (context, child) => FilledButton(
                onPressed:
                    (widget.api?.serverAddress.isNotEmpty ?? false) &&
                        _serverText.text.trim() == widget.api?.serverAddress &&
                        _controller.canSubmit(
                          _feedbackText.text,
                          _contactText.text,
                        )
                    ? _submit
                    : null,
                child: Text(
                  _controller.submitting
                      ? strings.feedbackSubmitting
                      : strings.feedbackSubmit,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
