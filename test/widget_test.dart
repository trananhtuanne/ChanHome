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
    await tester.tap(find.text('0909123456 · mật khẩu chanhome'));
    await tester.pump();
    expect(find.text('Nhập mật khẩu'), findsWidgets);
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

  Future<void> typeIn(WidgetTester tester, String label, String v) async {
    await tester.enterText(find.descendant(of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first, matching: find.byType(TextField)).first, v);
    await tester.pump();
  }

  testWidgets('khách lần đầu: SĐT → mã cấp → tạo mật khẩu → mã đổi mới, lần sau đăng nhập bằng mật khẩu', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final t = L('tenants').firstWhere((x) => x['phone'] == '0907556812');
    expect(tenantHasPw(t), false);
    await tester.pumpWidget(host());
    await typeIn(tester, 'Số điện thoại hoặc Gmail', '0907 556 812');
    await tester.tap(find.widgetWithText(Btn, 'Tiếp tục'));
    await tester.pumpAndSettle();
    expect(find.text('Kích hoạt tài khoản'), findsOneWidget);
    // sai mã
    await typeIn(tester, 'Mã do chủ nhà cấp', '111111');
    await tester.tap(find.widgetWithText(Btn, 'Xác nhận mã'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Còn 4 lần thử'), findsOneWidget);
    // đúng mã
    await typeIn(tester, 'Mã do chủ nhà cấp', '275046');
    await tester.tap(find.widgetWithText(Btn, 'Xác nhận mã'));
    await tester.pumpAndSettle();
    expect(find.text('Tạo mật khẩu'), findsOneWidget);
    await typeIn(tester, 'Mật khẩu mới', 'khoa2026');
    await typeIn(tester, 'Nhập lại mật khẩu mới', 'khoa2026');
    await tester.tap(find.widgetWithText(Btn, 'Lưu mật khẩu & đăng nhập'));
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(Store.i.session?['id'], t['id']);
    expect(checkTenantPw(t, 'khoa2026'), true);
    expect(t['account']['code'], isNot('275046')); // mã dùng 1 lần → đã đổi
    expect('${t['account']}'.contains('khoa2026'), false); // không lưu mật khẩu thật

    // đăng xuất → lần sau vào thẳng trang mật khẩu
    Store.i.setSession(null);
    await tester.pumpAndSettle();
    await typeIn(tester, 'Số điện thoại hoặc Gmail', '0907556812');
    await tester.tap(find.widgetWithText(Btn, 'Tiếp tục'));
    await tester.pumpAndSettle();
    expect(find.text('Nhập mật khẩu'), findsWidgets);
    // mã cũ không còn dùng được để đặt lại
    await tester.tap(find.text('Quên mật khẩu?'));
    await tester.pumpAndSettle();
    expect(find.text('Đặt lại mật khẩu'), findsWidgets);
    await typeIn(tester, 'Mã do chủ nhà cấp', '275046');
    await tester.tap(find.widgetWithText(Btn, 'Xác nhận mã'));
    await tester.pumpAndSettle();
    expect(find.textContaining('không đúng'), findsOneWidget);
    await tester.tap(find.widgetWithText(Btn, 'Quay lại nhập mật khẩu'));
    await tester.pumpAndSettle();
    await typeIn(tester, 'Mật khẩu', 'khoa2026');
    await tester.tap(find.widgetWithText(Btn, 'Đăng nhập'));
    await tester.pumpAndSettle(const Duration(seconds: 3));
    expect(Store.i.session?['id'], t['id']);
  });
}
