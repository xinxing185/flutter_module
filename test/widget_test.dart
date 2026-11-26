import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_module/app/app_router.dart';
import 'package:flutter_module/app/app_theme.dart';
import 'package:flutter_module/bridge/network_bridge.dart';
import 'package:flutter_module/core/app_navigator.dart';
import 'package:flutter_module/core/device_page_params.dart';
import 'package:flutter_module/core/device_page_scope.dart';
import 'package:flutter_module/features/demo/device_api_test_page.dart';
import 'package:flutter_module/features/demo/flutter_demo_page.dart';
import 'package:flutter_module/features/feedback/feedback_controller.dart';
import 'package:flutter_module/features/feedback/feedback_page.dart';
import 'package:flutter_module/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('app theme shares surfaces, input styles and primary button states', () {
    final appTheme = AppTheme.light;
    final highContrastTheme = AppTheme.highContrastLight;

    expect(appTheme.scaffoldBackgroundColor, Colors.white);
    expect(appTheme.appBarTheme.backgroundColor, Colors.white);
    expect(highContrastTheme.filledButtonTheme, appTheme.filledButtonTheme);
    final style = appTheme.filledButtonTheme.style!;
    expect(style.backgroundColor!.resolve({}), const Color(0xFF008CFF));
    expect(
      style.backgroundColor!.resolve({WidgetState.disabled}),
      const Color(0xFFA8D8FF),
    );
    expect(appTheme.inputDecorationTheme.fillColor, const Color(0xFFF5F6FA));
    expect(
      highContrastTheme.inputDecorationTheme.enabledBorder?.borderSide.color,
      highContrastTheme.colorScheme.onSurface,
    );
  });

  test(
    'network bridge sends minimal device target or account path respectively',
    () async {
      const channel = MethodChannel('com.cudy.cloud/network');
      final calls = <MethodCall>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return '[1]';
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final fields = {
        'device_id': 'local-id',
        'device_mode': 1,
        'device_model': 'test',
        'device_name': 'Living Room',
        'device_mac': '00:11:22:33:44:55',
        'device_cloud_id': 'cloud',
        'device_msg_though_by_sys': true,
      };
      final device = DevicePageParams.fromRouteArguments({'device': fields})!;
      expect(
        await NetworkBridge.deviceRequest(
          device: DeviceRequestTarget.fromPageParams(device),
          method: 'system.info',
        ),
        [1],
      );
      expect(calls.first.arguments, {
        'device': {
          'device_id': 'local-id',
          'device_cloud_id': 'cloud',
          'device_mode': 1,
          'device_msg_though_by_sys': true,
        },
        'method': 'system.info',
      });
      expect(
        await NetworkBridge.deviceRequest(
          device: const DeviceRequestTarget(
            deviceId: 'local-only',
            deviceMode: 0,
          ),
          method: 'mesh.get_clients',
        ),
        [1],
      );
      expect(calls[1].arguments, {
        'device': {'device_id': 'local-only', 'device_mode': 0},
        'method': 'mesh.get_clients',
      });
      expect(await NetworkBridge.cloudRequest(path: 'device/list', body: {}), [
        1,
      ]);
      expect(calls.last.method, 'cloudRequest');
      expect(calls.last.arguments, {'path': 'device/list', 'body': {}});
    },
  );
  testWidgets('Device API page runs the entered method without params', (
    tester,
  ) async {
    const channel = MethodChannel('com.cudy.cloud/network');
    final arguments = <Map<Object?, Object?>>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      arguments.add(call.arguments as Map<Object?, Object?>);
      return '${arguments.length}';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: DevicePageScope(
          device: DevicePageParams.fromRouteArguments({
            'device': {'device_id': 'test', 'device_mode': 0},
          })!,
          child: const DeviceApiTestPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(arguments.single['method'], 'mesh.get_clients');
    final methodField = find.byType(TextField);
    expect(
      tester
          .widget<InputDecorator>(find.byType(InputDecorator))
          .decoration
          .fillColor,
      AppTheme.light.inputDecorationTheme.fillColor,
    );
    final runButton = find.widgetWithText(FilledButton, 'Run');
    await tester.enterText(methodField, '  ');
    await tester.pump();
    expect(tester.widget<FilledButton>(runButton).onPressed, isNull);
    await tester.enterText(methodField, '  system.info  ');
    await tester.pump();
    expect(arguments, hasLength(1));
    for (var previous = 1; previous <= 2; previous++) {
      await tester.tap(runButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('$previous'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.text('${previous + 1}'), findsOneWidget);
      expect(arguments.last['method'], 'system.info');
      expect(arguments.last, isNot(contains('params')));
    }
  });
  testWidgets('Flutter demo page renders', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: FlutterDemoPage(source: 'native')),
    );

    expect(find.text('Flutter Demo'), findsOneWidget);
    expect(find.text('Source: native'), findsOneWidget);
    expect(find.text('Open Unknown Flutter Page'), findsOneWidget);
  });

  testWidgets('startup is empty and route ready uses canonical names', (
    tester,
  ) async {
    const channel = MethodChannel('com.cudy.cloud/native_bridge');
    final ready = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'onFlutterRouteReady');
      ready.add((call.arguments as Map)['route']);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        initialRoute: AppRoutes.root,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        onGenerateRoute: (settings) =>
            AppRouter.routeFactory(settings, false, null),
      ),
    );

    expect(find.byType(Scaffold), findsNothing);
    expect(ready, isEmpty);
    unawaited(navigator.currentState!.pushNamed<void>(AppRoutes.flutterDemo));
    await tester.pumpAndSettle();
    expect(ready, [AppRoutes.flutterDemo]);
    unawaited(navigator.currentState!.pushNamed<void>(AppRoutes.deviceApiTest));
    await tester.pumpAndSettle();
    expect(ready, [AppRoutes.flutterDemo, AppRoutes.deviceApiTest]);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Flutter Demo'), findsOneWidget);
    expect(ready, hasLength(2));

    unawaited(navigator.currentState!.pushNamed<void>('missing-route'));
    await tester.pumpAndSettle();
    expect(find.text('No page for route: missing-route'), findsOneWidget);
    expect(ready, hasLength(2));
    navigator.currentState!.pop();
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    unawaited(navigator.currentState!.pushNamed<void>(AppRoutes.flutterDemo));
    await tester.pumpAndSettle();
    expect(ready, [
      AppRoutes.flutterDemo,
      AppRoutes.deviceApiTest,
      AppRoutes.flutterDemo,
    ]);
    unawaited(navigator.currentState!.pushNamed<void>(AppRoutes.feedback));
    await tester.pumpAndSettle();
    expect(find.byType(FeedbackPage), findsOneWidget);
    expect(ready.last, AppRoutes.feedback);
    expect(ready, hasLength(4));
  });

  test('native route detection requires the native/ prefix', () {
    expect(AppNavigator.isNativeRoute(NativeRoutes.test), isTrue);
    expect(AppNavigator.isNativeRoute(NativeRoutes.deviceDetail), isTrue);
    expect(AppNavigator.isNativeRoute('nativeDetail'), isFalse);
    expect(AppNavigator.isNativeRoute('native'), isFalse);
    expect(AppNavigator.isNativeRoute(null), isFalse);

    expect(
      AppRouter.routeFactory(
        const RouteSettings(name: NativeRoutes.deviceDetail),
        false,
        null,
      ),
      isNull,
    );
    expect(
      AppRouter.routeFactory(
        const RouteSettings(name: 'nativeDetail'),
        false,
        null,
      ),
      isNotNull,
    );
  });

  testWidgets('feedback form enables submit and resets after submission', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const FeedbackPage(),
      ),
    );
    final strings = AppLocalizations.of(
      tester.element(find.byType(FeedbackPage)),
    )!;
    final submit = find.widgetWithText(FilledButton, strings.feedbackSubmit);
    final feedback = find.byType(TextField).first;
    for (final input in tester.widgetList<InputDecorator>(
      find.byType(InputDecorator),
    )) {
      expect(
        input.decoration.fillColor,
        AppTheme.light.inputDecorationTheme.fillColor,
      );
    }
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    await tester.tap(find.widgetWithText(OutlinedButton, '3'));
    await tester.enterText(feedback, '  ');
    await tester.pump();
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    await tester.enterText(feedback, 'Example feedback');
    await tester.pump();
    await tester.tap(submit);
    await tester.pump();
    expect(tester.widget<TextField>(feedback).controller!.text, isEmpty);
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    expect(find.text(strings.feedbackSubmitted), findsOneWidget);
  });

  test('feedback restores, deduplicates and resets attachments', () async {
    final picker = _FeedbackPicker();
    final controller = FeedbackController(picker: picker);
    addTearDown(controller.dispose);
    final recovered = Completer<LostDataResponse>();
    picker.recover = () => recovered.future;
    picker.pick = () async => [XFile('video.mp4'), XFile('photo.jpg')];
    controller.selectRating(4);
    final restore = controller.restoreAttachments();
    expect(controller.loadingMedia, isTrue);
    expect(controller.canSubmit('Feedback'), isFalse);
    await controller.pickAttachments();
    expect(picker.pickCalls, 0);
    recovered.complete(LostDataResponse(files: [XFile('photo.jpg')]));
    expect(await restore, isNull);
    expect(await controller.pickAttachments(), isNull);
    expect(controller.attachments.map((file) => file.path), [
      'photo.jpg',
      'video.mp4',
    ]);
    picker.pick = () async => [];
    await controller.pickAttachments();
    expect(controller.attachments, hasLength(2));
    controller.removeAttachment(controller.attachments.last);
    expect(controller.attachments, hasLength(1));
    expect(controller.submit('   '), isFalse);
    expect(controller.submit('Feedback'), isTrue);
    expect(controller.attachments, isEmpty);
    expect(controller.rating, isNull);
  });

  test(
    'feedback maps media failures and ignores completion after disposal',
    () async {
      final picker = _FeedbackPicker();
      final controller = FeedbackController(picker: picker);
      picker.recover = () async =>
          LostDataResponse(exception: PlatformException(code: 'read_error'));
      expect(
        await controller.restoreAttachments(),
        FeedbackMediaError.readFailed,
      );
      expect(controller.loadingMedia, isFalse);
      picker.pick = () async => throw MissingPluginException();
      expect(
        await controller.pickAttachments(),
        FeedbackMediaError.galleryUnavailable,
      );

      final pending = Completer<List<XFile>>();
      picker.pick = () => pending.future;
      final result = controller.pickAttachments();
      controller.dispose();
      pending.complete([XFile('late.jpg')]);
      expect(await result, isNull);
      expect(controller.attachments, isEmpty);
    },
  );
}

class _FeedbackPicker extends ImagePicker {
  late Future<LostDataResponse> Function() recover;
  late Future<List<XFile>> Function() pick;
  int pickCalls = 0;

  @override
  Future<LostDataResponse> retrieveLostData() => recover();

  @override
  Future<List<XFile>> pickMultipleMedia({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    int? limit,
    bool requestFullMetadata = true,
  }) {
    pickCalls++;
    return pick();
  }
}
