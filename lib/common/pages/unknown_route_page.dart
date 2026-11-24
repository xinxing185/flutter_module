import 'package:flutter/material.dart';

import '../../widget/app_page_scaffold.dart';

class UnknownRoutePage extends StatelessWidget {
  const UnknownRoutePage({super.key, required this.routeName});

  final String routeName;

  @override
  Widget build(BuildContext context) {
    return AppPageScaffold(
      title: const Text('Unknown Route'),
      body: Center(child: Text('No page for route: $routeName')),
    );
  }
}
