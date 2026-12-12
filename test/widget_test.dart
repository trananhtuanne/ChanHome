import 'package:demo_flutter/app.dart';
import 'package:demo_flutter/data/store.dart';
import 'package:demo_flutter/ui/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget host() => MaterialApp(scaffoldMessengerKey: messengerKey, theme: buildTheme(webFont: false), home: const RootGate());

void main() {
  setUp(() {
    Store.i.loadSeedForTest();
    Store.i.session = null;
  });

  testWidgets('đăng nhập chủ nhà và chuyển các tab', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host());
    expect(find.text('Đăng nhập'), findsWidgets);
    await tester.tap(find.text('0909123456 / chanhome'));
    await tester.pump();
    await tester.tap(find.widgetWithText(Btn, 'Đăng nhập'));
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(find.text('Việc cần xử lý'), findsOneWidget);
    for (final tab in ['Khách', 'Hóa đơn', 'Chi phí', 'Bảo trì']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle(const Duration(seconds: 3));
    }
    expect(find.text('Chưa xử lý'), findsOneWidget);
  });

  testWidgets('khách thuê đăng nhập thấy thông báo và hóa đơn', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Store.i.session = {'role': 'tenant', 'id': 't29'};
    await tester.pumpWidget(host());
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(find.text('Bạn có hóa đơn quá hạn'), findsOneWidget);
    for (final tab in ['Hóa đơn', 'Chat', 'Yêu cầu', 'Cá nhân']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle(const Duration(seconds: 3));
    }
    expect(find.text('THÔNG TIN THUÊ'), findsOneWidget);
  });
}
