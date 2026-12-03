import 'package:flutter/material.dart';
import 'package:flutter_boost/flutter_boost.dart';

import 'app/my_app.dart';

/// flutter_boost 要求使用自定义 Binding 管理容器生命周期。
class CustomFlutterBinding extends WidgetsFlutterBinding
    with BoostFlutterBinding {}

void main() {
  // WidgetsFlutterBinding.ensureInitialized();
  CustomFlutterBinding();
  runApp(const MyApp());
}
