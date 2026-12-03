import 'dart:async';

import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../widget/app_page_scaffold.dart';
import 'feedback_api.dart';

class FeedbackHistoryPage extends StatefulWidget {
  const FeedbackHistoryPage({super.key, required this.api});

  final FeedbackApi api;

  @override
  State<FeedbackHistoryPage> createState() => _FeedbackHistoryPageState();
}

class _FeedbackHistoryPageState extends State<FeedbackHistoryPage> {
  late Future<List<FeedbackReceipt>> _history = widget.api.list();
  late final AppLifecycleListener _lifecycle;
  int _refreshVersion = 0;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (ModalRoute.of(context)?.isCurrent == true) {
          unawaited(_refresh());
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final request = widget.api.list();
    // 保留已展开的条目，并重新读取详情以获取处理状态和回复。
    setState(() {
      _history = request;
      _refreshVersion++;
    });
    try {
      await request;
    } on Exception {
      // 列表的 FutureBuilder 展示失败并提供重试。
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    return AppPageScaffold(
      title: Text(strings.feedbackHistory),
      body: FutureBuilder(
        future: _history,
        builder: (context, snapshot) {
          if (!snapshot.hasData &&
              snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: _refresh,
                child: Text(strings.feedbackLoadFailed),
              ),
            );
          }
          final receipts = snapshot.data ?? [];
          if (receipts.isEmpty) {
            return Center(child: Text(strings.feedbackHistoryEmpty));
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: receipts.length,
              itemBuilder: (context, index) {
                final receipt = receipts[index];
                return _FeedbackHistoryItem(
                  key: ValueKey(receipt.id),
                  api: widget.api,
                  receipt: receipt,
                  refreshVersion: _refreshVersion,
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _FeedbackHistoryItem extends StatefulWidget {
  const _FeedbackHistoryItem({
    super.key,
    required this.api,
    required this.receipt,
    required this.refreshVersion,
  });

  final FeedbackApi api;
  final FeedbackReceipt receipt;
  final int refreshVersion;

  @override
  State<_FeedbackHistoryItem> createState() => _FeedbackHistoryItemState();
}

class _FeedbackHistoryItemState extends State<_FeedbackHistoryItem> {
  Future<FeedbackDetail>? _detail;
  bool _expanded = false;

  @override
  void didUpdateWidget(covariant _FeedbackHistoryItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_expanded && widget.refreshVersion != oldWidget.refreshVersion) {
      _detail = widget.api.detail(widget.receipt.id);
    }
  }

  void _load() {
    final request = widget.api.detail(widget.receipt.id);
    setState(() {
      _detail = request;
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final date = MaterialLocalizations.of(context);
    return ExpansionTile(
      title: Text(widget.receipt.ticketNo),
      subtitle: Text(date.formatMediumDate(widget.receipt.createdAt.toLocal())),
      onExpansionChanged: (expanded) {
        _expanded = expanded;
        if (expanded) _load();
      },
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        FutureBuilder(
          future: _detail,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.none) {
              return const SizedBox.shrink();
            }
            if (!snapshot.hasData &&
                snapshot.connectionState != ConnectionState.done) {
              return const CircularProgressIndicator();
            }
            if (snapshot.hasError) {
              return TextButton(
                onPressed: _load,
                child: Text(strings.feedbackLoadFailed),
              );
            }
            final detail = snapshot.requireData;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    detail.processed
                        ? strings.feedbackProcessed
                        : strings.feedbackPending,
                  ),
                ),
                Text(detail.message),
                for (final reply in detail.replies)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(strings.feedbackTeamReply),
                    subtitle: Text(
                      '${date.formatMediumDate(reply.sentAt.toLocal())}\n${reply.body}',
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
