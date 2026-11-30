import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:safar/main.dart';
import 'package:safar/repository.dart';
import 'package:safar/service.dart';

void main() {
  testWidgets('SafarApp shows splash animation then login and registration UI', (WidgetTester tester) async {
    final svc = SafarService(MemoryRepository());
    await svc.init();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: svc, child: const SafarApp()),
    );

    expect(find.text('SAFAR'), findsOneWidget);
    expect(find.text('Contact Any Vehicle Owner by Plate Number'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text('Sign In'), findsWidgets);
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Vehicle number (or Admin email)'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Quick Demo Switcher'), findsNothing);
    expect(find.text('Server IP'), findsNothing);

    await tester.tap(find.byIcon(Icons.dark_mode_outlined));
    await tester.pumpAndSettle();
    expect(svc.isDarkMode, isTrue);
    expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);
  });

  testWidgets('Registration works on narrow mobile viewport (360x780) without overflow', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final svc = SafarService(MemoryRepository());
    await svc.init();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: svc, child: const SafarApp()),
    );

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Full name'), 'Sneha Rao');
    await tester.enterText(find.widgetWithText(TextField, 'Email address'), 'sneha@example.com');
    await tester.enterText(find.widgetWithText(TextField, 'Password (min 4 characters)'), 'pass123');
    await tester.enterText(find.widgetWithText(TextField, 'Plate (e.g. MH12AB9090)'), 'MH12XY4321');
    await tester.enterText(find.widgetWithText(TextField, 'Make / Model'), 'Tata Punch');

    await tester.scrollUntilVisible(
      find.text('Submit Account & Request Verification'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Account & Request Verification'));
    await tester.pumpAndSettle();

    expect(svc.me?.email, 'sneha@example.com');
    expect(svc.lookup('MH12XY4321')?.make, 'Tata Punch');
  });

  testWidgets('QA: All role dashboards & tabs render cleanly at 360x780 in Light & Dark modes', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final svc = SafarService(MemoryRepository());
    await svc.init();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: svc, child: const SafarApp(skipSplash: true)),
    );

    for (final creds in const [
      ('asha@demo.invalid', 'demo123', ['Home', 'Contact', 'Vehicles', 'Chats', 'Inbox']),
      ('kaif282907@gmail.com', 'kaif2805', ['Verify (1)', 'Reports', 'Chats', 'Users']),
      ('kiran@demo.invalid', 'demo123', ['Alerts', 'Contact', 'Chats', 'Inbox']),
      ('maya@demo.invalid', 'demo123', ['Contact', 'Chats', 'Vehicles', 'Inbox']),
    ]) {
      svc.loginWithCredentials(creds.$1, creds.$2);
      await tester.pumpAndSettle();
      for (final tab in creds.$3) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
      }
      svc.toggleTheme();
      await tester.pumpAndSettle();
      svc.logout();
      await tester.pumpAndSettle();
    }
  });
}
