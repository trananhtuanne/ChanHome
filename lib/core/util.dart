// Hàm tiện ích – chuyển từ src/01_core.js của bản HTML.
// Ngày tháng giữ dạng chuỗi như bản gốc: 'YYYY-MM-DD' và 'YYYY-MM-DDTHH:MM'.

import 'dart:math' as math;

String pad(int n) => n.toString().padLeft(2, '0');

String _group(int v) {
  final s = v.abs().toString();
  final b = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

num toNum(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v;
  return num.tryParse(v.toString()) ?? 0;
}

/// 1234567 → "1.234.567đ"
String money(dynamic n) => '${_group(toNum(n).round())}đ';

/// Số tiền rút gọn: "11,1 tr", "1,2 tỷ", "250k".
String moneyShort(dynamic v) {
  final n = toNum(v).toDouble();
  final a = n.abs();
  if (a >= 1e9) return '${(n / 1e9).toStringAsFixed(1).replaceAll('.', ',')} tỷ';
  if (a >= 1e6) {
    return '${(n / 1e6).toStringAsFixed(a >= 1e8 ? 0 : 1).replaceAll('.', ',').replaceAll(',0', '')} tr';
  }
  if (a >= 1e3) return '${(n / 1e3).round()}k';
  return numStr(n);
}

/// Số có dấu chấm ngăn cách hàng nghìn (không đơn vị).
String fmtNum(dynamic n) => (n == null || n == '') ? '' : _group(toNum(n).round());

/// Phần trăm 1 chữ số thập phân: pct(19, 20) = 95.
double pct(num a, num b) => b == 0 ? 0 : (a / b * 1000).round() / 10;

String numStr(num v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toString();

String fmtPct(num v) => '${numStr(v).replaceAll('.', ',')}%';

int _uidSeq = 0;
String uid([String p = 'id']) {
  _uidSeq++;
  return '$p${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}${_uidSeq.toRadixString(36)}${math.Random().nextInt(1 << 20).toRadixString(36)}';
}

String dstr(DateTime d) => '${d.year}-${pad(d.month)}-${pad(d.day)}';
String dtstr(DateTime d) => '${dstr(d)}T${pad(d.hour)}:${pad(d.minute)}';
String today() => dstr(DateTime.now());
String nowStr() => dtstr(DateTime.now());
String curYM() => today().substring(0, 7);

DateTime parseD(String s) {
  final d = s.length >= 10 ? s.substring(0, 10) : s;
  final p = d.split('-').map(int.parse).toList();
  var h = 0, mi = 0;
  if (s.length >= 16) {
    h = int.parse(s.substring(11, 13));
    mi = int.parse(s.substring(14, 16));
  }
  return DateTime(p[0], p[1], p.length > 2 ? p[2] : 1, h, mi);
}

String fmtDate(String? s) {
  if (s == null || s.isEmpty) return '—';
  final p = s.substring(0, 10).split('-');
  return '${p[2]}/${p[1]}/${p[0]}';
}

String fmtDT(String? s) {
  if (s == null || s.isEmpty) return '—';
  return (s.length > 10 ? '${s.substring(11, 16)} ' : '') + fmtDate(s);
}

String fmtYM(String ym) {
  final p = ym.split('-');
  return 'T${int.parse(p[1])}/${p[0]}';
}

String ymAdd(String ym, int k) {
  final p = ym.split('-').map(int.parse).toList();
  var y = p[0], m = p[1] + k;
  while (m > 12) {
    m -= 12;
    y++;
  }
  while (m < 1) {
    m += 12;
    y--;
  }
  return '$y-${pad(m)}';
}

String addMonths(String ds, int k) {
  final d = parseD(ds);
  final day = d.day;
  var y = d.year, m = d.month + k;
  while (m > 12) {
    m -= 12;
    y++;
  }
  while (m < 1) {
    m += 12;
    y--;
  }
  final last = DateTime(y, m + 1, 0).day;
  return dstr(DateTime(y, m, math.min(day, last)));
}

int daysBetween(String a, String b) =>
    (parseD(b.substring(0, 10)).difference(parseD(a.substring(0, 10))).inHours / 24)
        .round();

String relTime(String s) {
  final t = parseD(s);
  final diff = DateTime.now().difference(t).inSeconds / 60;
  if (diff < 1 && diff > -1) return 'Vừa xong';
  if (diff < 0) return fmtDT(s);
  if (diff < 60) return '${diff.round()} phút trước';
  final hm = s.length > 10 ? s.substring(11, 16) : '';
  if (diff < 1440 && s.substring(0, 10) == today()) return '$hm hôm nay';
  if (diff < 2880) return '${hm.isEmpty ? '' : '$hm '}hôm qua';
  return fmtDT(s);
}

const _acc = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ'
    'ÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴÈÉẸẺẼÊỀẾỆỂỄÌÍỊỈĨÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠÙÚỤỦŨƯỪỨỰỬỮỲÝỴỶỸĐ';
const _base = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd'
    'AAAAAAAAAAAAAAAAAEEEEEEEEEEEIIIIIOOOOOOOOOOOOOOOOOUUUUUUUUUUUYYYYYD';

/// Bỏ dấu tiếng Việt.
String unaccent(dynamic s) {
  final str = (s ?? '').toString();
  final b = StringBuffer();
  for (final r in str.runes) {
    final c = String.fromCharCode(r);
    final i = _acc.indexOf(c);
    b.write(i >= 0 ? _base[i] : c);
  }
  return b.toString();
}

String normStr(dynamic s) => unaccent(s).toLowerCase();

/// Tìm kiếm không dấu, không phân biệt hoa thường.
bool matchQ(String? q, List<dynamic> fields) {
  if (q == null || q.trim().isEmpty) return true;
  final nq = normStr(q.trim());
  return fields.any((f) => normStr(f).contains(nq));
}

num sumOf<T>(Iterable<T> a, num Function(T) f) =>
    a.fold<num>(0, (s, x) => s + f(x));

Map<K, List<T>> groupBy<T, K>(Iterable<T> a, K Function(T) f) {
  final m = <K, List<T>>{};
  for (final x in a) {
    (m[f(x)] ??= []).add(x);
  }
  return m;
}

int parseMoney(dynamic v) =>
    int.tryParse((v ?? '').toString().replaceAll(RegExp(r'[^\d-]'), '')) ?? 0;

/// Bộ sinh số ngẫu nhiên có hạt giống (mulberry32) – an toàn trên web.
double Function() rng(int seed) {
  var s = seed & 0xFFFFFFFF;
  int imul(int a, int b) {
    a &= 0xFFFFFFFF;
    b &= 0xFFFFFFFF;
    final ah = (a >> 16) & 0xFFFF, al = a & 0xFFFF;
    final bh = (b >> 16) & 0xFFFF, bl = b & 0xFFFF;
    return ((al * bl) + ((((ah * bl + al * bh) & 0xFFFF) << 16))) & 0xFFFFFFFF;
  }

  return () {
    s = (s + 0x6D2B79F5) & 0xFFFFFFFF;
    var t = imul(s ^ (s >> 15), 1 | s);
    t = ((t + imul(t ^ (t >> 7), 61 | t)) & 0xFFFFFFFF) ^ t;
    return ((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296;
  };
}

String capFirst(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
