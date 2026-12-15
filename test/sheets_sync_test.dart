import 'dart:convert';

import 'package:demo_flutter/data/sheets_sync.dart';
import 'package:demo_flutter/data/store.dart';
import 'package:demo_flutter/screens/auth.dart' show refreshForLogin;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Giả lập Apps Script (google_sheets/Code.gs): lưu bản ghi theo trang tính → key → rec.
class FakeScript {
  final sheets = <String, Map<String, dynamic>>{};
  final drive = <String, String>{};
  final pushes = <Map>[];
  int redirects = 0;

  http.Response handle(http.Request req) {
    // Apps Script trả 302 cho POST rồi app GET lại link
    if (req.method == 'POST') {
      redirects++;
      final id = 'r$redirects';
      _pending[id] = jsonDecode(req.body);
      return http.Response('', 302, headers: {'location': 'https://script.googleusercontent.com/echo?id=$id'});
    }
    final body = _pending.remove(req.url.queryParameters['id'])!;
    if (body['token'] != 'secret123') return http.Response.bytes(utf8.encode(jsonEncode({'ok': false, 'error': 'Sai mã bảo mật (token)'})), 200);
    switch (body['action']) {
      case 'ping':
        return _ok({'sheet': 'ChanHome DB'});
      case 'upload':
        final id = 'f${drive.length + 1}';
        drive[id] = body['data'];
        return _ok({'id': id});
      case 'image':
        return _ok({'data': drive[body['id']]});
      case 'push':
        pushes.add(body['ops']);
        (body['ops'] as Map).forEach((name, op) {
          final sh = sheets.putIfAbsent(name, () => <String, dynamic>{});
          for (final u in op['upsert']) {
            sh[u['key']] = u['rec'];
          }
          for (final k in op['del']) {
            sh.remove(k);
          }
        });
        return _ok({});
      case 'pull':
        final d = <String, dynamic>{};
        for (final c in listCollections) {
          d[c] = (sheets[c] ?? {}).values.toList();
        }
        for (final c in mapCollections) {
          d[c] = sheets[c] ?? {};
        }
        (sheets['_meta'] ?? {}).forEach((k, v) => d[k] = v);
        return _ok({'db': d});
    }
    return _ok({});
  }

  final _pending = <String, dynamic>{};
  http.Response _ok(Map<String, dynamic> m) => http.Response.bytes(utf8.encode(jsonEncode({'ok': true, ...m})), 200, headers: {'content-type': 'application/json'});
}

void main() {
  late FakeScript fake;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    Store.i.loadSeedForTest();
    fake = FakeScript();
    final s = SheetsSync.i;
    s.client = MockClient((r) async => fake.handle(r));
    s.resetForTest();
    s.url = 'https://script.google.com/macros/s/x/exec';
    s.token = 'secret123';
  });

  test('kết nối và sai token', () async {
    expect(await SheetsSync.i.ping(), 'ChanHome DB');
    SheetsSync.i.token = 'sai';
    await expectLater(SheetsSync.i.ping(), throwsA(isA<Exception>()));
  });

  test('đẩy toàn bộ rồi chỉ gửi phần thay đổi; ảnh lên Drive', () async {
    final s = SheetsSync.i;
    tenant('t1')!['cccdImgs'] = {'front': 'data:image/jpeg;base64,AAAA', 'back': null};
    final n = await s.push(all: true);
    expect(n, greaterThan(300));
    expect(fake.sheets['tenants']!.length, 32);
    expect(fake.drive.length, 1);
    expect(tenant('t1')!['cccdImgs']['front'], startsWith('gdrive:'));
    expect(await s.image(tenant('t1')!['cccdImgs']['front']), 'data:image/jpeg;base64,AAAA');

    tenant('t2')!['note'] = 'Đã đổi ghi chú';
    (db['messages'] as List).removeLast();
    final n2 = await s.push();
    expect(n2, 2);
    final last = fake.pushes.last;
    expect((last['tenants']['upsert'] as List).single['key'], 't2');
    expect((last['messages']['del'] as List).length, 1);
  });

  test('tải về dựng lại đúng dữ liệu', () async {
    final s = SheetsSync.i;
    await s.push(all: true);
    final before = jsonEncode(SheetsSync.recordsOf(db));
    Store.i.loadSeedForTest();
    tenant('t3')!['name'] = 'Tên tạm';
    await s.pull();
    expect(tenant('t3')!['name'], 'Phạm Đức Anh');
    expect(jsonEncode(SheetsSync.recordsOf(db)), before);
    expect(L('invoices').length, greaterThan(50));
    expect(db['seq']['inv'], greaterThan(1000));
    // v7: bảo trì định kỳ + cờ trạng thái cũng được lưu
    expect(L('pm'), isNotEmpty);
    expect(db['ownerReadInit'], true);
  });

  test('hai máy sửa hai bản ghi khác nhau không ghi đè nhau', () async {
    final s = SheetsSync.i;
    await s.push(all: true);
    // máy B sửa t5 trực tiếp lên "sheet"
    fake.sheets['tenants']!['t5'] = {...fake.sheets['tenants']!['t5'], 'note': 'Sửa từ máy B'};
    // máy A sửa t6 rồi đồng bộ
    tenant('t6')!['note'] = 'Sửa từ máy A';
    await s.sync();
    expect(tenant('t5')!['note'], 'Sửa từ máy B');
    expect(tenant('t6')!['note'], 'Sửa từ máy A');
  });

  test('máy mới chưa đồng bộ không tự đẩy dữ liệu mẫu đè lên Sheet', () async {
    final s = SheetsSync.i;
    await s.push(all: true); // chủ nhà đã đẩy dữ liệu thật
    fake.sheets['tenants']!['t5'] = {...fake.sheets['tenants']!['t5'], 'name': 'Tên thật trên Sheet'};
    // máy khách mới cài (chưa có ảnh chụp đồng bộ), dữ liệu mẫu trên máy bị đổi
    s.resetForTest();
    Store.i.loadSeedForTest();
    tenant('t6')!['note'] = 'đổi trên máy mới';
    final pushesBefore = fake.pushes.length;
    final n = await s.push(); // tự động (như sau mỗi lần lưu)
    expect(n, 0);
    expect(fake.pushes.length, pushesBefore); // không gửi gì lên
    expect(fake.sheets['tenants']!['t5']['name'], 'Tên thật trên Sheet');
    expect(tenant('t5')!['name'], 'Tên thật trên Sheet'); // đã tải bản trên Sheet về
  });

  test('đăng nhập tải bản mới nhất: mã chủ nhà vừa cấp dùng được ngay; dùng mã xong Sheet nhận mã mới + mật khẩu đã mã hóa', () async {
    final s = SheetsSync.i;
    await s.push(all: true); // máy khách đã đồng bộ từ trước
    // chủ nhà cấp mã mới trên máy khác → Sheet đổi, máy khách chưa biết
    final acc0 = Map<String, dynamic>.from(fake.sheets['tenants']!['t18']['account']);
    fake.sheets['tenants']!['t18'] = {...fake.sheets['tenants']!['t18'], 'account': {...acc0, 'code': '777777'}};
    expect(tenant('t18')!['account']['code'], '275046');
    await refreshForLogin();
    final t = tenant('t18')!;
    expect(t['account']['code'], '777777');
    // khách nhập đúng mã mới → tạo mật khẩu → đẩy lên Sheet
    setTenantPwWithCode(t, 'khoa2026');
    await s.push();
    final onSheet = fake.sheets['tenants']!['t18']['account'] as Map;
    expect(onSheet['code'], isNot('777777')); // mã đã dùng bị thay bằng mã mới
    expect(onSheet['code'], t['account']['code']);
    expect(onSheet['pwHash'], pwHashOf(t, 'khoa2026'));
    expect(onSheet['codeVer'], toNumTest(acc0['codeVer']) + 1);
    expect(jsonEncode(fake.sheets['tenants']!['t18']).contains('khoa2026'), false); // không có mật khẩu thật
  });
}

int toNumTest(Object? v) => v is num ? v.toInt() : int.parse('$v');
