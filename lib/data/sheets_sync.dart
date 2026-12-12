// Đồng bộ dữ liệu với Google Sheets qua Apps Script Web App (google_sheets/Code.gs).
//
// - Máy vẫn giữ bản sao cục bộ (dùng được khi mất mạng).
// - Mỗi lần dữ liệu đổi: chỉ gửi những bản ghi đã thay đổi / bị xóa (theo id) → nhiều máy cùng
//   dùng (chủ nhà + khách) không ghi đè lẫn nhau.
// - Định kỳ tải bản mới nhất về để thấy thay đổi từ máy khác.
// - Ảnh dạng data:… được tải lên Drive, trong dữ liệu thay bằng "gdrive:<id>".
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/util.dart';
import 'store.dart';

/// Có thể cài sẵn khi build: flutter build apk --dart-define=SHEETS_URL=... --dart-define=SHEETS_TOKEN=...
const _defUrl = String.fromEnvironment('SHEETS_URL');
const _defToken = String.fromEnvironment('SHEETS_TOKEN');

const listCollections = [
  'properties', 'rooms', 'tenants', 'invoices', 'batches', 'varExp', 'maint', 'complaints', 'inventory', 'notifs',
  'tnotifs', 'broadcasts', 'messages', 'anon', 'violations', 'banks', 'reminders', 'residence', 'pm',
];
const mapCollections = ['meters', 'fixed', 'hist'];

/// Mọi khóa còn lại của db (owner, seq, version, các cờ đã chạy…) → trang `_meta`.
Iterable<String> metaKeysOf(Map d) => d.keys.cast<String>().where((k) => !listCollections.contains(k) && !mapCollections.contains(k));

class SheetsSync extends ChangeNotifier {
  SheetsSync._();
  static final i = SheetsSync._();

  String url = _defUrl, token = _defToken;
  bool auto = true;
  String? lastSync, lastError;
  bool busy = false;
  http.Client client = http.Client();

  /// Ảnh chụp bản đã đồng bộ: collection → key → json.
  Map<String, Map<String, String>> _snap = {};
  SharedPreferences? _p;
  Timer? _pushT, _pullT;

  bool get configured => url.isNotEmpty && token.isNotEmpty;

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    try {
      final c = _p!.getString('chanhome.sheets');
      if (c != null) {
        final m = jsonDecode(c);
        url = m['url'] ?? url;
        token = m['token'] ?? token;
        auto = m['auto'] ?? true;
        lastSync = m['lastSync'];
      }
      final s = _p!.getString('chanhome.sheets.snap');
      if (s != null) {
        _snap = (jsonDecode(s) as Map).map((k, v) => MapEntry(k as String, (v as Map).cast<String, String>()));
      }
    } catch (_) {}
    _pullT?.cancel();
    _pullT = Timer.periodic(const Duration(seconds: 60), (_) {
      if (configured && auto) sync(silent: true);
    });
  }

  void _saveCfg() => _p?.setString('chanhome.sheets', jsonEncode({'url': url, 'token': token, 'auto': auto, 'lastSync': lastSync}));
  void _saveSnap() => _p?.setString('chanhome.sheets.snap', jsonEncode(_snap));

  void setConfig(String u, String t, bool a) {
    url = u.trim();
    token = t.trim();
    auto = a;
    _saveCfg();
    notifyListeners();
  }

  /// Gọi sau mỗi lần dữ liệu thay đổi (từ Store.commit).
  void onLocalChange() {
    if (!configured || !auto) return;
    _pushT?.cancel();
    _pushT = Timer(const Duration(seconds: 2), () => push(silent: true));
  }

  /* ---------- HTTP ---------- */
  Future<Map<String, dynamic>> call(Map<String, dynamic> body) async {
    if (!configured) throw Exception('Chưa cấu hình Google Sheets');
    final payload = jsonEncode({...body, 'token': token});
    var r = await client.post(Uri.parse(url), headers: {'Content-Type': 'text/plain;charset=utf-8'}, body: payload).timeout(const Duration(seconds: 60));
    // Apps Script trả 302 → tự theo link (trên Android/iOS http không tự theo với POST)
    var hops = 0;
    while ((r.statusCode == 302 || r.statusCode == 303 || r.statusCode == 301) && r.headers['location'] != null && hops++ < 3) {
      r = await client.get(Uri.parse(r.headers['location']!)).timeout(const Duration(seconds: 60));
    }
    if (r.statusCode != 200) throw Exception('Máy chủ trả mã ${r.statusCode}');
    final m = jsonDecode(utf8.decode(r.bodyBytes));
    if (m is! Map || m['ok'] != true) throw Exception((m is Map ? m['error'] : null) ?? 'Phản hồi không hợp lệ (kiểm tra lại đường dẫn Web App)');
    return m.cast<String, dynamic>();
  }

  Future<String> ping() async {
    final r = await call({'action': 'ping'});
    return '${r['sheet']}';
  }

  /* ---------- chuyển đổi DB ↔ bản ghi ---------- */
  static Map<String, Map<String, String>> recordsOf(J d) {
    final out = <String, Map<String, String>>{};
    for (final c in listCollections) {
      out[c] = {for (final r in (d[c] as List? ?? const [])) '${r['id']}': jsonEncode(r)};
    }
    for (final c in mapCollections) {
      out[c] = {for (final e in ((d[c] as Map?) ?? const {}).entries) '${e.key}': jsonEncode(e.value)};
    }
    out['_meta'] = {for (final k in metaKeysOf(d)) if (d[k] != null) k: jsonEncode(d[k])};
    return out;
  }

  static Map<String, dynamic> diff(Map<String, Map<String, String>> now, Map<String, Map<String, String>> snap) {
    final ops = <String, dynamic>{};
    now.forEach((c, recs) {
      final old = snap[c] ?? const {};
      final up = [for (final e in recs.entries) if (old[e.key] != e.value) {'key': e.key, 'rec': jsonDecode(e.value)}];
      final del = [for (final k in old.keys) if (!recs.containsKey(k)) k];
      if (up.isNotEmpty || del.isNotEmpty) ops[c] = {'upsert': up, 'del': del};
    });
    return ops;
  }

  static J dbFromPull(Map pulled) {
    final d = <String, dynamic>{'version': 3};
    for (final c in listCollections) {
      d[c] = List<dynamic>.from((pulled[c] as List?) ?? const []);
    }
    for (final c in mapCollections) {
      d[c] = Map<String, dynamic>.from((pulled[c] as Map?) ?? const {});
    }
    for (final k in metaKeysOf(pulled)) {
      if (pulled[k] != null) d[k] = pulled[k];
    }
    d['version'] = 3;
    d['seq'] ??= {'inv': 1000};
    // giữ thứ tự mới nhất trước cho nhắc nhở
    (d['reminders'] as List).sort((a, b) => '${b['time']}'.compareTo('${a['time']}'));
    return d;
  }

  /* ---------- ảnh ---------- */
  Future<int> _uploadImages() async {
    var n = 0;
    Future<dynamic> walk(dynamic v) async {
      if (v is String && v.startsWith('data:image')) {
        final r = await call({'action': 'upload', 'data': v, 'name': 'chanhome_${DateTime.now().millisecondsSinceEpoch}.jpg'});
        n++;
        imageCache['gdrive:${r['id']}'] = v;
        return 'gdrive:${r['id']}';
      }
      if (v is Map) {
        for (final k in v.keys.toList()) {
          v[k] = await walk(v[k]);
        }
      } else if (v is List) {
        for (var i = 0; i < v.length; i++) {
          v[i] = await walk(v[i]);
        }
      }
      return v;
    }

    await walk(db);
    return n;
  }

  final imageCache = <String, String>{};
  final _imgPending = <String, Future<String?>>{};

  /// Tải ảnh `gdrive:<id>` về (data URI), có bộ nhớ đệm.
  Future<String?> image(String src) {
    if (imageCache[src] != null) return Future.value(imageCache[src]);
    return _imgPending[src] ??= () async {
      try {
        final r = await call({'action': 'image', 'id': src.substring(7)});
        return imageCache[src] = r['data'] as String;
      } catch (_) {
        return null;
      } finally {
        _imgPending.remove(src);
      }
    }();
  }

  /* ---------- đẩy / tải ---------- */
  /// Gửi các thay đổi cục bộ lên Sheet. Trả về số bản ghi đã gửi.
  Future<int> push({bool silent = false, bool all = false}) async {
    if (!configured || busy) return 0;
    // Máy chưa từng đồng bộ (mới cài, hoặc lần đầu mở bị mất mạng): KHÔNG tự đẩy dữ liệu trên máy
    // (có thể là dữ liệu mẫu) lên ghi đè Sheet. Phải tải về trước, hoặc chủ nhà chủ động "Đẩy toàn bộ".
    if (!all && _snap.isEmpty) {
      await pull(silent: true);
      return 0;
    }
    busy = true;
    lastError = null;
    notifyListeners();
    try {
      final imgs = await _uploadImages();
      if (imgs > 0) Store.i.saveNow();
      final now = recordsOf(db);
      final ops = diff(now, all ? const {} : _snap);
      var count = 0;
      ops.forEach((_, v) => count += ((v['upsert'] as List).length + (v['del'] as List).length));
      if (ops.isNotEmpty) await call({'action': 'push', 'ops': ops});
      _snap = now;
      _saveSnap();
      lastSync = nowStr();
      _saveCfg();
      return count;
    } catch (e) {
      lastError = '$e'.replaceFirst('Exception: ', '');
      if (!silent) rethrow;
      return 0;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Tải toàn bộ dữ liệu từ Sheet về máy (thay bản cục bộ).
  Future<bool> pull({bool silent = false}) async {
    if (!configured || busy) return false;
    busy = true;
    lastError = null;
    notifyListeners();
    try {
      final r = await call({'action': 'pull'});
      final pulled = r['db'] as Map;
      final hasData = listCollections.any((c) => (pulled[c] as List?)?.isNotEmpty ?? false);
      if (!hasData) throw Exception('Google Sheet đang trống — hãy “Đẩy toàn bộ dữ liệu lên” trước');
      final d = dbFromPull(pulled);
      db = d;
      _snap = recordsOf(d);
      _saveSnap();
      lastSync = nowStr();
      _saveCfg();
      Store.i.afterExternalLoad();
      return true;
    } catch (e) {
      lastError = '$e'.replaceFirst('Exception: ', '');
      if (!silent) rethrow;
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Gửi thay đổi đang chờ rồi tải bản mới nhất.
  Future<void> sync({bool silent = false}) async {
    if (!configured) return;
    if (_snap.isNotEmpty) await push(silent: silent);
    await pull(silent: silent);
  }

  @visibleForTesting
  void resetForTest() {
    _snap = {};
    lastSync = null;
    lastError = null;
  }
}
