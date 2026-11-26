import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guest_dashboard/app.dart';
import 'package:guest_dashboard/services/api_client.dart';
import 'package:guest_dashboard/state/auth_state.dart';
import 'package:guest_dashboard/state/locale_state.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object body, int status) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

Map<String, Object> _user(String role, List<String> permissions) => {
  'id': 1,
  'username': 'sam',
  'fullName': 'Sam',
  'role': role,
  'permissions': permissions,
};

Future<AuthState> _pump(
  WidgetTester tester,
  MockClient client, {
  String language = 'en',
}) async {
  final locale = LocaleState();
  await locale.load(language);
  final auth = AuthState(ApiClient(httpClient: client));
  await auth.restore();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: locale),
        ChangeNotifierProvider.value(value: auth),
      ],
      child: const GuestApp(),
    ),
  );
  await tester.pumpAndSettle();
  return auth;
}

Future<void> _signIn(WidgetTester tester) async {
  await tester.enterText(find.byKey(const Key('username')), 'sam');
  await tester.enterText(find.byKey(const Key('password')), 'password-1');
  await tester.tap(find.byType(FilledButton));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Arabic is right-to-left and can be switched to English', (
    tester,
  ) async {
    await _pump(
      tester,
      MockClient((_) async => _json({}, 500)),
      language: 'ar',
    );
    expect(find.text('تسجيل الدخول'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(Form))),
      TextDirection.rtl,
    );

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(Form))),
      TextDirection.ltr,
    );
  });

  testWidgets('a wrong password is explained in the chosen language', (
    tester,
  ) async {
    await _pump(
      tester,
      MockClient((_) async => _json({'code': 'INVALID_CREDENTIALS'}, 401)),
      language: 'ar',
    );
    await _signIn(tester);
    expect(find.text('اسم المستخدم أو كلمة المرور غير صحيحة.'), findsOneWidget);
  });

  testWidgets('the menu follows the permissions from the server', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(
      tester,
      MockClient(
        (_) async => _json({
          'token': 'abc',
          'user': _user('VIEWER', ['VIEW_OPERATIONS']),
        }, 200),
      ),
    );
    await _signIn(tester);

    expect(find.widgetWithText(ListTile, 'Rooms'), findsOneWidget);
    for (final hidden in ['Guests', 'Payments', 'Reports', 'Settings']) {
      expect(find.widgetWithText(ListTile, hidden), findsNothing);
    }
  });

  testWidgets('narrow screens use a drawer', (tester) async {
    tester.view.physicalSize = const Size(768, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(
      tester,
      MockClient(
        (_) async => _json({
          'token': 'abc',
          'user': _user('ADMIN', ['VIEW_OPERATIONS']),
        }, 200),
      ),
    );
    await _signIn(tester);

    expect(find.widgetWithText(ListTile, 'Rooms'), findsNothing);
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Rooms'), findsOneWidget);
  });

  testWidgets('an ended session returns to sign-in and forgets the token', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'guest_token': 'old'});
    var valid = true;
    final auth = await _pump(
      tester,
      MockClient(
        (_) async => valid
            ? _json(_user('ADMIN', ['VIEW_OPERATIONS']), 200)
            : _json({'code': 'UNAUTHORIZED'}, 401),
      ),
    );
    expect(auth.status, AuthStatus.signedIn);

    valid = false;
    await expectLater(auth.api.me(), throwsA(isA<ApiException>()));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('username')), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getString('guest_token'),
      isNull,
    );
  });
}
