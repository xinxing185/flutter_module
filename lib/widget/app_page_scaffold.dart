import 'package:flutter/material.dart';

import '../core/app_navigator.dart';

class AppPageScaffold extends StatelessWidget {
  const AppPageScaffold({
    super.key,
    required this.title,
    required this.body,
    this.footer,
  });

  final Widget title;
  final Widget body;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final footer = this.footer;
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => AppNavigator.pop(context),
        ),
        title: title,
      ),
      body: SafeArea(
        top: false,
        child: footer == null
            ? body
            : Column(
                children: [
                  Expanded(child: body),
                  footer,
                ],
              ),
      ),
    );
  }
}
