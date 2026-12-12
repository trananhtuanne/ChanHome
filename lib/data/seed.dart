// Dữ liệu mẫu (cố định theo hạt giống) – chuyển từ src/02_seed.js.
import 'dart:math' as math;

import '../core/util.dart';
import 'store.dart';

typedef J = Map<String, dynamic>;

const fixedCats = <({String k, String label})>[
  (k: 'nha', label: 'Tiền nhà'),
  (k: 'dien', label: 'Tiền điện'),
  (k: 'nuoc', label: 'Tiền nước'),
  (k: 'wifi', label: 'Wi-Fi'),
  (k: 'tapvu', label: 'Tạp vụ'),
  (k: 'cakv', label: 'CAKV'),
  (k: 'rac', label: 'Tiền rác'),
];
String fixedLabel(String k) =>
    fixedCats.firstWhere((c) => c.k == k, orElse: () => (k: k, label: k)).label;

const varTypes = ['Bảo trì', 'Mua mới', 'Thay thế', 'Hoa hồng', 'Chi phí khác'];
const equips = [
  'Máy lạnh', 'Tủ lạnh', 'Máy giặt', 'Máy sấy', 'Máy bơm nước',
  'Router Wi-Fi', 'Thiết bị vệ sinh', 'Ổ khóa', 'Cửa cuốn', 'Máy lọc nước', 'Xác nhận tạm trú', 'Khác'
];
const priorities = ['Khẩn cấp', 'Cao', 'Bình thường', 'Thấp'];
const reqCats = ['Máy lạnh', 'Tủ lạnh', 'Điện', 'Nước', 'Máy giặt', 'Wi-Fi', 'Cửa', 'Camera', 'Khác'];
const dataStart = '2025-01';

/// Ảnh mẫu được vẽ bằng CustomPainter (xem ui/images.dart).
String sampleCCCD(String name, String side) => 'sample:cccd:$side:$name';
String sampleContract(String name, int page) => 'sample:contract:$page:$name';

J buildSeed() {
  final r = rng(20261121);
  int ri(int a, int b) => a + (r() * (b - a + 1)).floor();
  T pick<T>(List<T> a) => a[(r() * a.length).floor()];

  final d = <String, dynamic>{
    'version': 3,
    'owner': {
      'name': 'Nguyễn Văn Chánh',
      'phone': '0909123456',
      'password': 'chanhome',
      'email': 'chanh.nguyen@chanhome.vn'
    },
    'properties': [
      {'id': 'p1', 'name': 'Sleepbox Gò Vấp', 'short': 'GV', 'type': 'sleepbox', 'address': '128/7 Phan Văn Trị, P.10, Gò Vấp, TP.HCM', 'anonEnabled': true},
      {'id': 'p2', 'name': 'Trọ Bình Thạnh', 'short': 'BT', 'type': 'tro', 'address': '45 Nguyễn Xí, P.26, Bình Thạnh, TP.HCM', 'anonEnabled': false},
      {'id': 'p3', 'name': 'Nhà cho thuê Thủ Đức', 'short': 'TĐ', 'type': 'nha', 'address': '12 Đường số 8, Linh Trung, TP.Thủ Đức', 'anonEnabled': false},
    ],
    'rooms': <dynamic>[], 'tenants': <dynamic>[], 'invoices': <dynamic>[], 'batches': <dynamic>[],
    'meters': <String, dynamic>{}, 'fixed': <String, dynamic>{}, 'varExp': <dynamic>[], 'maint': <dynamic>[],
    'complaints': <dynamic>[], 'inventory': <dynamic>[], 'notifs': <dynamic>[], 'tnotifs': <dynamic>[],
    'broadcasts': <dynamic>[], 'messages': <dynamic>[], 'anon': <dynamic>[], 'violations': <dynamic>[],
    'banks': <dynamic>[], 'reminders': <dynamic>[], 'hist': <String, dynamic>{}, 'residence': <dynamic>[],
    'seq': {'inv': 1000},
  };
  final rooms = d['rooms'] as List, tenants = d['tenants'] as List;
  void addRoom(String pid, String code, int price, List<String>? boxes, int floor) =>
      rooms.add({'id': '$pid-$code', 'propId': pid, 'code': code, 'price': price, 'boxes': boxes, 'floor': floor});
  addRoom('p1', 'P101', 2300000, ['101A', '101B', '101C', '101D'], 1);
  addRoom('p1', 'P102', 2400000, ['102A', '102B', '102C', '102D', '102E', '102F'], 1);
  addRoom('p1', 'P201', 2200000, ['201A', '201B', '201C', '201D', '201E', '201F'], 2);
  for (final f in [1, 2, 3]) {
    for (final n in [1, 2, 3, 4, 5]) {
      addRoom('p2', 'P${f}0$n', f == 1 ? 3500000 : f == 2 ? 3800000 : (n == 5 ? 4200000 : 3600000), null, f);
    }
  }
  for (final f in [1, 2]) {
    for (final n in [1, 2, 3, 4]) {
      addRoom('p3', 'P${f}0$n', f == 1 ? 5200000 : 5500000, null, f);
    }
  }

  const t = [
    ['p1', 'Nguyễn Hoàng Phúc', '0903418257', 'P101', '101A', '59X3-217.46', '2026-02-10', 12, 1],
    ['p1', 'Kim Min-jun', '0978120934', 'P101', '101B', '', '2026-04-01', 12, 1],
    ['p1', 'Phạm Đức Anh', '0352671840', 'P101', '101C', '59T2-583.10', '2026-03-15', 12, 1],
    ['p1', 'Võ Thanh Tâm', '0386904512', 'P102', '102A', '59V1-402.77', '2026-01-08', 12, 1],
    ['p1', 'Lê Minh Tuấn', '0938214567', 'P102', '102B', '59X2-123.45', '2026-05-20', 12, 1],
    ['p1', 'Đặng Quốc Bảo', '0912785306', 'P102', '102C', '59K1-660.21', '2025-12-05', 12, 1],
    ['p1', 'Huỳnh Nhật Nam', '0705129843', 'P102', '102D', '', '2026-07-01', 12, 1],
    ['p1', 'Bùi Tiến Đạt', '0817450962', 'P102', '102E', '59P2-771.08', '2026-08-12', 6, 1],
    ['p1', 'Ngô Thị Thu Hà', '0937605184', 'P201', '201A', '59G1-345.92', '2026-02-25', 12, 1],
    ['p1', 'Đỗ Ngọc Mai', '0389251740', 'P201', '201B', '', '2026-06-03', 12, 1],
    ['p1', 'Tanaka Yuki', '0909847213', 'P201', '201C', '59S3-218.64', '2026-04-18', 12, 1],
    ['p1', 'Lý Thanh Trúc', '0773618425', 'P201', '201E', '59D1-907.35', '2026-09-09', 12, 1],
    ['p1', 'Phan Khánh Vy', '0868905321', 'P201', '201F', '', '2026-11-01', 6, 1],
    ['p2', 'Nguyễn Thị Lan', '0908563124', 'P101', null, '59H1-234.56', '2026-01-15', 12, 2],
    ['p2', 'Trần Văn Hùng', '0939472816', 'P102', null, '59C2-458.03', '2026-03-01', 12, 2],
    ['p2', 'Lê Hoàng Long', '0976328105', 'P103', null, '59F1-812.49', '2026-05-10', 12, 1],
    ['p2', 'Phạm Thị Hồng Nhung', '0347815920', 'P105', null, '59N2-130.77', '2026-02-01', 12, 2],
    ['p2', 'Hoàng Minh Khoa', '0907556812', 'P201', null, '59B3-664.18', '2026-04-05', 12, 1],
    ['p2', 'Vũ Thị Thanh Hương', '0965210847', 'P202', null, '', '2026-06-12', 6, 1],
    ['p2', 'Đinh Công Thành', '0918634572', 'P203', null, '59L1-275.90', '2026-01-20', 24, 2],
    ['p2', 'Mai Xuân Trường', '0359046718', 'P204', null, '59E2-519.36', '2026-07-15', 12, 1],
    ['p2', 'Cao Thị Kim Ngân', '0782513469', 'P205', null, '59M1-048.62', '2026-03-22', 12, 2],
    ['p2', 'James Walker', '0938701256', 'P301', null, '59U1-736.04', '2026-08-01', 12, 1],
    ['p2', 'Tạ Quang Vinh', '0326148970', 'P302', null, '59Z1-391.57', '2026-05-28', 12, 1],
    ['p2', 'Hồ Thị Bích Ngọc', '0947382615', 'P304', null, '', '2026-09-05', 12, 1],
    ['p2', 'Dương Văn Lực', '0889124703', 'P305', null, '59A3-602.81', '2026-06-01', 12, 2],
    ['p3', 'Nguyễn Văn Sơn', '0903156284', 'P101', null, '59X1-905.12', '2025-12-18', 12, 3],
    ['p3', 'Trịnh Thị Yến', '0971843025', 'P102', null, '59T1-447.80', '2026-02-14', 12, 2],
    ['p3', 'Kiều Minh Quân', '0398627154', 'P103', null, '59V3-128.39', '2026-04-20', 12, 2],
    ['p3', 'Lương Thế Hiển', '0912047386', 'P201', null, '59K2-836.15', '2026-10-15', 12, 2],
    ['p3', 'Châu Ngọc Hân', '0765390218', 'P202', null, '59P1-210.68', '2026-07-07', 12, 3],
    ['p3', 'Phùng Văn Thắng', '0825617340', 'P203', null, '59G2-574.93', '2026-03-03', 24, 2],
  ];
  for (var i = 0; i < t.length; i++) {
    final row = t[i];
    final pid = row[0] as String, name = row[1] as String, phone = row[2] as String;
    final moveIn = row[6] as String;
    final rm = rooms.firstWhere((x) => x['propId'] == pid && x['code'] == row[3]);
    final price = (rm['price'] as int) + (pid == 'p2' && i % 3 == 0 ? 200000 : 0);
    final cccd = '0${ri(79, 96)}${ri(0, 1)}${ri(80, 99)}${ri(100000, 999999)}';
    tenants.add({
      'id': 't${i + 1}', 'name': name, 'phone': phone, 'propId': pid, 'roomId': rm['id'], 'box': row[4],
      'plate': row[5], 'people': row[8], 'cccd': cccd,
      'cccdImgs': {'front': sampleCCCD(name, 'front'), 'back': sampleCCCD(name, 'back')},
      'contractImgs': [sampleContract(name, 1), sampleContract(name, 2)],
      'moveIn': moveIn, 'months': row[7], 'price': price, 'deposit': pid == 'p1' ? 1000000 : price,
      'note': '', 'status': 'active', 'createdAt': '${moveIn}T09:00',
      'email': '', 'nationality': 'vn', 'country': '',
      'account': {'username': phone, 'code': '${ri(100000, 999999)}', 'codeAt': '${moveIn}T09:00', 'codeVer': 1, 'fails': 0, 'lockUntil': null, 'lastLogin': null, 'resetReq': null, 'activated': true},
      'emergency': {'name': '', 'phone': '', 'rel': ''},
    });
  }
  J tb(String n) => tenants.firstWhere((x) => x['name'] == n);
  for (final f in const [
    ['Kim Min-jun', 'Hàn Quốc', 'M48203917', 'minjun.kim@gmail.com'],
    ['Tanaka Yuki', 'Nhật Bản', 'TZ1185204', 'yuki.tanaka.vn@gmail.com'],
    ['James Walker', 'Anh', '547208163', 'jwalker.sg@gmail.com'],
  ]) {
    tb(f[0]).addAll({'nationality': 'foreign', 'country': f[1], 'cccd': f[2], 'email': f[3], 'lang': 'en'});
  }
  for (final f in const [['0938214567', '482913', 'leminhtuan.dev@gmail.com'], ['0907556812', '275046', ''], ['0398627154', '613580', '']]) {
    final x = tenants.firstWhere((t) => t['phone'] == f[0]);
    x['account']['code'] = f[1];
    x['account']['lastLogin'] = '2026-11-20T08:15';
    if (f[2].isNotEmpty) x['email'] = f[2];
  }
  tb('Hoàng Minh Khoa')['email'] = 'hoangminhkhoa92@gmail.com';
  tb('Đỗ Ngọc Mai')['email'] = 'ngocmai.do@gmail.com';
  tb('Phan Khánh Vy')['account']['resetReq'] = '2026-11-23T21:10';
  tb('Lê Minh Tuấn')['emergency'] = {'name': 'Lê Văn Hải', 'phone': '0913562048', 'rel': 'Bố'};
  tb('Lê Minh Tuấn')['note'] = 'Làm ca đêm, thường về sau 22h. Đã đăng ký gửi xe tầng trệt.';
  tb('Hoàng Minh Khoa')['note'] = 'Làm việc tại nhà, cần Wi-Fi ổn định.';
  tb('Nguyễn Văn Sơn')['note'] = 'Gia đình 3 người, có 1 bé nhỏ.';
  d['residence'] = [
    {'id': 'rs1', 'tenantId': tb('Phan Khánh Vy')['id'], 'requestedAt': '2026-11-02', 'status': 'pending', 'note': 'Cần giấy xác nhận tạm trú để làm hồ sơ đi làm'},
    {'id': 'rs2', 'tenantId': tb('Lương Thế Hiển')['id'], 'requestedAt': '2026-10-18', 'status': 'pending', 'note': 'Đăng ký tạm trú cho 2 người'},
    {'id': 'rs3', 'tenantId': tb('Lý Thanh Trúc')['id'], 'requestedAt': '2026-09-12', 'status': 'done', 'doneAt': '2026-09-16', 'note': ''},
  ];

  final meters = d['meters'] as J;
  for (final rm in rooms.where((x) => x['propId'] != 'p1')) {
    var v = ri(1200, 4800);
    final m = <String, dynamic>{};
    for (final ym in ['2026-08', '2026-09', '2026-10', '2026-11']) {
      v += ri(85, 210);
      m[ym] = v;
    }
    meters[rm['id']] = m;
  }
  for (final n in ['James Walker', 'Hồ Thị Bích Ngọc', 'Châu Ngọc Hân', 'Phùng Văn Thắng']) {
    (meters[tb(n)['roomId']] as J).remove('2026-11');
  }
  for (final rm in rooms.where((x) => x['propId'] != 'p1' && !tenants.any((t) => t['roomId'] == x['id']))) {
    (meters[rm['id']] as J).remove('2026-11');
  }

  d['banks'] = [
    {'id': 'a1', 'bank': 'VCB', 'holder': 'NGUYEN VAN CHANH', 'number': '0071001234567', 'scope': 'all', 'propId': null, 'roomId': null, 'isDefault': true},
    {'id': 'a2', 'bank': 'TCB', 'holder': 'NGUYEN VAN CHANH', 'number': '19036688889999', 'scope': 'prop', 'propId': 'p1', 'roomId': null, 'isDefault': false},
    {'id': 'a3', 'bank': 'MB', 'holder': 'TRAN THI MINH THU', 'number': '0901234567', 'scope': 'room', 'propId': 'p3', 'roomId': 'p3-P201', 'isDefault': false},
  ];

  final bT10 = <String, dynamic>{'id': 'b1', 'createdAt': '2026-10-25T16:30', 'scheduledAt': '2026-10-25T20:00', 'sentAt': '2026-10-25T20:00', 'status': 'sent', 'invoiceIds': <dynamic>[], 'name': 'Hóa đơn kỳ T10/2026'};
  final bT11 = <String, dynamic>{'id': 'b2', 'createdAt': '2026-11-20T15:10', 'scheduledAt': '2026-11-20T19:00', 'sentAt': '2026-11-20T19:00', 'status': 'sent', 'invoiceIds': <dynamic>[], 'name': 'Hóa đơn kỳ T11/2026 — đợt 1'};
  final bT11b = <String, dynamic>{'id': 'b3', 'createdAt': '2026-11-21T11:05', 'scheduledAt': '2026-11-22T08:00', 'sentAt': null, 'status': 'scheduled', 'invoiceIds': <dynamic>[], 'name': 'Hóa đơn kỳ T11/2026 — đợt 2'};
  (d['batches'] as List).addAll([bT10, bT11, bT11b]);
  const overdueT10 = ['Phạm Đức Anh', 'Huỳnh Nhật Nam', 'Lê Hoàng Long', 'Mai Xuân Trường', 'Tạ Quang Vinh', 'Kiều Minh Quân'];
  const noInvT11 = ['James Walker', 'Hồ Thị Bích Ngọc', 'Châu Ngọc Hân', 'Phùng Văn Thắng'];
  const schedT11 = ['Lý Thanh Trúc', 'Phan Khánh Vy', 'Dương Văn Lực'];
  const draftT11 = ['Cao Thị Kim Ngân', 'Lương Thế Hiển'];
  const paidT11 = {
    'Lê Minh Tuấn': ['2026-11-21T17:42', 'transfer'], 'Nguyễn Hoàng Phúc': ['2026-11-20T20:15', 'transfer'],
    'Võ Thanh Tâm': ['2026-11-20T21:03', 'transfer'], 'Ngô Thị Thu Hà': ['2026-11-21T07:48', 'transfer'],
    'Nguyễn Thị Lan': ['2026-11-21T09:30', 'cash'], 'Vũ Thị Thanh Hương': ['2026-11-20T22:10', 'transfer'],
    'Nguyễn Văn Sơn': ['2026-11-21T12:20', 'transfer'], 'Trịnh Thị Yến': ['2026-11-21T08:05', 'transfer'],
  };
  final invoices = d['invoices'] as List;
  for (var i = 0; i < tenants.length; i++) {
    final tn = tenants[i] as J;
    if ((tn['moveIn'] as String).compareTo('2026-10-01') < 0) {
      final inv = makeInvoice(d, tn, '2026-10');
      inv['createdAt'] = '2026-10-25T16:30';
      inv['sentAt'] = '2026-10-25T20:00';
      inv['batchId'] = 'b1';
      inv['due'] = '2026-11-05';
      if (overdueT10.contains(tn['name'])) {
        inv['status'] = 'sent';
      } else {
        inv['status'] = 'paid';
        final day = i % 3 == 0 ? '11-0${ri(1, 4)}' : '10-${ri(26, 31)}';
        final hh = pad(ri(7, 21));
        inv['paidAt'] = '2026-${day}T$hh:${pad(ri(0, 59))}';
        inv['method'] = i % 4 == 1 ? 'cash' : 'transfer';
      }
      invoices.add(inv);
      (bT10['invoiceIds'] as List).add(inv['id']);
    }
    if (noInvT11.contains(tn['name'])) continue;
    final inv = makeInvoice(d, tn, '2026-11');
    if (schedT11.contains(tn['name'])) {
      inv['createdAt'] = '2026-11-21T11:00';
      inv['status'] = 'scheduled';
      inv['batchId'] = 'b3';
      (bT11b['invoiceIds'] as List).add(inv['id']);
    } else if (draftT11.contains(tn['name'])) {
      inv['createdAt'] = '2026-11-21T11:00';
      inv['status'] = 'draft';
    } else {
      inv['createdAt'] = '2026-11-20T15:10';
      inv['sentAt'] = '2026-11-20T19:00';
      inv['batchId'] = 'b2';
      inv['status'] = 'sent';
      (bT11['invoiceIds'] as List).add(inv['id']);
      final p = paidT11[tn['name']];
      if (p != null) {
        inv['status'] = 'paid';
        inv['paidAt'] = p[0];
        inv['method'] = p[1];
      }
    }
    invoices.add(inv);
  }
  final ld = invoices.cast<J?>().firstWhere((x) => x!['tenantId'] == tb('Lương Thế Hiển')['id'] && x['period'] == '2026-11', orElse: () => null);
  if (ld != null) {
    ld['discount'] = 300000;
    ld['discountNote'] = 'Giảm 15 ngày đầu (dọn vào giữa tháng 10)';
  }

  final hist = d['hist'] as J;
  for (final p in d['properties'] as List) {
    final pid = p['id'] as String;
    final units = propUnitsOf(d, pid);
    var occ = (units * 0.72).round();
    final curOcc = tenants.where((x) => x['propId'] == pid).length;
    final avg = sumOf(rooms.where((x) => x['propId'] == pid), (x) => (x['price'] as int) * (x['boxes'] != null ? (x['boxes'] as List).length : 1)) / units;
    final h = <String, dynamic>{};
    hist[pid] = h;
    var ym = dataStart;
    while (ym.compareTo('2026-10') <= 0) {
      final target = ym.compareTo('2026-01') < 0 ? units * 0.78 : curOcc;
      occ = math.max((units * 0.5).round(), math.min(units, (occ + (target - occ) * 0.35 + (r() - 0.5) * 2.2).round()));
      if (ym == '2026-10') {
        occ = tenants.where((x) => x['propId'] == pid && (x['moveIn'] as String).compareTo('2026-11-01') < 0).length;
      }
      final m = int.parse(ym.substring(5));
      final util = pid == 'p1' ? 300000 : (m >= 4 && m <= 7 ? 820000 : 640000) + (pid == 'p3' ? 180000 : 0);
      h[ym] = {'occ': occ, 'rev': (occ * (avg + util) * (0.95 + r() * 0.05) / 1000).round() * 1000};
      ym = ymAdd(ym, 1);
    }
  }

  const base = {
    'p1': {'nha': 14000000, 'dien': 5800000, 'nuoc': 1100000, 'wifi': 600000, 'tapvu': 2500000, 'cakv': 300000, 'rac': 100000},
    'p2': {'nha': 24000000, 'dien': 7200000, 'nuoc': 1500000, 'wifi': 800000, 'tapvu': 3000000, 'cakv': 400000, 'rac': 150000},
    'p3': {'nha': 19000000, 'dien': 4600000, 'nuoc': 1300000, 'wifi': 700000, 'tapvu': 1800000, 'cakv': 300000, 'rac': 120000},
  };
  final fixed = d['fixed'] as J;
  for (final p in d['properties'] as List) {
    final pid = p['id'] as String;
    final fp = <String, dynamic>{};
    fixed[pid] = fp;
    var ym = dataStart;
    while (ym.compareTo('2026-11') <= 0) {
      if (!(pid == 'p3' && ym == '2026-11')) {
        final m = int.parse(ym.substring(5));
        final b = base[pid]!;
        final hot = (m >= 4 && m <= 7) ? 1.28 : (m == 3 || m == 8) ? 1.1 : 1.0;
        final nhaRaise = ym.compareTo('2026-01') >= 0 ? 1.05 : 1.0;
        final items = <String, dynamic>{
          'nha': (b['nha']! * nhaRaise).round(),
          'dien': (b['dien']! * hot * (0.92 + r() * 0.16) / 1000).round() * 1000,
          'nuoc': (b['nuoc']! * (0.9 + r() * 0.2) / 1000).round() * 1000,
          'wifi': b['wifi'], 'tapvu': b['tapvu'], 'cakv': b['cakv'], 'rac': b['rac'],
        };
        fp[ym] = {'items': items, 'paid': {for (final c in fixedCats) c.k: true}, 'updatedAt': '$ym-28T10:00'};
      }
      ym = ymAdd(ym, 1);
    }
  }
  fixed['p1']['2026-11']['paid']['dien'] = false;
  fixed['p1']['2026-11']['updatedAt'] = '2026-11-20T08:30';
  fixed['p2']['2026-11']['paid']['nha'] = false;

  const notesBy = {
    'Máy lạnh': ['Vệ sinh máy lạnh', 'Bơm gas máy lạnh', 'Thay tụ máy lạnh', 'Sửa máy lạnh chảy nước'],
    'Tủ lạnh': ['Thay ron cửa tủ lạnh', 'Sửa tủ lạnh không lạnh'],
    'Máy giặt': ['Thay dây curoa', 'Vệ sinh lồng giặt', 'Sửa van cấp nước'],
    'Máy sấy': ['Thay dây đai máy sấy', 'Vệ sinh lưới lọc'],
    'Máy bơm nước': ['Thay phao điện', 'Sửa máy bơm tăng áp'],
    'Router Wi-Fi': ['Mua router mới', 'Thay bộ phát Wi-Fi tầng 2'],
    'Thiết bị vệ sinh': ['Thay vòi sen', 'Thay bộ xả bồn cầu', 'Thông tắc cống'],
    'Ổ khóa': ['Thay ổ khóa phòng', 'Làm thêm chìa khóa'],
    'Cửa cuốn': ['Bảo dưỡng motor cửa cuốn', 'Thay remote cửa cuốn'],
    'Khác': ['Mua bóng đèn LED', 'Sơn lại tường hành lang', 'Mua bình chữa cháy'],
  };
  const amtBy = {
    'Máy lạnh': [250, 900], 'Tủ lạnh': [300, 1200], 'Máy giặt': [250, 800], 'Máy sấy': [300, 700],
    'Máy bơm nước': [400, 1500], 'Router Wi-Fi': [450, 1200], 'Thiết bị vệ sinh': [150, 650],
    'Ổ khóa': [120, 450], 'Cửa cuốn': [500, 1800], 'Khác': [100, 900],
  };
  const eqW = ['Máy lạnh', 'Máy lạnh', 'Máy lạnh', 'Máy giặt', 'Máy giặt', 'Thiết bị vệ sinh', 'Thiết bị vệ sinh', 'Router Wi-Fi', 'Ổ khóa', 'Khác', 'Khác', 'Tủ lạnh', 'Máy bơm nước', 'Cửa cuốn', 'Máy sấy'];
  final varExp = d['varExp'] as List;
  final props = (d['properties'] as List).cast<J>();
  for (var i = 0; i < 86; i++) {
    final p = pick(props);
    final prooms = rooms.where((x) => x['propId'] == p['id']).toList();
    final ym = ymAdd(dataStart, ri(0, 22));
    final date = '$ym-${pad(ri(1, 28))}';
    if (date.compareTo('2026-11-21') > 0) continue;
    final equip = pick(eqW);
    final type = equip == 'Router Wi-Fi' ? pick(['Mua mới', 'Thay thế']) : pick(['Bảo trì', 'Bảo trì', 'Bảo trì', 'Thay thế', 'Mua mới']);
    final amt = amtBy[equip]!;
    final roomId = equip == 'Cửa cuốn' || equip == 'Máy bơm nước' ? null : pick(prooms)['id'];
    varExp.add({'id': 'v$i', 'propId': p['id'], 'roomId': roomId, 'date': date, 'type': type, 'equip': equip, 'amount': ri(amt[0], amt[1]) * 1000, 'note': pick(notesBy[equip]!), 'receipt': null, 'maintId': null});
  }
  for (var ym = dataStart; ym.compareTo('2026-10') <= 0; ym = ymAdd(ym, 2)) {
    if (r() < 0.6) {
      final pid = pick(props)['id'];
      varExp.add({'id': uid('vh'), 'propId': pid, 'roomId': null, 'date': '$ym-15', 'type': 'Hoa hồng', 'equip': 'Khác', 'amount': ri(5, 12) * 100000, 'note': 'Hoa hồng môi giới tìm khách', 'receipt': null, 'maintId': null});
    }
  }
  varExp.addAll([
    {'id': 'vx1', 'propId': 'p1', 'roomId': 'p1-P102', 'date': '2026-11-08', 'type': 'Bảo trì', 'equip': 'Máy lạnh', 'amount': 300000, 'note': 'Vệ sinh máy lạnh', 'receipt': null, 'maintId': null},
    {'id': 'vx2', 'propId': 'p2', 'roomId': 'p2-P201', 'date': '2026-08-17', 'type': 'Thay thế', 'equip': 'Tủ lạnh', 'amount': 1500000, 'note': 'Đổi từ tủ 90L lên tủ 125L', 'receipt': null, 'maintId': 'm10'},
    {'id': 'vx3', 'propId': 'p3', 'roomId': 'p3-P102', 'date': '2026-11-17', 'type': 'Bảo trì', 'equip': 'Máy giặt', 'amount': 350000, 'note': 'Thay dây curoa máy giặt', 'receipt': null, 'maintId': 'm7'},
    {'id': 'vx4', 'propId': 'p1', 'roomId': 'p1-P101', 'date': '2026-10-12', 'type': 'Bảo trì', 'equip': 'Máy lạnh', 'amount': 300000, 'note': 'Vệ sinh máy lạnh kêu to', 'receipt': null, 'maintId': 'm8'},
    {'id': 'vx5', 'propId': 'p2', 'roomId': 'p2-P102', 'date': '2026-09-21', 'type': 'Thay thế', 'equip': 'Thiết bị vệ sinh', 'amount': 450000, 'note': 'Thay bộ xả bồn cầu', 'receipt': null, 'maintId': 'm9'},
    {'id': 'vx6', 'propId': 'p3', 'roomId': 'p3-P201', 'date': '2026-10-14', 'type': 'Hoa hồng', 'equip': 'Khác', 'amount': 1100000, 'note': 'Hoa hồng môi giới — khách Lương Thế Hiển', 'receipt': null, 'maintId': null},
  ]);

  final maint = d['maint'] as List;
  void mt(J o) => maint.add({'images': <dynamic>[], 'note': '', 'resolution': null, 'history': <dynamic>[], ...o});
  List<J> h(List<List<String>> a) => [for (final x in a) {'time': x[0], 'text': x[1]}];
  const kh = 'Khách gửi yêu cầu qua ứng dụng';
  mt({'id': 'm1', 'propId': 'p1', 'roomId': 'p1-P102', 'box': '102C', 'tenantId': tb('Đặng Quốc Bảo')['id'], 'category': 'Máy lạnh', 'content': 'Máy lạnh chảy nước', 'detail': 'Máy lạnh trong phòng nhỏ nước xuống ngay box 102C, nước đọng trên sàn từ tối qua.', 'reporter': 'Đặng Quốc Bảo', 'date': '2026-11-19', 'priority': 'Cao', 'status': 'new', 'source': 'tenant', 'history': h([['2026-11-19T21:14', kh]])});
  mt({'id': 'm2', 'propId': 'p2', 'roomId': 'p2-P201', 'box': null, 'tenantId': tb('Hoàng Minh Khoa')['id'], 'category': 'Wi-Fi', 'content': 'Wi-Fi rớt mạng', 'detail': 'Wi-Fi rớt liên tục từ 19h–23h, mỗi lần 5–10 phút. Đã thử khởi động lại điện thoại.', 'reporter': 'Hoàng Minh Khoa', 'date': '2026-11-20', 'priority': 'Bình thường', 'status': 'doing', 'source': 'tenant', 'history': h([['2026-11-20T14:20', kh], ['2026-11-20T16:05', 'Chuyển sang Đang xử lý — đã liên hệ kỹ thuật FPT, hẹn sáng 22/11']])});
  mt({'id': 'm3', 'propId': 'p3', 'roomId': 'p3-P203', 'box': null, 'tenantId': null, 'category': 'Nước', 'content': 'Vòi sen nhà tắm rò nước', 'detail': 'Phát hiện khi kiểm tra định kỳ, khớp nối vòi sen bị rỉ.', 'reporter': 'Nguyễn Văn Chánh (chủ nhà)', 'date': '2026-11-18', 'priority': 'Bình thường', 'status': 'new', 'source': 'owner', 'history': h([['2026-11-18T10:00', 'Chủ nhà tạo yêu cầu']])});
  mt({'id': 'm4', 'propId': 'p2', 'roomId': 'p2-P305', 'box': null, 'tenantId': tb('Dương Văn Lực')['id'], 'category': 'Cửa', 'content': 'Ổ khóa cửa phòng bị kẹt', 'detail': 'Ổ khóa cửa chính kẹt, phải xoay nhiều lần mới mở được. Sợ bị kẹt hẳn khi đi làm.', 'reporter': 'Dương Văn Lực', 'date': '2026-11-21', 'priority': 'Khẩn cấp', 'status': 'new', 'source': 'tenant', 'history': h([['2026-11-21T10:15', kh]])});
  mt({'id': 'm5', 'propId': 'p1', 'roomId': 'p1-P201', 'box': null, 'tenantId': null, 'category': 'Điện', 'content': 'Bóng đèn hành lang tầng 2 bị cháy', 'detail': '2 bóng LED ở hành lang trước P201.', 'reporter': 'Chị Hạnh (quản lý)', 'date': '2026-11-17', 'priority': 'Thấp', 'status': 'new', 'source': 'owner', 'history': h([['2026-11-17T18:30', 'Chủ nhà tạo yêu cầu']])});
  mt({'id': 'm6', 'propId': 'p2', 'roomId': 'p2-P201', 'box': null, 'tenantId': tb('Hoàng Minh Khoa')['id'], 'category': 'Wi-Fi', 'content': 'Wi-Fi rớt mạng', 'detail': 'Không vào được mạng từ sáng.', 'reporter': 'Hoàng Minh Khoa', 'date': '2026-10-26', 'priority': 'Cao', 'status': 'done', 'source': 'tenant', 'resolution': {'detail': 'Khởi động lại router, thay dây LAN từ modem lên tầng 2.', 'date': '2026-10-28', 'expense': 0, 'note': ''}, 'history': h([['2026-10-26T08:40', kh], ['2026-10-28T17:00', 'Đã xử lý: Khởi động lại router, thay dây LAN']])});
  mt({'id': 'm7', 'propId': 'p3', 'roomId': 'p3-P102', 'box': null, 'tenantId': tb('Trịnh Thị Yến')['id'], 'category': 'Máy giặt', 'content': 'Máy giặt không vắt', 'detail': 'Máy giặt chạy tới bước vắt thì báo lỗi E3.', 'reporter': 'Trịnh Thị Yến', 'date': '2026-11-14', 'priority': 'Bình thường', 'status': 'done', 'source': 'tenant', 'resolution': {'detail': 'Thay dây curoa máy giặt, kiểm tra lại cân bằng.', 'date': '2026-11-17', 'expense': 350000, 'note': 'Thợ Minh Phát'}, 'history': h([['2026-11-14T19:22', kh], ['2026-11-15T09:00', 'Chuyển sang Đang xử lý'], ['2026-11-17T15:30', 'Đã xử lý — chi phí 350.000đ']])});
  mt({'id': 'm8', 'propId': 'p1', 'roomId': 'p1-P101', 'box': null, 'tenantId': tb('Nguyễn Hoàng Phúc')['id'], 'category': 'Máy lạnh', 'content': 'Máy lạnh kêu to', 'detail': 'Máy lạnh kêu rè rè ban đêm.', 'reporter': 'Nguyễn Hoàng Phúc', 'date': '2026-10-10', 'priority': 'Bình thường', 'status': 'done', 'source': 'tenant', 'resolution': {'detail': 'Vệ sinh dàn lạnh, siết lại ốc quạt.', 'date': '2026-10-12', 'expense': 300000, 'note': ''}, 'history': h([['2026-10-10T22:05', kh], ['2026-10-12T10:30', 'Đã xử lý — chi phí 300.000đ']])});
  mt({'id': 'm9', 'propId': 'p2', 'roomId': 'p2-P102', 'box': null, 'tenantId': tb('Trần Văn Hùng')['id'], 'category': 'Nước', 'content': 'Bồn cầu rò nước', 'detail': 'Nước chảy liên tục trong bồn cầu.', 'reporter': 'Trần Văn Hùng', 'date': '2026-09-20', 'priority': 'Cao', 'status': 'done', 'source': 'tenant', 'resolution': {'detail': 'Thay bộ xả bồn cầu mới.', 'date': '2026-09-21', 'expense': 450000, 'note': ''}, 'history': h([['2026-09-20T07:50', kh], ['2026-09-21T16:00', 'Đã xử lý — chi phí 450.000đ']])});
  mt({'id': 'm10', 'propId': 'p2', 'roomId': 'p2-P201', 'box': null, 'tenantId': tb('Hoàng Minh Khoa')['id'], 'category': 'Tủ lạnh', 'content': 'Tủ lạnh không lạnh', 'detail': 'Tủ lạnh ngăn mát không lạnh, đồ ăn bị hư.', 'reporter': 'Hoàng Minh Khoa', 'date': '2026-08-15', 'priority': 'Cao', 'status': 'done', 'source': 'tenant', 'resolution': {'detail': 'Thay tủ lạnh mới.', 'date': '2026-08-17', 'expense': 1500000, 'note': 'Đổi từ tủ 90L lên tủ 125L'}, 'history': h([['2026-08-15T12:10', kh], ['2026-08-17T11:00', 'Đã xử lý — chi phí 1.500.000đ']])});

  d['complaints'] = [
    {'id': 'c1', 'tenantId': tb('Vũ Thị Thanh Hương')['id'], 'date': '2026-11-16', 'content': 'Bạn kế bên ồn', 'detail': 'Phòng P203 mở nhạc lớn sau 23h nhiều đêm liền.', 'priority': 'Bình thường', 'status': 'new', 'resolution': null},
    {'id': 'c2', 'tenantId': tb('Đỗ Ngọc Mai')['id'], 'date': '2026-11-12', 'content': 'Cô tạp vụ vệ sinh chưa sạch', 'detail': 'Nhà tắm tầng 2 có mùi, rác chưa được đổ buổi chiều.', 'priority': 'Thấp', 'status': 'done', 'resolution': {'detail': 'Đã nhắc cô tạp vụ, bổ sung ca vệ sinh buổi chiều.', 'date': '2026-11-13'}},
  ];
  d['violations'] = [
    {'id': 'vi1', 'tenantId': tb('Đặng Quốc Bảo')['id'], 'date': '2026-09-14', 'content': 'Về sau 23h30 không báo trước, làm ồn khu box', 'handling': 'Nhắc nhở lần 1', 'note': ''},
    {'id': 'vi2', 'tenantId': tb('Đặng Quốc Bảo')['id'], 'date': '2026-10-30', 'content': 'Hút thuốc trong phòng ngủ chung', 'handling': 'Phạt 200.000đ, ký cam kết', 'note': 'Đã đóng phạt tiền mặt'},
    {'id': 'vi3', 'tenantId': tb('Mai Xuân Trường')['id'], 'date': '2026-08-02', 'content': 'Để xe máy chắn lối thoát hiểm', 'handling': 'Nhắc nhở', 'note': ''},
  ];
  d['inventory'] = [
    {'id': 'k1', 'name': 'Máy lạnh Panasonic 1HP (dự phòng)', 'qty': 1, 'condition': 'Tốt', 'location': 'Kho tầng trệt — Sleepbox Gò Vấp', 'note': 'Tháo từ P201 cũ, đã vệ sinh'},
    {'id': 'k2', 'name': 'Router TP-Link Archer C6', 'qty': 2, 'condition': 'Mới', 'location': 'Kho — Trọ Bình Thạnh', 'note': ''},
    {'id': 'k3', 'name': 'Bóng đèn LED 18W', 'qty': 24, 'condition': 'Mới', 'location': 'Kho — Trọ Bình Thạnh', 'note': ''},
    {'id': 'k4', 'name': 'Ổ khóa Việt Tiệp', 'qty': 3, 'condition': 'Mới', 'location': 'Kho — Nhà cho thuê Thủ Đức', 'note': 'Kèm 3 chìa/ổ'},
    {'id': 'k5', 'name': 'Bộ xả bồn cầu Inax', 'qty': 2, 'condition': 'Mới', 'location': 'Kho — Trọ Bình Thạnh', 'note': ''},
    {'id': 'k6', 'name': 'Nệm sleepbox 90×190', 'qty': 3, 'condition': 'Đã qua sử dụng', 'location': 'Kho tầng trệt — Sleepbox Gò Vấp', 'note': 'Đã giặt bọc'},
    {'id': 'k7', 'name': 'Dây curoa máy giặt', 'qty': 1, 'condition': 'Mới', 'location': 'Kho — Nhà cho thuê Thủ Đức', 'note': ''},
    {'id': 'k8', 'name': 'Quạt treo tường Senko', 'qty': 2, 'condition': 'Cần sửa', 'location': 'Kho tầng trệt — Sleepbox Gò Vấp', 'note': '1 cái gãy cánh'},
  ];

  final overdueInv = invoices.where((x) => x['period'] == '2026-10' && x['status'] == 'sent').cast<J>().toList();
  (d['reminders'] as List).add({'id': 'rm1', 'time': '2026-11-21T09:00', 'items': [for (final x in overdueInv) {'tenantId': x['tenantId'], 'invoiceId': x['id'], 'amount': invTotal(x)}]});

  final gv = tenants.where((x) => x['propId'] == 'p1').map((x) => x['id']).toList();
  d['broadcasts'] = [
    {'id': 'bc1', 'title': 'Lịch cúp nước ngày 23/11', 'content': 'Chủ nhật 23/11 từ 8h đến 12h tòa nhà tạm ngưng cấp nước để vệ sinh bồn chứa. Mọi người vui lòng trữ nước trước. Cảm ơn cả nhà!', 'target': {'mode': 'prop', 'propIds': ['p1'], 'roomIds': <dynamic>[], 'tenantIds': <dynamic>[]}, 'recipients': gv, 'status': 'sent', 'createdAt': '2026-11-18T18:40', 'scheduledAt': null, 'sentAt': '2026-11-18T19:00'},
    {'id': 'bc2', 'title': 'Phun thuốc diệt côn trùng', 'content': 'Sáng thứ Bảy 28/11 sẽ phun thuốc muỗi, gián toàn bộ khu nhà từ 9h–11h. Mọi người đóng cửa phòng, cất đồ ăn và ra khỏi phòng trong thời gian này.', 'target': {'mode': 'all', 'propIds': <dynamic>[], 'roomIds': <dynamic>[], 'tenantIds': <dynamic>[]}, 'recipients': <dynamic>[], 'status': 'scheduled', 'createdAt': '2026-11-21T10:30', 'scheduledAt': '2026-11-27T19:00', 'sentAt': null},
    {'id': 'bc3', 'title': 'Nhắc nhở giữ trật tự sau 23h', 'content': 'Gần đây có phản ánh về tiếng ồn vào ban đêm. Mọi người vui lòng giữ trật tự sau 23h để không ảnh hưởng phòng bên cạnh.', 'target': {'mode': 'prop', 'propIds': ['p2'], 'roomIds': <dynamic>[], 'tenantIds': <dynamic>[]}, 'recipients': <dynamic>[], 'status': 'draft', 'createdAt': '2026-11-21T14:00', 'scheduledAt': null, 'sentAt': null},
  ];

  (d['anon'] as List).add({'id': 'an1', 'propId': 'p1', 'roomId': 'p1-P102', 'fromTenantId': tb('Võ Thanh Tâm')['id'], 'toTenantId': tb('Đặng Quốc Bảo')['id'], 'content': 'Bạn ơi sau 0h nhớ tắt đèn đọc sách và nói chuyện điện thoại nhỏ lại giúp mình nhé, mọi người cần ngủ. Cảm ơn bạn!', 'time': '2026-11-15T23:40'});

  final msgs = d['messages'] as List;
  void msg(String n, String from, String text, String time) => msgs.add({'id': uid('ms'), 'tenantId': tb(n)['id'], 'from': from, 'text': text, 'time': time});
  msg('Lê Minh Tuấn', 'tenant', 'Anh Chánh ơi, cuối tuần này em có người nhà lên ở ké 1 đêm được không anh?', '2026-11-18T20:12');
  msg('Lê Minh Tuấn', 'owner', 'Được em, nhớ báo bạn cùng phòng và đăng ký xe ở bảo vệ nha. Chỉ 1 đêm thôi nhé.', '2026-11-18T20:30');
  msg('Lê Minh Tuấn', 'tenant', 'Dạ em cảm ơn anh 🙏', '2026-11-18T20:31');
  msg('Lê Minh Tuấn', 'system', 'Hóa đơn T11/2026 đã được thanh toán qua chuyển khoản.', '2026-11-21T17:42');
  msg('Hoàng Minh Khoa', 'tenant', 'Anh ơi Wi-Fi phòng em tối nào cũng rớt, em làm việc online nên hơi căng ạ.', '2026-11-20T14:25');
  msg('Hoàng Minh Khoa', 'owner', 'Anh đã gọi bên FPT rồi, sáng 22/11 kỹ thuật qua kiểm tra. Tạm thời em dùng dây LAN ở cổng phía cửa sổ nhé.', '2026-11-20T16:08');
  msg('Kiều Minh Quân', 'owner', 'Chào Quân, hóa đơn tháng 10 đã quá hạn từ 05/11. Em sắp xếp thanh toán giúp anh nhé.', '2026-11-21T09:02');
  msg('Kiều Minh Quân', 'tenant', 'Dạ em xin lỗi anh, cuối tuần này em chuyển khoản luôn tháng 10 ạ.', '2026-11-21T12:40');
  msg('Đặng Quốc Bảo', 'tenant', 'Anh ơi máy lạnh phòng 102 chảy nước xuống chỗ box em.', '2026-11-19T21:16');

  final tn = d['tnotifs'] as List;
  for (final x in invoices.where((x) => x['sentAt'] != null)) {
    tn.add({'id': uid('tn'), 'tenantId': x['tenantId'], 'time': x['sentAt'], 'type': 'invoice', 'title': 'Hóa đơn ${fmtYM(x['period'])}', 'content': 'Hóa đơn kỳ ${fmtYM(x['period'])}: ${money(invTotal(x))}. Hạn thanh toán ${fmtDate(x['due'])}.', 'ref': {'kind': 'invoice', 'id': x['id']}, 'read': x['period'] == '2026-10'});
  }
  for (final x in overdueInv) {
    tn.add({'id': uid('tn'), 'tenantId': x['tenantId'], 'time': '2026-11-21T09:00', 'type': 'reminder', 'title': 'Nhắc thanh toán quá hạn', 'content': 'Hóa đơn ${fmtYM(x['period'])} (${money(invTotal(x))}) đã quá hạn từ ${fmtDate(x['due'])}. Vui lòng thanh toán sớm.', 'ref': {'kind': 'invoice', 'id': x['id']}, 'read': false});
  }
  final bc1 = (d['broadcasts'] as List)[0];
  for (final id in gv) {
    tn.add({'id': uid('tn'), 'tenantId': id, 'time': '2026-11-18T19:00', 'type': 'announce', 'title': bc1['title'], 'content': bc1['content'], 'ref': {'kind': 'broadcast', 'id': 'bc1'}, 'read': false});
  }
  for (final m in maint.where((m) => m['tenantId'] != null)) {
    if (m['status'] == 'doing') {
      tn.add({'id': uid('tn'), 'tenantId': m['tenantId'], 'time': '2026-11-20T16:05', 'type': 'maint', 'title': 'Yêu cầu đang được xử lý', 'content': '${m['content']} — đã liên hệ kỹ thuật FPT, hẹn sáng 22/11.', 'ref': {'kind': 'maint', 'id': m['id']}, 'read': false});
    }
    if (m['status'] == 'done') {
      tn.add({'id': uid('tn'), 'tenantId': m['tenantId'], 'time': '${m['resolution']['date']}T17:00', 'type': 'maint', 'title': 'Yêu cầu đã được xử lý', 'content': '${m['content']}: ${m['resolution']['detail']}', 'ref': {'kind': 'maint', 'id': m['id']}, 'read': true});
    }
  }
  tn.add({'id': uid('tn'), 'tenantId': tb('Đặng Quốc Bảo')['id'], 'time': '2026-11-15T23:40', 'type': 'anon', 'title': 'Nhắc nhở từ bạn cùng phòng', 'content': (d['anon'] as List)[0]['content'], 'ref': {'kind': 'anon', 'id': 'an1'}, 'read': false});

  final nf = d['notifs'] as List;
  void n(String time, String type, String title, String text, J ref, [String? propId, String? tenantId]) =>
      nf.add({'id': uid('n'), 'time': time, 'type': type, 'title': title, 'text': text, 'ref': ref, 'propId': propId, 'tenantId': tenantId, 'read': true});
  String invOf(String nm, String p) => invoices.firstWhere((x) => x['tenantId'] == tb(nm)['id'] && x['period'] == p)['id'];
  String tid(String nm) => tb(nm)['id'];
  n('2026-11-21T17:42', 'payment', 'Thanh toán hóa đơn', 'Sleepbox Gò Vấp Box 102B đã thanh toán hóa đơn T11/2026.', {'kind': 'invoice', 'id': invOf('Lê Minh Tuấn', '2026-11')}, 'p1', tid('Lê Minh Tuấn'));
  n('2026-11-21T12:20', 'payment', 'Thanh toán hóa đơn', 'Nhà cho thuê Thủ Đức P101 đã thanh toán hóa đơn T11/2026.', {'kind': 'invoice', 'id': invOf('Nguyễn Văn Sơn', '2026-11')}, 'p3', tid('Nguyễn Văn Sơn'));
  n('2026-11-21T10:15', 'maint', 'Yêu cầu bảo trì mới', 'Trọ Bình Thạnh P305 — Ổ khóa cửa phòng bị kẹt (Khẩn cấp).', {'kind': 'maint', 'id': 'm4'}, 'p2', tid('Dương Văn Lực'));
  n('2026-11-21T09:30', 'payment', 'Xác nhận tiền mặt', 'Đã xác nhận tiền mặt Trọ Bình Thạnh P101 — hóa đơn T11/2026.', {'kind': 'invoice', 'id': invOf('Nguyễn Thị Lan', '2026-11')}, 'p2', tid('Nguyễn Thị Lan'));
  n('2026-11-21T09:00', 'reminder', 'Nhắc nhở quá hạn', 'Đã gửi thông báo nhắc nhở quá hạn thanh toán cho ${overdueInv.length} khách.', {'kind': 'reminder', 'id': 'rm1'});
  n('2026-11-20T19:00', 'invoice', 'Đã gửi hóa đơn', 'Đã gửi ${(bT11['invoiceIds'] as List).length} hóa đơn kỳ T11/2026.', {'kind': 'batch', 'id': 'b2'});
  n('2026-11-20T14:20', 'maint', 'Yêu cầu bảo trì mới', 'Trọ Bình Thạnh P201 — Wi-Fi rớt mạng.', {'kind': 'maint', 'id': 'm2'}, 'p2', tid('Hoàng Minh Khoa'));
  n('2026-11-20T08:30', 'expense', 'Chi phí cố định', 'Đã đóng tiền nước Sleepbox Gò Vấp tháng 11/2026.', {'kind': 'fixed', 'propId': 'p1', 'ym': '2026-11', 'cat': 'nuoc'}, 'p1');
  n('2026-11-19T21:14', 'maint', 'Yêu cầu bảo trì mới', 'Sleepbox Gò Vấp P102 — Máy lạnh chảy nước (Box 102C).', {'kind': 'maint', 'id': 'm1'}, 'p1', tid('Đặng Quốc Bảo'));
  n('2026-11-18T19:00', 'broadcast', 'Đã gửi thông báo', 'Đã gửi "Lịch cúp nước ngày 23/11" tới ${gv.length} khách Sleepbox Gò Vấp.', {'kind': 'broadcast', 'id': 'bc1'}, 'p1');
  n('2026-11-17T15:30', 'maint', 'Đã xử lý bảo trì', 'Đã xử lý Nhà cho thuê Thủ Đức P102 — Máy giặt không vắt.', {'kind': 'maint', 'id': 'm7'}, 'p3');
  n('2026-11-01T10:20', 'tenant', 'Khách mới', 'Đã tạo hồ sơ và gửi lời mời cho Phan Khánh Vy — Sleepbox Gò Vấp Box 201F.', {'kind': 'tenant', 'id': tid('Phan Khánh Vy')}, 'p1', tid('Phan Khánh Vy'));
  n('2026-10-28T17:00', 'maint', 'Đã xử lý bảo trì', 'Đã xử lý Trọ Bình Thạnh P201 — Wi-Fi rớt mạng.', {'kind': 'maint', 'id': 'm6'}, 'p2');
  n('2026-10-25T20:00', 'invoice', 'Đã gửi hóa đơn', 'Đã gửi ${(bT10['invoiceIds'] as List).length} hóa đơn kỳ T10/2026.', {'kind': 'batch', 'id': 'b1'});
  return d;
}
