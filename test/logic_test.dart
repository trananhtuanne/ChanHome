import 'package:demo_flutter/core/util.dart';
import 'package:demo_flutter/core/vietqr.dart';
import 'package:demo_flutter/data/store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => Store.i.loadSeedForTest());

  test('dữ liệu mẫu giống bản HTML', () {
    expect(L('properties').length, 3);
    expect(L('rooms').length, 3 + 15 + 8);
    expect(L('tenants').length, 32);
    expect(propUnits('p1'), 16);
    expect(tenant('t5')!['account']['code'], '482913');
    expect(tenant('t13')!['account']['resetReq'], isNotNull);
    expect(tenant('t2')!['nationality'], 'foreign');
    expect(L('tenants').every((t) => t['fees'] != null), true);
    expect((db['pm'] as List).isNotEmpty, true);
    expect(L('batches').length, 3);
    // Lương Thế Hiển có giảm 300k cho T11
    final ld = L('invoices').firstWhere((x) => x['tenantId'] == 't30' && x['period'] == '2026-11');
    expect(ld['discount'], 300000);
  });

  test('định dạng tiền và ngày', () {
    expect(money(1234567), '1.234.567đ');
    expect(moneyShort(11100000), '11,1 tr');
    expect(moneyShort(250000), '250k');
    expect(fmtYM('2026-11'), 'T11/2026');
    expect(addMonths('2026-01-31', 1), '2026-02-28');
    expect(unaccent('Nguyễn Văn Chánh'), 'Nguyen Van Chanh');
  });

  test('VietQR có CRC hợp lệ', () {
    final p = vietqrPayload('VCB', '0071001234567', 2650000, 'HD2611-1005 GVP102B');
    expect(p.startsWith('000201'), true);
    expect(p.contains('970436'), true);
    expect(p.contains('54072650000'), true);
    expect(RegExp(r'6304[0-9A-F]{4}$').hasMatch(p), true);
  });

  test('ưu tiên tài khoản: phòng → nhà → mặc định', () {
    expect(resolveBank('p3', 'p3-P201')!['id'], 'a3');
    expect(resolveBank('p1', 'p1-P101')!['id'], 'a2');
    expect(resolveBank('p2', 'p2-P101')!['id'], 'a1');
  });

  test('thanh toán hóa đơn cập nhật thông báo và chat', () {
    final x = L('invoices').firstWhere((x) => x['status'] == 'sent');
    final n0 = L('notifs').length, m0 = L('messages').length;
    payInvoice(x['id'], 'cash', null, true);
    expect(x['status'], 'paid');
    expect(L('notifs').length, n0 + 1);
    expect(L('messages').length, m0 + 1);
  });

  test('lô hóa đơn & lên lịch', () {
    final t = tenant('t23')!; // Lâm Chí Thiện chưa có HĐ T11
    final inv = makeInvoice(db, t, '2026-11');
    (db['invoices'] as List).add(inv);
    final b = createBatch([inv['id']], 'now');
    expect(b['status'], 'sent');
    expect(inv['status'], 'sent');
  });

  test('việc cần làm có đủ loại', () {
    final keys = opsTasks().map((t) => t.key).toSet();
    expect(keys.contains('overdue'), true);
    expect(keys.contains('residence'), true);
  });

  test('mã cấp dùng 1 lần: quên mật khẩu → mã mới → đặt lại, phiên cũ hết hạn', () {
    final t = tenant('t5')!;
    expect(tenantHasPw(t), true); // khách mẫu đã có mật khẩu
    expect(checkTenantPw(t, demoTenantPw), true);
    final v0 = t['account']['codeVer'];
    final c0 = t['account']['code'];
    issueLoginCode(t); // chủ nhà cấp mã mới: không đăng xuất khách
    expect(t['account']['codeVer'], v0);
    expect(t['account']['code'], isNot(c0));
    final c1 = t['account']['code'];
    setTenantPwWithCode(t, 'moi12345');
    expect(checkTenantPw(t, 'moi12345'), true);
    expect(checkTenantPw(t, demoTenantPw), false);
    expect(t['account']['code'], isNot(c1));
    expect(t['account']['codeVer'], v0 + 1); // thiết bị khác bị đăng xuất
    changeTenantPw(t, 'abc12345');
    expect(checkTenantPw(t, 'abc12345'), true);
    expect(t['account']['codeVer'], v0 + 1);
  });
}
