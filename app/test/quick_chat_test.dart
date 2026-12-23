import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibekit_ai/core/network/api_client.dart';
import 'package:vibekit_ai/core/network/api_endpoints.dart';
import 'package:vibekit_ai/core/providers/app_providers.dart';
import 'package:vibekit_ai/core/storage/preferences_service.dart';
import 'package:vibekit_ai/features/quick_reply/quick_reply_panel.dart';
import 'package:vibekit_ai/features/settings/quick_chat_bubble_tile.dart';
import 'package:vibekit_ai/models/quota_model.dart';

void main() {
  const bubble = MethodChannel('com.vibekit.vibekit_ai/bubble');
  const panel = MethodChannel('com.vibekit.vibekit_ai/quick_reply');
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  final requests = <http.Request>[];
  bool allowed = false;
  bool enabled = false;

  setUp(() {
    calls.clear();
    requests.clear();
    allowed = enabled = false;
    messenger.setMockMethodCallHandler(bubble, (call) async {
      calls.add(call);
      if (call.method == 'status') {
        return {'allowed': allowed, 'enabled': enabled};
      }
      if (call.method == 'startBubble') enabled = true;
      if (call.method == 'stopBubble') enabled = false;
      return null;
    });
  });

  Future<void> showTile(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: QuickChatBubbleTile()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quick Chat Bubble'));
    await tester.pumpAndSettle();
    expect(find.text('Show Quick Chat Bubble?'), findsOneWidget);
    expect(calls.every((c) => c.method == 'status'), isTrue);
  }

  Future<void> resume(WidgetTester tester) async {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  testWidgets('denied access explains both alternatives without restarting',
      (tester) async {
    await showTile(tester);
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'openOverlaySettings');
    await resume(tester);
    expect(find.textContaining('Reply with ReplyVibe'), findsOneWidget);
    expect(find.textContaining('Share →'), findsOneWidget);
    allowed = true;
    await resume(tester);
    expect(enabled, isFalse);
  });

  testWidgets('grant starts once and disabling stops the bubble',
      (tester) async {
    await showTile(tester);
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    allowed = true;
    await resume(tester);
    await resume(tester);
    expect(calls.where((c) => c.method == 'startBubble'), hasLength(1));
    expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue);
    await tester.tap(find.text('Quick Chat Bubble'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'stopBubble');
    expect(enabled, isFalse);
  });

  testWidgets('existing permission still requires opt-in', (tester) async {
    allowed = true;
    await showTile(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(enabled, isFalse);
    expect(calls.every((c) => c.method == 'status'), isTrue);
  });

  Future<void> showPanel(WidgetTester tester,
      {bool editable = false,
      String input = 'Coffee tomorrow?',
      int status = 200}) async {
    SharedPreferences.setMockInitialValues({'selected_language': 'Hindi'});
    final prefs = await PreferencesService.create();
    messenger.setMockMethodCallHandler(panel, (call) async {
      calls.add(call);
      if (call.method == 'initialInput') {
        return {'message': input, 'canInsert': editable};
      }
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') calls.add(call);
      return null;
    });
    final api = ApiClient(
        prefs: prefs,
        client: MockClient((request) async {
          if (request.method == 'GET') {
            return http.Response(
                jsonEncode(QuotaModel.initial().toJson()), 200);
          }
          requests.add(request);
          return http.Response(
              jsonEncode({
                'suggestions': ['Sounds good!'],
                'credits_remaining': 2,
                'error': {
                  'code': 'QUOTA_EXCEEDED',
                  'message': 'Out of credits'
                },
              }),
              status);
        }));
    addTearDown(api.close);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        preferencesServiceProvider.overrideWithValue(prefs),
        apiClientProvider.overrideWithValue(api),
      ],
      child: const MaterialApp(home: QuickReplyPanel()),
    ));
    await tester.pumpAndSettle();
    expect(calls.single.method, 'initialInput');
    expect(requests, isEmpty);
  }

  testWidgets('preview before generation, choose tone and copy back to chat',
      (tester) async {
    await showPanel(tester);
    expect(find.text('Coffee tomorrow?'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Tea tomorrow?');
    await tester.tap(find.text('Funny'));
    await tester.pumpAndSettle();
    expect(requests, isEmpty);
    await tester.tap(find.text('Generate replies'));
    await tester.pumpAndSettle();
    expect(requests.single.url.path, ApiEndpoints.generateReply);
    expect(jsonDecode(requests.single.body),
        containsPair('message', 'Tea tomorrow?'));
    expect(jsonDecode(requests.single.body), containsPair('language', 'Hindi'));
    expect(jsonDecode(requests.single.body), containsPair('tone', 'Funny'));
    expect(find.byTooltip('Replace selected text'), findsNothing);
    await tester.tap(find.byTooltip('Copy reply'));
    await tester.pumpAndSettle();
    expect(calls[calls.length - 2].arguments, {'text': 'Sounds good!'});
    expect(calls.last.method, 'close');
  });

  testWidgets('editable selection returns a reply without copying',
      (tester) async {
    await showPanel(tester, editable: true);
    await tester.tap(find.text('Generate replies'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Replace selected text'));
    await tester.pumpAndSettle();
    expect(calls.last.method, 'insert');
    expect(calls.last.arguments, 'Sounds good!');
    expect(calls.any((c) => c.method == 'Clipboard.setData'), isFalse);
  });

  testWidgets('empty and oversized messages stay local on a small screen',
      (tester) async {
    await binding.setSurfaceSize(const Size(320, 400));
    addTearDown(() => binding.setSurfaceSize(null));
    await showPanel(tester, input: '');
    await tester.tap(find.text('Generate replies'));
    await tester.enterText(find.byType(TextField), 'a' * 501);
    await tester.pumpAndSettle();
    expect(find.textContaining('Shorten the message'), findsOneWidget);
    expect(requests, isEmpty);
  });

  testWidgets('quota rejection leaves the message available for editing',
      (tester) async {
    await showPanel(tester, status: 429);
    await tester.tap(find.text('Generate replies'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Out of credits'), findsOneWidget);
    expect(find.text('Coffee tomorrow?'), findsOneWidget);
    expect(find.byTooltip('Copy reply'), findsNothing);
  });
}
