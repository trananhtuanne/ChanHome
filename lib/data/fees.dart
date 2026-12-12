// Phí theo từng khách & phí mặc định theo nhà – chuyển từ 20_fees.js và 12_properties.js (ChanHome v7).
import '../core/util.dart';
import 'store.dart';

const feeDefaults = {
  'tro': {'elecPrice': 3800, 'elecFlat': 0, 'water': 100000, 'wifi': 100000, 'otherLabel': 'Phí rác', 'otherAmount': 20000},
  'nha': {'elecPrice': 3500, 'elecFlat': 0, 'water': 100000, 'wifi': 120000, 'otherLabel': '', 'otherAmount': 0},
  'sleepbox': {'elecPrice': 0, 'elecFlat': 150000, 'water': 50000, 'wifi': 50000, 'otherLabel': 'Phí vệ sinh chung', 'otherAmount': 50000},
};

Map propFees(J p) =>
    (p['fees'] as Map?) ??
    (p['id'] == 'p1'
        ? feeDefaults['sleepbox']!
        : p['id'] == 'p2'
            ? feeDefaults['tro']!
            : p['id'] == 'p3'
                ? const {'elecPrice': 3500, 'elecFlat': 0, 'water': 100000, 'wifi': 120000, 'otherLabel': 'Phí gửi xe (nếu có xe)', 'otherAmount': 100000}
                : (feeDefaults[p['type']] ?? feeDefaults['tro']!));

bool unitIsBox(String? u) => u != null && u.split('|').length > 1 && u.split('|')[1].isNotEmpty;

/// Phí khách cũ suy ra từ cài đặt nhà trước đây.
J legacyFees(J t) {
  final p = prop(t['propId']);
  if (p == null) return {'on': false};
  final sleep = p['type'] == 'sleepbox';
  final fe = propFees(p);
  num n(dynamic v) => toNum(v);
  final o = <String, dynamic>{
    'on': true, 'elecMode': sleep ? 'flat' : 'meter',
    'elecPrice': sleep ? 0 : (n(fe['elecPrice']) > 0 ? n(fe['elecPrice']) : elecPriceOf(p['id'])),
    'elecFlat': sleep ? (n(fe['elecFlat']) > 0 ? n(fe['elecFlat']) : 150000) : 0,
    'water': sleep ? (n(fe['water']) > 0 ? n(fe['water']) : 50000) : n(t['people'] ?? 1) * (n(fe['water']) > 0 ? n(fe['water']) : 100000),
    'wifi': n(fe['wifi']) > 0 ? n(fe['wifi']) : (sleep ? 50000 : p['id'] == 'p2' ? 100000 : 120000),
    'service': 0, 'parking': 0, 'otherLabel': '', 'otherAmount': 0,
  };
  if ((fe['otherLabel'] ?? '') != '' && n(fe['otherAmount']) > 0) {
    o['otherLabel'] = fe['otherLabel'];
    o['otherAmount'] = n(fe['otherAmount']);
  } else if (p['fees'] == null) {
    if (sleep) {
      o['service'] = 50000;
    } else if (p['id'] == 'p2') {
      o['otherLabel'] = 'Phí rác';
      o['otherAmount'] = 20000;
    } else if ((t['plate'] ?? '') != '') {
      o['parking'] = 100000;
    }
  }
  return o;
}

bool migrateTenantFees() {
  var ch = false;
  for (final t in L('tenants')) {
    if (t['fees'] == null) {
      t['fees'] = legacyFees(t);
      ch = true;
    }
  }
  return ch;
}

/// Các dòng phí hiển thị trên hồ sơ (mục 0đ bị ẩn).
List<(String, String)> feeLines(Map? f) {
  if (f == null || f['on'] != true) return [];
  final out = <(String, String)>[];
  final flat = f['elecMode'] == 'flat';
  if (flat ? toNum(f['elecFlat']) > 0 : toNum(f['elecPrice']) > 0) {
    out.add(('Điện', flat ? '${money(f['elecFlat'])}/tháng (trọn gói)' : '${money(f['elecPrice'])}/kWh'));
  }
  for (final k in const [('water', 'Nước'), ('wifi', 'Wi‑Fi'), ('service', 'Phí dịch vụ'), ('parking', 'Gửi xe')]) {
    if (toNum(f[k.$1]) > 0) out.add((k.$2, '${money(f[k.$1])}/tháng'));
  }
  if ((f['otherLabel'] ?? '') != '' && toNum(f['otherAmount']) > 0) out.add((f['otherLabel'], '${money(f['otherAmount'])}/tháng'));
  return out;
}

/// Điền form phí cho khách (mới hoặc đang sửa).
void feeFormInit(Map<String, dynamic> f, J? t) {
  var F = t?['fees'] as Map?;
  if (F == null) {
    final bx = unitIsBox(f['unit']);
    final same = L('tenants').where((x) => x['status'] == 'active' && x['propId'] == f['propId'] && ((x['box'] ?? '') != '') == bx && x['fees']?['on'] == true).toList();
    F = same.isNotEmpty ? {...same.last['fees']} : (bx ? {'on': false, 'elecMode': 'flat'} : {'on': true, 'elecMode': 'meter'});
  }
  String fm(dynamic v) => toNum(v) > 0 ? fmtNum(v) : '';
  f['_feeKind'] = unitIsBox(f['unit']) ? 'box' : 'room';
  f.addAll({
    'feeOn': F['on'] == true ? 'yes' : 'no', 'feeMode': F['elecMode'] ?? 'meter',
    'fElec': F['elecMode'] == 'flat' ? fm(F['elecFlat']) : fm(F['elecPrice']),
    'fWater': fm(F['water']), 'fWifi': fm(F['wifi']), 'fService': fm(F['service']), 'fParking': fm(F['parking']),
    'fOtherLabel': F['otherLabel'] ?? '', 'fOther': fm(F['otherAmount']),
  });
}

J feesFromForm(Map f) {
  if (f['feeOn'] != 'yes') return {'on': false};
  final flat = unitIsBox(f['unit']) || f['feeMode'] == 'flat';
  int n(String k) => parseMoney(f[k]);
  return {
    'on': true, 'elecMode': flat ? 'flat' : 'meter', 'elecPrice': flat ? 0 : n('fElec'), 'elecFlat': flat ? n('fElec') : 0,
    'water': n('fWater'), 'wifi': n('fWifi'), 'service': n('fService'), 'parking': n('fParking'),
    'otherLabel': n('fOther') > 0 ? ((f['fOtherLabel'] ?? '').toString().trim().isEmpty ? 'Khoản khác' : f['fOtherLabel'].toString().trim()) : '',
    'otherAmount': n('fOther'),
  };
}

/* ---------- nhà & phòng ---------- */
bool propHasData(String pid) =>
    L('tenants').any((t) => t['propId'] == pid && t['status'] != 'deleted') ||
    L('invoices').any((x) => x['propId'] == pid) ||
    L('varExp').any((e) => e['propId'] == pid) ||
    L('maint').any((m) => m['propId'] == pid) ||
    ((db['fixed'][pid] as Map?)?.isNotEmpty ?? false);

bool roomHasData(String rid) =>
    L('tenants').any((t) => t['roomId'] == rid && t['status'] != 'deleted') ||
    L('invoices').any((x) => x['roomId'] == rid) ||
    L('maint').any((m) => m['roomId'] == rid) ||
    L('varExp').any((e) => e['roomId'] == rid);

List<J> genRooms({required int floors, required int perFloor, required int startFloor, int boxes = 0, String prefix = 'P'}) => [
      for (var f = startFloor; f < startFloor + floors; f++)
        for (var n = 1; n <= perFloor; n++)
          () {
            final num = '$f${'$n'.padLeft(2, '0')}';
            return <String, dynamic>{'code': '$prefix$num', 'floor': f, 'price': 0, 'boxes': boxes > 0 ? [for (var i = 0; i < boxes; i++) '$num${String.fromCharCode(65 + i)}'] : null};
          }(),
    ];

void propRecalcType(J pr) {
  final rs = roomsOf(pr['id']);
  final bx = rs.where((r) => (r['boxes'] as List?)?.isNotEmpty ?? false).length;
  pr['type'] = rs.isEmpty ? (pr['type'] ?? 'tro') : bx == rs.length ? 'sleepbox' : bx > 0 ? 'mixed' : (pr['type'] == 'nha' ? 'nha' : 'tro');
}

/// Phòng có bật nhắc nhở ẩn danh không.
bool roomAnon(J? r) {
  if (r == null) return false;
  if (r['anon'] != null) return r['anon'] == true;
  final p = prop(r['propId']);
  return p != null && p['anonEnabled'] == true && ((r['boxes'] as List?)?.isNotEmpty ?? false);
}

/// Dãy mã box: 101A → 101F hoặc B01 → B08.
List<String>? boxRange(String a, String b) {
  a = a.trim().toUpperCase();
  b = b.trim().toUpperCase();
  final re = RegExp(r'^(.*?)([A-Z]|\d+)$');
  final ma = re.firstMatch(a), mb = re.firstMatch(b);
  if (ma == null || mb == null || ma[1] != mb[1]) return null;
  final pre = ma[1]!, x = ma[2]!, y = mb[2]!;
  final out = <String>[];
  if (RegExp(r'^[A-Z]$').hasMatch(x) && RegExp(r'^[A-Z]$').hasMatch(y)) {
    for (var c = x.codeUnitAt(0); c <= y.codeUnitAt(0); c++) {
      out.add('$pre${String.fromCharCode(c)}');
    }
  } else if (RegExp(r'^\d+$').hasMatch(x) && RegExp(r'^\d+$').hasMatch(y)) {
    for (var i = int.parse(x); i <= int.parse(y); i++) {
      out.add('$pre${'$i'.padLeft(x.length, '0')}');
    }
  } else {
    return null;
  }
  return out.isNotEmpty && out.length <= 50 ? out : null;
}
