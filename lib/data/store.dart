// Kho dữ liệu & nghiệp vụ – chuyển từ src/03_store.js.
// Dữ liệu lưu dạng Map JSON giống hệt bản HTML, ghi vào SharedPreferences.
import 'dart:async';
import 'dart:math' as math;
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart' show sha256;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/build_flags.dart';

import '../core/i18n.dart';
import '../core/util.dart';
import '../core/vietqr.dart';
import 'seed.dart';
import 'sheets_sync.dart';
import 'fees.dart';
import 'renewal.dart';
import '../screens/pm.dart' show seedPM, pmTick;
import '../screens/storage.dart' show seedVideos;

export 'seed.dart';

const storeKey = 'chanhome.v3';
const sessionKey = 'chanhome.session';

late J db;
SharedPreferences? _prefs;

bool sLt(dynamic a, dynamic b) => a.toString().compareTo(b.toString()) < 0;
bool sLe(dynamic a, dynamic b) => a.toString().compareTo(b.toString()) <= 0;

List<J> L(dynamic key) => (db[key] as List).cast<J>();

/// Trạng thái toàn cục: phiên đăng nhập + thông báo khi dữ liệu đổi.
class Store extends ChangeNotifier {
  Store._();
  static final Store i = Store._();
  J? session; // {role:'owner'} | {role:'tenant', id, v: codeVer}
  bool langTouched = false;
  /// 'auto' (laptop khi màn rộng) hoặc 'phone'.
  String viewPref = 'auto';
  void setViewPref(String v) {
    viewPref = v;
    _prefs?.setString('chanhome.view', v);
    notifyListeners();
  }
  /// Thông báo hiện ở màn đăng nhập sau khi phiên bị kết thúc.
  String? authMsg, authMsgType;
  Timer? _ticker;
  void Function(String msg)? onToast;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    try {
      final s = _prefs!.getString(storeKey);
      if (s != null) {
        final d = jsonDecode(s);
        if (d is Map && d['version'] == 3) {
          db = d.cast<String, dynamic>();
        } else {
          db = buildSeed();
        }
      } else {
        db = buildSeed();
      }
    } catch (_) {
      db = buildSeed();
    }
    migrateV7();
    I18n.lang = _prefs!.getString('chanhome.lang') ?? 'vi';
    viewPref = _prefs!.getString('chanhome.view') ?? 'auto';
    try {
      final ss = _prefs!.getString(sessionKey);
      if (ss != null) session = (jsonDecode(ss) as Map).cast<String, dynamic>();
      if (session?['role'] == 'tenant') {
        final t = tenant(session!['id']);
        if (t == null || t['status'] != 'active' || (session!['v'] != null && session!['v'] != t['account']?['codeVer'])) session = null;
      }
    } catch (_) {}
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 15), (_) => tick());
    tick(silent: true);
    await SheetsSync.i.init();
    if (SheetsSync.i.configured && SheetsSync.i.auto) {
      try {
        await SheetsSync.i.sync(silent: true).timeout(const Duration(seconds: 12));
      } catch (_) {}
    }
  }

  /// Ghi ngay xuống máy (không chờ).
  void saveNow() {
    try {
      _prefs?.setString(storeKey, jsonEncode(db));
    } catch (_) {}
  }

  /// Sau khi tải dữ liệu từ Google Sheets về.
  void afterExternalLoad() {
    saveNow();
    if (session?['role'] == 'tenant' && tenant(session!['id']) == null) session = null;
    notifyListeners();
  }

  void loadSeedForTest() {
    db = buildSeed();
    migrateV7(fresh: true);
  }

  Timer? _saveTimer;
  void commit() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 250), () {
      try {
        _prefs?.setString(storeKey, jsonEncode(db));
      } catch (_) {}
    });
    SheetsSync.i.onLocalChange();
    notifyListeners();
  }

  /// Đổi ngôn ngữ (vi/en) – lưu cho máy và cho hồ sơ khách.
  void setLang(String l) {
    I18n.lang = l;
    _prefs?.setString('chanhome.lang', l);
    if (session?['role'] == 'tenant') {
      final t = tenant(session!['id']);
      if (t != null) t['lang'] = l;
      commit();
    }
    notifyListeners();
  }

  void setSession(J? s, {bool remember = true}) {
    session = s;
    if (s == null || !remember) {
      _prefs?.remove(sessionKey);
    } else {
      _prefs?.setString(sessionKey, jsonEncode(s));
    }
    notifyListeners();
  }

  void reset() {
    db = buildSeed();
    migrateV7(fresh: true);
    _prefs?.remove(storeKey);
    commit();
  }


  void tick({bool silent = false}) {
    var changed = false;
    if (pmTick()) changed = true;
    if (renewTick()) changed = true;
    final n = nowStr();
    for (final b in L('batches').where((b) => b['status'] == 'scheduled' && sLe(b['scheduledAt'], n)).toList()) {
      sendBatch(b);
      changed = true;
    }
    for (final b in L('broadcasts').where((b) => b['status'] == 'scheduled' && sLe(b['scheduledAt'], n)).toList()) {
      sendBroadcast(b);
      changed = true;
    }
    if (changed) {
      commit();
      if (!silent) onToast?.call('Đã tự động gửi mục đã lên lịch');
    }
  }
}

void commit() => Store.i.commit();

/// Nâng cấp dữ liệu lên v7 (chạy khi mở app và sau khi nạp dữ liệu mẫu).
void migrateV7({bool fresh = false}) {
  // nội dung CK của hóa đơn đã gửi giữ nguyên như khách đã nhận
  for (final x in L('invoices')) {
    if (['sent', 'paid'].contains(x['status']) && (x['payContent'] ?? '') == '') x['payContent'] = invContentLegacy(x);
  }
  // mã đăng nhập 6 số cho khách
  for (final t in L('tenants')) {
    final a = (t['account'] ??= <String, dynamic>{}) as Map;
    if ((a['code'] ?? '') == '') {
      a['code'] = genLoginCode();
      a['codeAt'] = nowStr();
      a['codeVer'] = 1;
    }
    t['email'] ??= '';
    t['nationality'] ??= 'vn';
  }
  // bản dùng thử: 1 khách mẫu đã có mật khẩu (để thử đăng nhập bằng mật khẩu)
  if (kDemoMode && db['demoPwSeeded'] != true) {
    final t = L('tenants').cast<J?>().firstWhere((x) => x!['phone'] == '0938214567' && x['name'] == 'Lê Minh Tuấn', orElse: () => null);
    if (t != null && !tenantHasPw(t)) {
      t['account']['pwHash'] = pwHashOf(t, demoTenantPw);
      t['account']['pwAt'] = '2026-11-20T08:10';
    }
    db['demoPwSeeded'] = true;
  }
  seedPM();
  pmTick();
  seedRenewDemo();
  renewTick();
  seedVideos();
  migrateTenantFees();
  if (db['ownerReadInit'] != true) {
    for (final n in L('notifs')) {
      n['read'] = true;
    }
    db['ownerReadInit'] = true;
  }
}

/// Mã đăng nhập 6 số, không trùng với khách khác.
String genLoginCode() {
  final r = math.Random();
  String c;
  do {
    c = '${100000 + r.nextInt(900000)}';
  } while (L('tenants').any((t) => t['account']?['code'] == c));
  return c;
}

/* ---------- tài khoản khách: mật khẩu + mã kích hoạt dùng 1 lần ---------- */
/// Mật khẩu khách mẫu (chỉ bản dùng thử).
const demoTenantPw = '123456';

/// Băm mật khẩu khách (SHA-256, kèm mã khách) — trên máy và trên Google Sheet không lưu mật khẩu thật.
String pwHashOf(J t, String pw) => sha256.convert(utf8.encode('chanhome|${t['id']}|$pw')).toString();
bool tenantHasPw(J? t) => ('${t?['account']?['pwHash'] ?? ''}').isNotEmpty;
bool checkTenantPw(J t, String pw) => tenantHasPw(t) && t['account']['pwHash'] == pwHashOf(t, pw);

/// Cấp mã mới cho khách (mã cũ hết hiệu lực ngay). Không đăng xuất khách, không xóa mật khẩu:
/// khách dùng mã này để kích hoạt lần đầu hoặc đặt lại khi quên mật khẩu.
String issueLoginCode(J t) {
  final a = Map<String, dynamic>.from((t['account'] as Map?) ?? {});
  a.addAll({'code': genLoginCode(), 'codeAt': nowStr(), 'fails': 0, 'lockUntil': null, 'resetReq': null});
  a['codeVer'] ??= 1;
  t['account'] = a;
  return a['code'];
}

/// Khách đã nhập đúng mã → đặt mật khẩu mới. Mã vừa dùng hết hiệu lực (đổi sang mã mới),
/// các thiết bị khác đang đăng nhập tài khoản này bị đăng xuất.
void setTenantPwWithCode(J t, String pw) {
  final a = Map<String, dynamic>.from((t['account'] as Map?) ?? {});
  t['account'] = a;
  a.addAll({
    'pwHash': pwHashOf(t, pw),
    'pwAt': nowStr(),
    'code': genLoginCode(),
    'codeAt': nowStr(),
    'codeVer': toNum(a['codeVer']).toInt() + 1,
    'fails': 0,
    'lockUntil': null,
    'resetReq': null,
    'activated': true,
    'lastLogin': nowStr(),
  });
}

/// Khách tự đổi mật khẩu khi đang đăng nhập (biết mật khẩu cũ).
void changeTenantPw(J t, String pw) {
  final a = Map<String, dynamic>.from((t['account'] as Map?) ?? {});
  a.addAll({'pwHash': pwHashOf(t, pw), 'pwAt': nowStr()});
  t['account'] = a;
}

String loginCodeMsg(J t) {
  final first = !tenantHasPw(t);
  return 'Chào ${t['name']}, ${first ? 'bạn đã được thêm vào ChanHome' : 'đây là mã đặt lại mật khẩu ChanHome của bạn'} — ${propName(t['propId'])}, ${unitFull(t['roomId'], t['box'])}.\n'
      '• Tài khoản: ${t['phone']}${(t['email'] ?? '') != '' ? ' (hoặc Gmail ${t['email']})' : ''}\n'
      '• Mã ${first ? 'kích hoạt' : 'đặt lại'}: ${t['account']['code']} (chỉ dùng 1 lần)\n'
      '${first ? 'Mở app ChanHome → nhập số điện thoại → nhập mã → tạo mật khẩu của bạn.' : 'Mở app ChanHome → nhập số điện thoại → “Quên mật khẩu?” → nhập mã → tạo mật khẩu mới.'}\n'
      'Không chia sẻ mã này cho người khác.';
}

/* ---------- tra cứu ---------- */
J? _find(String key, dynamic id) {
  for (final x in L(key)) {
    if (x['id'] == id) return x;
  }
  return null;
}

J? prop(dynamic id) => _find('properties', id);
J? room(dynamic id) => _find('rooms', id);
J? tenant(dynamic id) => _find('tenants', id);
J? invoice(dynamic id) => _find('invoices', id);
J? batch(dynamic id) => _find('batches', id);
J? maintById(dynamic id) => _find('maint', id);
List<J> activeTenants() => L('tenants').where((t) => t['status'] == 'active').toList();
List<J> roomsOf(String? pid) => L('rooms').where((r) => pid == null || pid == 'all' || r['propId'] == pid).toList();
int propUnitsOf(J d, String? pid) => sumOf<dynamic>(
        (d['rooms'] as List).where((r) => pid == null || pid == 'all' || r['propId'] == pid),
        (r) => r['boxes'] != null ? (r['boxes'] as List).length : 1)
    .toInt();
int propUnits(String? pid) => propUnitsOf(db, pid);
bool isBoxProp(dynamic pid) => prop(pid)?['type'] == 'sleepbox';
String propName(dynamic pid) => prop(pid)?['name'] ?? '—';

String unitCode(dynamic roomId, [dynamic box]) {
  final r = room(roomId);
  return box != null && box != '' ? 'Box $box' : (r != null ? r['code'] : '—');
}

String unitFull(dynamic roomId, [dynamic box]) {
  final r = room(roomId);
  if (r == null) return '—';
  return r['code'] + (box != null && box != '' ? ' · Box $box' : '');
}

String placeLabel(dynamic roomId, [dynamic box]) {
  final r = room(roomId);
  if (r == null) return '—';
  return '${propName(r['propId'])} · ${unitFull(roomId, box)}';
}

List<J> tenantsInRoom(dynamic roomId) => activeTenants().where((t) => t['roomId'] == roomId).toList();

bool isUnitFree(dynamic roomId, dynamic box, [dynamic exceptTenantId]) {
  final r = room(roomId);
  if (r == null) return false;
  final occ = activeTenants().where((t) => t['roomId'] == roomId && t['id'] != exceptTenantId);
  if (r['boxes'] != null) return box != null ? !occ.any((t) => t['box'] == box) : false;
  return occ.length < (r['maxTenants'] ?? 1);
}

List<J> freeUnits(String? pid, [dynamic exceptTenantId]) {
  final out = <J>[];
  for (final r in roomsOf(pid)) {
    if (r['boxes'] != null) {
      for (final b in r['boxes'] as List) {
        if (isUnitFree(r['id'], b, exceptTenantId)) out.add({'roomId': r['id'], 'box': b});
      }
    } else if (isUnitFree(r['id'], null, exceptTenantId)) {
      out.add({'roomId': r['id'], 'box': null});
    }
  }
  return out;
}

String contractEnd(J t) => (t['endDate'] ?? '').toString().isNotEmpty ? t['endDate'] : addMonths(t['moveIn'], toNum(t['months']).toInt());
void extendContract(J t, int add) {
  t['months'] = toNum(t['months']).toInt() + add;
  if ((t['endDate'] ?? '').toString().isNotEmpty) t['endDate'] = addMonths(t['endDate'], add);
}

const propTypes = [('tro', 'Nhà trọ (phòng riêng)'), ('sleepbox', 'Sleepbox / ở ghép (theo box)'), ('nha', 'Nhà nguyên căn cho thuê theo phòng'), ('mixed', 'Phòng trọ & phòng ở ghép (box)')];
String propTypeLabel(dynamic t) => propTypes.firstWhere((x) => x.$1 == t, orElse: () => ('', 'Nhà cho thuê')).$2;
String firstPropId() => L('properties').isEmpty ? '' : L('properties').first['id'];

/* ---------- ngân hàng ---------- */
J? resolveBank(dynamic propId, dynamic roomId) {
  final bs = L('banks');
  for (final b in bs) {
    if (b['scope'] == 'room' && b['roomId'] == roomId) return b;
  }
  for (final b in bs) {
    if (b['scope'] == 'prop' && b['propId'] == propId) return b;
  }
  for (final b in bs) {
    if (b['isDefault'] == true) return b;
  }
  return bs.isEmpty ? null : bs.first;
}

String bankScopeLabel(J b) {
  if (b['scope'] == 'all') return 'Tất cả nhà';
  if (b['scope'] == 'prop') return propName(b['propId']);
  return placeLabel(b['roomId']);
}

/* ---------- hóa đơn ---------- */
int elecPriceOf(dynamic pid) {
  final p = prop(pid);
  if (p != null && p['fees'] != null) return p['type'] == 'sleepbox' ? 0 : toNum(p['fees']['elecPrice']).toInt();
  return pid == 'p2' ? 3800 : pid == 'p3' ? 3500 : 0;
}

J makeInvoice(J d, J t, String period) {
  final p = (d['properties'] as List).firstWhere((x) => x['id'] == t['propId']);
  final sleep = p['type'] == 'sleepbox';
  final m = ((d['meters'] as Map)[t['roomId']] as Map?) ?? {};
  d['seq']['inv'] = (d['seq']['inv'] as int) + 1;
  final seq = d['seq']['inv'];
  final fee = p['fees'] as Map?;
  final others = fee != null
      ? ((fee['otherLabel'] ?? '') != '' && toNum(fee['otherAmount']) > 0 ? [{'label': fee['otherLabel'], 'amount': toNum(fee['otherAmount'])}] : <J>[])
      : sleep
          ? [{'label': 'Phí vệ sinh chung', 'amount': 50000}]
          : p['id'] == 'p2'
              ? [{'label': 'Phí rác', 'amount': 20000}]
              : ((t['plate'] ?? '') != '' ? [{'label': 'Phí gửi xe', 'amount': 100000}] : <J>[]);
  final inv = <String, dynamic>{
    'id': 'i$seq', 'code': 'HD${period.substring(2, 4)}${period.substring(5)}-$seq',
    'tenantId': t['id'], 'propId': t['propId'], 'roomId': t['roomId'], 'box': t['box'], 'period': period,
    'rent': t['price'], 'elecMode': sleep ? 'flat' : 'meter', 'elecFlat': sleep ? (fee != null ? toNum(fee['elecFlat']) : 150000) : 0,
    'elecPrice': sleep ? 0 : (fee != null ? toNum(fee['elecPrice']) : (p['id'] == 'p2' ? 3800 : p['id'] == 'p3' ? 3500 : 0)),
    'elecOld': sleep ? null : m[ymAdd(period, -1)], 'elecNew': sleep ? null : m[period],
    'water': fee != null ? (sleep ? toNum(fee['water']) : toNum(t['people'] ?? 1) * toNum(fee['water'])) : (sleep ? 50000 : toNum(t['people'] ?? 1) * 100000),
    'wifi': fee != null ? toNum(fee['wifi']) : (sleep ? 50000 : p['id'] == 'p2' ? 100000 : 120000),
    'others': others, 'discount': 0, 'discountNote': '', 'note': '',
    'due': '${ymAdd(period, 1)}-05', 'status': 'draft', 'batchId': null, 'createdAt': nowStr(),
    'sentAt': null, 'paidAt': null, 'method': null, 'bankId': null,
  };
  final tf = t['fees'] as Map?;
  if (tf != null) {
    final f = tf['on'] == true ? tf : const {};
    final meter = f['elecMode'] != 'flat';
    final hasPrice = toNum(f['elecPrice']) > 0;
    inv.addAll({
      'elecMode': meter ? 'meter' : 'flat', 'elecFlat': meter ? 0 : toNum(f['elecFlat']), 'elecPrice': meter ? toNum(f['elecPrice']) : 0,
      'elecOld': meter && hasPrice ? m[ymAdd(period, -1)] : null, 'elecNew': meter && hasPrice ? m[period] : null,
      'water': toNum(f['water']), 'wifi': toNum(f['wifi']),
      'others': [
        for (final o in [('Phí dịch vụ', f['service']), ('Phí gửi xe', f['parking']), (f['otherLabel'] ?? '', f['otherAmount'])])
          if ((o.$1 as String).isNotEmpty && toNum(o.$2) > 0) {'label': o.$1, 'amount': toNum(o.$2)},
      ],
    });
  }
  return inv;
}

num invElec(dynamic x) {
  if (x['elecMode'] == 'flat') return toNum(x['elecFlat']);
  if (x['elecNew'] == null || x['elecOld'] == null) return 0;
  final d = toNum(x['elecNew']) - toNum(x['elecOld']);
  return (d < 0 ? 0 : d) * toNum(x['elecPrice']);
}

num invTotal(dynamic x) {
  final v = toNum(x['rent']) + invElec(x) + toNum(x['water']) + toNum(x['wifi']) +
      sumOf<dynamic>((x['others'] as List?) ?? [], (o) => toNum(o['amount'])) - toNum(x['discount']);
  return v < 0 ? 0 : v;
}

/// Cú pháp nội dung chuyển khoản theo tài khoản ngân hàng.
const roomSyn = [('room_name', 'Mã phòng + Tên khách'), ('legacy', 'Mã hóa đơn + Nhà + Phòng')];
const boxSyn = [('box_name', 'Mã Box + Tên khách'), ('legacy', 'Mã hóa đơn + Nhà + Phòng + Box')];
({String room, String sleep}) bankSyntax(J? b) {
  final s = (b?['syntax'] as Map?) ?? const {};
  return (room: (s['room'] ?? 'room_name') as String, sleep: (s['sleep'] ?? 'box_name') as String);
}

String synContent(String mode, {String roomCode = '', String? box, String name = '', String legacy = ''}) {
  final s = mode == 'room_name' ? '$roomCode $name' : mode == 'box_name' ? '${box ?? ''} $name' : legacy;
  return unaccent(s).replaceAll(RegExp(r'[^A-Za-z0-9 ]'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
}

String invContent(J x) {
  if ((x['payContent'] ?? '') != '') return x['payContent'];
  final syn = bankSyntax(invBank(x));
  final t = tenant(x['tenantId']);
  final r = room(x['roomId']);
  final hasBox = x['box'] != null && x['box'] != '';
  return synContent(hasBox ? syn.sleep : syn.room, roomCode: r?['code'] ?? '', box: x['box'], name: t?['name'] ?? '', legacy: invContentLegacy(x));
}

String invContentLegacy(J x) {
  final p = prop(x['propId']), r = room(x['roomId']);
  final box = (x['box'] ?? '').toString().replaceFirst(RegExp(r'^\d+'), '');
  return unaccent('${(x['code'] as String).replaceFirst('-', '')} ${p?['short'] ?? ''}${r?['code'] ?? ''}$box')
      .replaceAll(RegExp(r'[^A-Za-z0-9 ]'), '');
}

J? invBank(J x) => (x['bankId'] != null ? _find('banks', x['bankId']) : null) ?? resolveBank(x['propId'], x['roomId']);

String invQR(J x) {
  final b = invBank(x);
  if (b == null) return '';
  return vietqrPayload(b['bank'], b['number'], invTotal(x), invContent(x));
}

bool isOverdue(J x) => x['status'] == 'sent' && sLt(x['due'], today());
String methodLabel(dynamic m) => m == 'cash' ? 'Tiền mặt' : m == 'transfer' ? 'Chuyển khoản' : '—';
String tenantName(dynamic id) => tenant(id)?['name'] ?? '(đã xóa)';

/* ---------- thông báo ---------- */
void notify(String type, String title, String text, [J? ref, dynamic propId, dynamic tenantId]) =>
    (db['notifs'] as List).insert(0, {'id': uid('n'), 'time': nowStr(), 'type': type, 'title': title, 'text': text, 'ref': ref, 'propId': propId, 'tenantId': tenantId, 'read': false});
int ownerUnread() => L('notifs').where((n) => n['read'] == false).length;
void tnotify(dynamic tenantId, String type, String title, String content, [J? ref]) =>
    (db['tnotifs'] as List).insert(0, {'id': uid('tn'), 'tenantId': tenantId, 'time': nowStr(), 'type': type, 'title': title, 'content': content, 'ref': ref, 'read': false});
void sysMsg(dynamic tenantId, String text) =>
    (db['messages'] as List).add({'id': uid('ms'), 'tenantId': tenantId, 'from': 'system', 'text': text, 'time': nowStr()});

List<J> doSendInvoices(List ids) {
  final sent = <J>[];
  for (final id in ids) {
    final x = invoice(id);
    if (x == null || ['sent', 'paid', 'cancelled'].contains(x['status'])) continue;
    x['payContent'] = invContent(x);
    x['status'] = 'sent';
    x['sentAt'] = nowStr();
    sent.add(x);
    tnotify(x['tenantId'], 'invoice', 'Hóa đơn ${fmtYM(x['period'])}',
        'Hóa đơn kỳ ${fmtYM(x['period'])}: ${money(invTotal(x))}. Hạn thanh toán ${fmtDate(x['due'])}.', {'kind': 'invoice', 'id': x['id']});
  }
  return sent;
}

J createBatch(List ids, String mode, [String? at]) {
  final b = <String, dynamic>{
    'id': uid('b'), 'createdAt': nowStr(),
    'scheduledAt': mode == 'schedule' ? at : (mode == 'now' ? nowStr() : null),
    'sentAt': null, 'status': mode == 'schedule' ? 'scheduled' : 'unsent', 'invoiceIds': List.of(ids), 'name': '',
  };
  final periods = ids.map((id) => invoice(id)!['period'] as String).toSet().map(fmtYM).join(', ');
  b['name'] = 'Hóa đơn kỳ $periods — ${ids.length} khách';
  (db['batches'] as List).insert(0, b);
  for (final id in ids) {
    final x = invoice(id)!;
    x['batchId'] = b['id'];
    x['status'] = mode == 'schedule' ? 'scheduled' : 'draft';
  }
  if (mode == 'now') sendBatch(b);
  return b;
}

void sendBatch(J b) {
  final sent = doSendInvoices(b['invoiceIds']);
  b['status'] = 'sent';
  b['sentAt'] = nowStr();
  notify('invoice', 'Đã gửi hóa đơn', 'Đã gửi ${sent.length} hóa đơn (${(b['name'] as String).replaceFirst(RegExp(r' — .*'), '')}).', {'kind': 'batch', 'id': b['id']});
}

void cancelInvoice(dynamic id) {
  final x = invoice(id);
  if (x == null || x['status'] == 'sent' || x['status'] == 'paid') return;
  x['status'] = 'cancelled';
  final b = x['batchId'] != null ? batch(x['batchId']) : null;
  if (b != null && (b['invoiceIds'] as List).every((i) => invoice(i)?['status'] == 'cancelled')) b['status'] = 'cancelled';
}

void cancelBatch(J b) {
  for (final id in b['invoiceIds'] as List) {
    final x = invoice(id);
    if (x != null && !['sent', 'paid'].contains(x['status'])) x['status'] = 'cancelled';
  }
  b['status'] = 'cancelled';
}

void payInvoice(dynamic id, String method, [String? date, bool byOwner = false]) {
  final x = invoice(id);
  if (x == null || x['status'] != 'sent') return;
  x['status'] = 'paid';
  x['method'] = method;
  x['paidAt'] = date ?? nowStr();
  final t = tenant(x['tenantId']);
  notify('payment', byOwner ? 'Xác nhận ${methodLabel(method).toLowerCase()}' : 'Thanh toán hóa đơn',
      '${byOwner ? 'Đã xác nhận ${methodLabel(method).toLowerCase()} ' : ''}${propName(x['propId'])} ${unitCode(x['roomId'], x['box'])}${byOwner ? ' — hóa đơn ' : ' đã thanh toán hóa đơn '}${fmtYM(x['period'])} (${money(invTotal(x))}).',
      {'kind': 'invoice', 'id': x['id']}, x['propId'], x['tenantId']);
  tnotify(x['tenantId'], 'invoice', 'Đã nhận thanh toán',
      'Hóa đơn ${fmtYM(x['period'])} (${money(invTotal(x))}) đã được ghi nhận thanh toán — ${methodLabel(method).toLowerCase()}.', {'kind': 'invoice', 'id': x['id']});
  if (t != null) sysMsg(t['id'], 'Hóa đơn ${fmtYM(x['period'])} đã được thanh toán qua ${methodLabel(method).toLowerCase()}.');
}

J? sendReminders(List invIds) {
  final items = invIds.map(invoice).whereType<J>().where((x) => x['status'] == 'sent').toList();
  if (items.isEmpty) return null;
  final r = {'id': uid('rm'), 'time': nowStr(), 'items': [for (final x in items) {'tenantId': x['tenantId'], 'invoiceId': x['id'], 'amount': invTotal(x)}]};
  (db['reminders'] as List).insert(0, r);
  for (final x in items) {
    final od = isOverdue(x);
    tnotify(x['tenantId'], 'reminder', od ? 'Nhắc thanh toán quá hạn' : 'Nhắc thanh toán',
        'Hóa đơn ${fmtYM(x['period'])} (${money(invTotal(x))}) ${od ? 'đã quá hạn từ ' : 'đến hạn ngày '}${fmtDate(x['due'])}. Vui lòng thanh toán sớm.', {'kind': 'invoice', 'id': x['id']});
  }
  notify('reminder', 'Nhắc nhở thanh toán', 'Đã gửi thông báo nhắc nhở ${items.every(isOverdue) ? 'quá hạn ' : ''}thanh toán cho ${items.length} khách.', {'kind': 'reminder', 'id': r['id']});
  return r;
}

/* ---------- bảo trì ---------- */
const equipOf = {'Máy lạnh': 'Máy lạnh', 'Tủ lạnh': 'Tủ lạnh', 'Máy giặt': 'Máy giặt', 'Wi-Fi': 'Router Wi-Fi', 'Nước': 'Thiết bị vệ sinh', 'Cửa': 'Ổ khóa', 'Điện': 'Khác', 'Camera': 'Khác', 'Khác': 'Khác'};
const mStatus = {'new': 'Mới gửi', 'doing': 'Đang xử lý', 'done': 'Đã xử lý'};

J addMaint(J o) {
  final m = <String, dynamic>{'id': uid('m'), 'images': <dynamic>[], 'note': '', 'resolution': null, 'history': <dynamic>[], 'status': 'new', 'box': null, 'tenantId': null, 'detail': '', ...o};
  (m['history'] as List).add({'time': nowStr(), 'text': o['source'] == 'tenant' ? 'Khách gửi yêu cầu qua ứng dụng' : 'Chủ nhà tạo yêu cầu'});
  (db['maint'] as List).insert(0, m);
  notify('maint', 'Yêu cầu bảo trì mới', '${propName(m['propId'])} ${room(m['roomId'])?['code']} — ${m['content']}${m['priority'] == 'Khẩn cấp' ? ' (Khẩn cấp)' : ''}.', {'kind': 'maint', 'id': m['id']}, m['propId'], m['tenantId']);
  return m;
}

void setMaintDoing(J m, [String? note]) {
  m['status'] = 'doing';
  final hasNote = note != null && note.isNotEmpty;
  (m['history'] as List).add({'time': nowStr(), 'text': 'Chuyển sang Đang xử lý${hasNote ? ' — $note' : ''}'});
  if (m['tenantId'] != null) {
    tnotify(m['tenantId'], 'maint', 'Yêu cầu đang được xử lý', '${m['content']}${hasNote ? ' — $note' : ' — chủ nhà đã tiếp nhận.'}', {'kind': 'maint', 'id': m['id']});
  }
}

void resolveMaint(J m, J r) {
  final exp = toNum(r['expense']);
  m['status'] = 'done';
  final imgs = (r['images'] as List?) ?? const [];
  m['resolution'] = {'detail': r['detail'], 'date': r['date'], 'expense': exp, 'note': r['note'] ?? '', 'images': imgs};
  (m['history'] as List).add({'time': nowStr(), 'text': 'Đã xử lý: ${r['detail']}${exp > 0 ? ' — chi phí ${money(exp)}' : ''}${imgs.isNotEmpty ? ' — kèm ${imgs.length} ảnh' : ''}'});
  if (exp > 0) {
    (db['varExp'] as List).insert(0, {'id': uid('v'), 'propId': m['propId'], 'roomId': m['roomId'], 'date': r['date'], 'type': r['type'] ?? 'Bảo trì', 'equip': r['equip'] ?? equipOf[m['category']] ?? 'Khác', 'amount': exp, 'note': '${m['content']} — ${r['detail']}', 'receipt': null, 'maintId': m['id']});
  }
  notify('maint', 'Đã xử lý bảo trì', 'Đã xử lý ${propName(m['propId'])} ${room(m['roomId'])?['code']} — ${m['content']}.', {'kind': 'maint', 'id': m['id']}, m['propId'], m['tenantId']);
  if (m['tenantId'] != null) tnotify(m['tenantId'], 'maint', 'Yêu cầu đã được xử lý', '${m['content']}: ${r['detail']}', {'kind': 'maint', 'id': m['id']});
}

/* ---------- thông báo chung ---------- */
List bcRecipients(J target) {
  final ts = activeTenants();
  final mode = target['mode'];
  if (mode == 'all') return ts.map((t) => t['id']).toList();
  if (mode == 'prop') return ts.where((t) => (target['propIds'] as List).contains(t['propId'])).map((t) => t['id']).toList();
  if (mode == 'room') return ts.where((t) => (target['roomIds'] as List).contains(t['roomId'])).map((t) => t['id']).toList();
  return ts.where((t) => (target['tenantIds'] as List).contains(t['id'])).map((t) => t['id']).toList();
}

String bcTargetLabel(J target) {
  final mode = target['mode'];
  if (mode == 'all') return 'Tất cả nhà';
  if (mode == 'prop') return (target['propIds'] as List).map(propName).join(', ');
  if (mode == 'room') return (target['roomIds'] as List).map((id) => placeLabel(id)).join(', ');
  final ids = target['tenantIds'] as List;
  return '${ids.length} khách: ${ids.take(3).map(tenantName).join(', ')}${ids.length > 3 ? '…' : ''}';
}

void sendBroadcast(J bc) {
  bc['recipients'] = bcRecipients(bc['target']);
  bc['status'] = 'sent';
  bc['sentAt'] = nowStr();
  for (final id in bc['recipients'] as List) {
    tnotify(id, 'announce', bc['title'], bc['content'], {'kind': 'broadcast', 'id': bc['id']});
  }
  notify('broadcast', 'Đã gửi thông báo', 'Đã gửi "${bc['title']}" tới ${(bc['recipients'] as List).length} khách (${bcTargetLabel(bc['target'])}).', {'kind': 'broadcast', 'id': bc['id']});
}

/* ---------- phân tích ---------- */
const histEnd = '2026-09';
List<String> monthsRange(String a, String b) {
  final out = <String>[];
  for (var m = a; sLe(m, b); m = ymAdd(m, 1)) {
    out.add(m);
  }
  return out;
}

bool pidMatch(String pid, dynamic x) => pid == 'all' || x == pid;

num revenueOf(String pid, String ym) {
  num v = 0;
  if (sLe(ym, histEnd)) {
    for (final p in L('properties')) {
      if (pidMatch(pid, p['id'])) v += toNum(((db['hist'][p['id']] ?? {})[ym] ?? {})['rev']);
    }
  } else {
    v = sumOf(L('invoices').where((x) => x['status'] == 'paid' && x['period'] == ym && pidMatch(pid, x['propId'])), invTotal);
  }
  return v;
}

num fixedOf(String pid, String ym, [String? cat]) {
  num v = 0;
  for (final p in L('properties')) {
    if (!pidMatch(pid, p['id'])) continue;
    final f = (db['fixed'][p['id']] ?? {})[ym];
    if (f == null) continue;
    final items = f['items'] as Map;
    v += cat != null ? toNum(items[cat]) : sumOf<dynamic>(items.values, toNum);
  }
  return v;
}

num varOf(String pid, String ym) =>
    sumOf(L('varExp').where((e) => (e['date'] as String).startsWith(ym) && pidMatch(pid, e['propId'])), (e) => toNum(e['amount']));

num occOf(String pid, String ym) {
  num v = 0;
  for (final p in L('properties')) {
    if (!pidMatch(pid, p['id'])) continue;
    final h = (db['hist'][p['id']] ?? {})[ym];
    final ca = (p['createdAt'] ?? '').toString();
    if (ca.length >= 7 && sLt(ym, ca.substring(0, 7))) continue;
    if (!sLt(ym, curYM()) || h == null) {
      v += activeTenants().where((t) => t['propId'] == p['id']).length;
    } else {
      v += toNum(h['occ']);
    }
  }
  return v;
}

class Metrics {
  Metrics(this.rev, this.fixed, this.vr, this.units, this.occ, this.avgOcc);
  final num rev, fixed, vr, occ, avgOcc;
  final int units;
  num get cost => fixed + vr;
  num get profit => rev - fixed - vr;
  num get vacant => units - occ;
  double get occRate => pct(occ, units);
  double get avgOccRate => pct(avgOcc, units);
}

int unitsAt(String pid, String ym) => sumOf(L('properties').where((p) {
      final ca = (p['createdAt'] ?? '').toString();
      return pidMatch(pid, p['id']) && !(ca.length >= 7 && sLt(ym, ca.substring(0, 7)));
    }), (p) => propUnits(p['id'])).toInt();

Metrics metricsFor(String pid, List<String> months) {
  final rev = sumOf(months, (m) => revenueOf(pid, m));
  final fixed = sumOf(months, (m) => fixedOf(pid, m));
  final vr = sumOf(months, (m) => varOf(pid, m));
  final units = unitsAt(pid, months.last);
  final occ = occOf(pid, months.last);
  final avgRate = (sumOf(months, (m) => pct(occOf(pid, m), unitsAt(pid, m))) / months.length * 10).round() / 10;
  return Metrics(rev, fixed, vr, units, occ, avgRate * units / 100);
}

class Period {
  Period(this.key, this.label, this.long, this.months, [this.sub]);
  final String key, label, long;
  final String? sub;
  final List<String> months;
}

List<Period> groupPeriods(String from, String to, String unit) {
  final ms = monthsRange(from, to);
  final multiYear = from.substring(0, 4) != to.substring(0, 4);
  if (unit == 'month') {
    return [for (final m in ms) Period(m, 'T${int.parse(m.substring(5))}${multiYear ? '/${m.substring(2, 4)}' : ''}', fmtYM(m), [m])];
  }
  final g = groupBy(ms, (m) => m.substring(0, 4));
  final ys = g.keys.toList()..sort();
  return [
    for (final y in ys)
      () {
        final a = g[y]!;
        final full = a.length == 12;
        final rng = 'T${int.parse(a.first.substring(5))}–T${int.parse(a.last.substring(5))}';
        return Period(y, y, 'Năm $y${full ? '' : ' ($rng)'}', a, full ? 'Cả năm' : rng);
      }()
  ];
}

/* ---------- việc cần làm ---------- */
class OpsTask {
  OpsTask(this.key, this.n, this.label, this.sub, this.icon, this.tone);
  final String key, label, sub, icon, tone;
  final int? n;
}

List<OpsTask> opsTasks() {
  final ym = curYM();
  final ts = activeTenants();
  final tasks = <OpsTask>[];
  final notSent = ts.where((t) => !L('invoices').any((x) => x['tenantId'] == t['id'] && x['period'] == ym && ['sent', 'paid'].contains(x['status']))).toList();
  if (notSent.isNotEmpty) tasks.add(OpsTask('notsent', notSent.length, 'khách chưa gửi hóa đơn', 'Kỳ ${fmtYM(ym)}', 'receipt', 'amber'));
  final overdue = L('invoices').where(isOverdue).toList();
  final odT = overdue.map((x) => x['tenantId']).toSet();
  if (odT.isNotEmpty) tasks.add(OpsTask('overdue', odT.length, 'khách trễ hạn thanh toán', 'Tổng ${money(sumOf(overdue, invTotal))}', 'alert', 'red'));
  final exp = ts.where((t) {
    final e = contractEnd(t);
    return !sLt(e, today()) && daysBetween(today(), e) <= 30;
  }).toList();
  if (exp.isNotEmpty) {
    final ends = exp.map(contractEnd).toList()..sort();
    tasks.add(OpsTask('expiring', exp.length, 'hợp đồng đến hạn trong 30 ngày', 'Gần nhất ${fmtDate(ends.first)}', 'file', 'blue'));
  }
  final expired = ts.where((t) => sLt(contractEnd(t), today())).toList();
  if (expired.isNotEmpty) tasks.add(OpsTask('expired', expired.length, 'hợp đồng đã hết hạn', 'Cần gia hạn hoặc thanh lý', 'file', 'red'));
  var unpaidFixed = 0;
  for (final p in L('properties')) {
    final f = (db['fixed'][p['id']] ?? {})[ym];
    if (f == null) continue;
    for (final c in fixedCats) {
      if (toNum(f['items'][c.k]) > 0 && f['paid'][c.k] != true) unpaidFixed++;
    }
  }
  if (unpaidFixed > 0) tasks.add(OpsTask('fixed', unpaidFixed, 'khoản chi phí cố định chưa thanh toán', 'Tháng ${fmtYM(ym)}', 'wallet', 'amber'));
  final mr = meterPending(ym);
  if (mr.isNotEmpty) tasks.add(OpsTask('meter', null, 'Ghi chỉ số điện tháng ${int.parse(ym.substring(5))}/${ym.substring(0, 4)}', 'Còn ${mr.length} phòng chưa ghi', 'bolt', 'violet'));
  final rs = pendingResidence();
  if (rs.isNotEmpty) {
    final ds = rs.map((r) => r['requestedAt'] as String).toList()..sort();
    tasks.add(OpsTask('residence', rs.length, 'khách chờ giấy xác nhận tạm trú', 'Yêu cầu sớm nhất ${fmtDate(ds.first)}', 'shield', 'blue'));
  }
  final ar = L('anon').where((a) => a['report'] != null && a['report']['seenAt'] == null && tenant(a['toTenantId'])?['status'] == 'active').toList();
  if (ar.isNotEmpty) {
    tasks.add(OpsTask('anonrep', ar.length, 'báo cáo từ nhắc nhở ẩn danh', ar.take(2).map((a) => '${tenantName(a['toTenantId'])}: ${anonRepLabel(a['report']['type']).toLowerCase()}').join(', '), 'alert', 'amber'));
  }
  final cr = ts.where((t) => t['account']?['resetReq'] != null).toList();
  if (cr.isNotEmpty) tasks.add(OpsTask('codereq', cr.length, 'khách xin cấp lại mã đăng nhập', cr.take(2).map((t) => t['name']).join(', '), 'key', 'red'));
  return tasks;
}

List<J> pendingResidence() => L('residence').where((r) => r['status'] == 'pending' && tenant(r['tenantId'])?['status'] == 'active').toList();

List<J> meterPending(String ym) => L('rooms').where((r) => tenantsInRoom(r['id']).any((t) => tenantNeedsMeter(t, r)) && (db['meters'][r['id']] ?? {})[ym] == null).toList();

/// Khách có tính điện theo công tơ không (phí riêng từng khách – v7).
bool tenantNeedsMeter(J t, [J? _]) {
  final tf = t['fees'] as Map?;
  if (tf != null) return tf['on'] == true && tf['elecMode'] != 'flat' && toNum(tf['elecPrice']) > 0;
  return t['box'] == null || t['box'] == '';
}

const anonReportTypes = [('fixed', 'Đã khắc phục'), ('wrong', 'Nhắc nhở không đúng'), ('help', 'Cần chủ nhà hỗ trợ'), ('other', 'Khác')];
String anonRepLabel(dynamic k) => anonReportTypes.firstWhere((x) => x.$1 == k, orElse: () => ('', 'Báo cáo')).$2;
String prioLabel(dynamic p) => p == 'Bình thường' ? 'Trung bình' : '${p ?? ''}';
List<J> unresolvedMaint() => L('maint').where((m) => m['status'] != 'done').toList();
