import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vibekit_ai/core/services/pip_service.dart';
import 'package:vibekit_ai/core/widgets/pip_mini_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PipService', () {
    const channel = MethodChannel('com.vibekit.vibekit_ai/pip_test');

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('gracefully stays unsupported on ineligible platforms', () async {
      final service = PipService(channel: channel, platformEligible: false);
      await service.init();
      expect(service.isSupported, isFalse);
      expect(await service.enterPip(text: 'Hello'), isFalse);
      service.dispose();
    });

    test('syncs support, content, enterPip, and native mode change callbacks',
        () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'isSupported') return true;
        if (call.method == 'enterPip') return true;
        return null;
      });

      final service = PipService(channel: channel, platformEligible: true);
      await service.init();
      expect(service.isSupported, isTrue);

      await service.updateContent(
        text: '  Depends — does this come with a good story?  ',
        label: 'Latest reply',
      );
      expect(
          service.previewText, 'Depends — does this come with a good story?');
      expect(calls.last.method, 'updatePipContent');

      final entered = await service.enterPip();
      expect(entered, isTrue);
      expect(calls.last.method, 'enterPip');

      // Simulate Android entering & exiting PiP mode
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
        channel.name,
        const StandardMethodCodec()
            .encodeMethodCall(const MethodCall('onPipModeChanged', true)),
        (_) {},
      );
      expect(service.isInPipMode, isTrue);

      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
        channel.name,
        const StandardMethodCodec()
            .encodeMethodCall(const MethodCall('onPipModeChanged', false)),
        (_) {},
      );
      expect(service.isInPipMode, isFalse);
      service.dispose();
    });
  });

  group('PipMiniView', () {
    testWidgets('renders empty state cleanly at tiny PiP viewport size',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(200, 112));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(
          home: PipMiniView(label: 'Latest reply', text: ''),
        ),
      );
      expect(find.text('ReplyVibe AI'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('renders long preview text without overflow at standard PiP size',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 180));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: PipMiniView(
            label: 'Latest reply',
            text: List.filled(20, 'Witty comeback option here').join(' · '),
          ),
        ),
      );
      expect(find.text('Latest reply'), findsOneWidget);
      expect(find.textContaining('Use Copy below'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
