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
import 'package:vibekit_ai/models/quota_model.dart';

void main() {
  const panel = MethodChannel('com.vibekit.vibekit_ai/quick_reply');
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  final requests = <http.Request>[];

  setUp(() {
    calls.clear();
    requests.clear();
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
