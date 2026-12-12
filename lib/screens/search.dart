// Tìm kiếm chung (đầu mỗi tab) – chuyển từ 13_search.js (ChanHome v7).
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../ui/widgets.dart';
import 'owner_expenses.dart';
import 'owner_invoices.dart';
import 'owner_maint.dart';
import 'owner_overview.dart' show openRef;
import 'owner_tenants.dart';
import 'pm.dart';
import 'properties.dart';
import 'tenant.dart';

bool get _owner => Store.i.session?['role'] == 'owner';

/// Ô tìm kiếm ở đầu màn hình gốc của tab.
class GlobalSearchBar extends StatelessWidget {
  const GlobalSearchBar({super.key});
  @override
  Widget build(BuildContext context) => Material(
        color: C.surface,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => nav(context, const SearchScreen()),
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: C.line2)),
            child: Row(children: [
              const Icon(Icons.search, size: 18, color: C.ink3),
              const SizedBox(width: 8),
              Expanded(
                child: Text(tr(_owner ? 'Tìm khách, biển số, phòng, số tiền, hóa đơn…' : 'Tìm hóa đơn, số tiền, thông báo, yêu cầu…'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, color: C.ink3)),
              ),
            ]),
          ),
        ),
      );
}

String digitsOf(dynamic v) => '${v ?? ''}'.replaceAll(RegExp(r'\D'), '');
final _letters = RegExp(r'[a-zA-ZÀ-ỹ]');

num? amountHit(String q, List<dynamic> amounts) {
  final d = digitsOf(q);
  if (d.length < 3 || _letters.hasMatch(q)) return null;
  for (final a in amounts) {
    if (a != null && toNum(a) != 0 && '${toNum(a).round()}'.contains(d)) return toNum(a);
  }
  return null;
}

bool phoneHit(String q, List<dynamic> vals) {
  final d = digitsOf(q);
  if (d.length < 3 || _letters.hasMatch(q)) return false;
  return vals.any((v) => v != null && digitsOf(v).contains(d));
}

class _Hit {
  _Hit({required this.t, this.s2 = '', this.r, this.badge, this.code, required this.go});
  final String t, s2;
  final String? r;
  final Widget? badge, code;
  final void Function(BuildContext) go;
}

List<(String, List<_Hit>)> searchAll(String q) {
  q = q.trim();
  if (q.length < 2) return [];
  final g = <(String, List<_Hit>)>[];
  void add(String title, List<_Hit> items) {
    if (items.isNotEmpty) g.add((title, items));
  }

  ({J x, String why})? invMatch(J x) {
    final t = tenant(x['tenantId']);
    final elec = invElec(x);
    final others = [for (final o in (x['others'] as List?) ?? const []) o['amount']];
    final hitAmt = amountHit(q, [invTotal(x), x['rent'], elec, x['water'], x['wifi'], ...others]);
    final text = matchQ(q, [
      x['code'], fmtYM(x['period']), 'thang ${int.parse((x['period'] as String).substring(5))}', t?['name'] ?? '', unitFull(x['roomId'], x['box']), propName(x['propId']), invContent(x),
      'tiền điện ${money(elec)}', 'tiền nước ${money(x['water'])}', 'tiền thuê ${money(x['rent'])}', 'wifi internet ${money(x['wifi'])}',
      for (final o in (x['others'] as List?) ?? const []) '${o['label']} ${money(o['amount'])}',
    ]);
    final why0 = RegExp(r'điện|dien', caseSensitive: false).hasMatch(q) ? 'Tiền điện ${money(elec)}' : RegExp(r'nước|nuoc', caseSensitive: false).hasMatch(q) ? 'Tiền nước ${money(x['water'])}' : '';
    if (hitAmt == null && !text) return null;
    final why = hitAmt != null
        ? (hitAmt == elec ? 'Tiền điện ${money(elec)}' : hitAmt == invTotal(x) ? 'Tổng ${money(hitAmt)}' : hitAmt == toNum(x['rent']) ? 'Tiền thuê ${money(hitAmt)}' : 'Khoản ${money(hitAmt)}')
        : why0;
    return (x: x, why: why);
  }

  final t0 = me();
  if (_owner) {
    add('Khách thuê', [
      for (final t in L('tenants').where((t) => t['status'] != 'deleted' && (phoneHit(q, [t['phone'], t['cccd']]) || matchQ(q, [t['name'], t['phone'], t['plate'], t['cccd'], t['email'], unitFull(t['roomId'], t['box']), propName(t['propId']), t['note'], t['emergency']?['name']]))))
        _Hit(
          code: CodeBadge(t['roomId'], t['box']),
          t: t['name'],
          s2: [t['phone'], t['plate'], '${propName(t['propId'])} · ${unitFull(t['roomId'], t['box'])}'].where((e) => e != null && '$e'.isNotEmpty).join(' · '),
          r: moneyShort(t['price']),
          go: (c) => nav(c, t['status'] == 'draft' ? TenantFormScreen(id: t['id']) : TenantDetailScreen(t['id'])),
        ),
    ]);
    add('Nhà & phòng', [
      for (final p in L('properties').where((p) => matchQ(q, [p['name'], p['short'], p['address']])))
        _Hit(t: p['name'], s2: '${propTypeLabel(p['type'])} · ${p['address'] ?? ''}', r: '${roomsOf(p['id']).length} phòng', go: (c) => nav(c, PropDetailScreen(p['id']))),
      if (q.length <= 6)
        for (final r in L('rooms').where((r) => matchQ(q, [r['code'], ...((r['boxes'] as List?) ?? const [])])).take(12))
          _Hit(
            code: CodeChip(r['code']),
            t: '${propName(r['propId'])} · ${r['code']}',
            s2: tenantsInRoom(r['id']).isEmpty ? 'Phòng trống' : tenantsInRoom(r['id']).map((x) => x['name']).join(', '),
            r: moneyShort(r['price']),
            go: (c) => nav(c, PropDetailScreen(r['propId'])),
          ),
    ]);
    final invs = L('invoices').map(invMatch).whereType<({J x, String why})>().toList()..sort((a, b) => (b.x['period'] as String).compareTo(a.x['period']));
    add('Hóa đơn', [
      for (final h in invs.take(30))
        _Hit(
          code: CodeBadge(h.x['roomId'], h.x['box']),
          t: '${tenantName(h.x['tenantId'])} · ${fmtYM(h.x['period'])}',
          s2: [h.x['code'], h.why].where((e) => '$e'.isNotEmpty).join(' · '),
          r: money(invTotal(h.x)),
          badge: invStatusBadge(h.x),
          go: (c) => nav(c, invScreenFor(h.x)),
        ),
    ]);
    add('Bảo trì & phản ánh', [
      for (final m in L('maint').where((m) => matchQ(q, [m['content'], m['detail'], m['reporter'], m['category'], room(m['roomId'])?['code'], m['box'], m['resolution']?['detail']]) || amountHit(q, [m['resolution']?['expense']]) != null))
        _Hit(t: '${room(m['roomId'])?['code']} — ${m['content']}', s2: '${propName(m['propId'])} · ${m['reporter']} · ${fmtDate(m['date'])}', badge: mStatusBadge(m), go: (c) => nav(c, MaintDetailScreen(m['id']))),
      for (final c0 in L('complaints').where((c) => matchQ(q, [c['content'], c['detail'], tenantName(c['tenantId'])])))
        _Hit(t: c0['content'], s2: 'Phản ánh của ${tenantName(c0['tenantId'])} · ${fmtDate(c0['date'])}', go: (c) => nav(c, TenantDetailScreen(c0['tenantId'], tab: 'reports'))),
    ]);
    add('Bảo trì định kỳ', [
      for (final pm in pmList0().where((pm) => matchQ(q, [pm['equip'], pm['note'], pmRoomCode(pm), propName(pm['propId'])])).take(20))
        _Hit(t: '${pm['equip']} — ${pmRoomCode(pm)}', s2: '${propName(pm['propId'])} · ${pmCycleLabel(pm)}${(pm['nextDate'] ?? '') != '' ? ' · hạn ${fmtDate(pm['nextDate'])}' : ''}', go: (c) => nav(c, PmScreen(pm['id']))),
    ]);
    final ve = L('varExp').where((e) => matchQ(q, [e['note'], e['equip'], e['type'], room(e['roomId'])?['code']]) || amountHit(q, [e['amount']]) != null).toList()..sort((a, b) => (b['date'] as String).compareTo(a['date']));
    add('Chi phí lưu động', [
      for (final e in ve.take(20))
        _Hit(t: '${e['type']} · ${e['equip']}', s2: '${propName(e['propId'])} · ${fmtDate(e['date'])}${(e['note'] ?? '') != '' ? ' · ${e['note']}' : ''}', r: money(e['amount']), go: (c) => nav(c, VarEditScreen(id: e['id']))),
    ]);
    final fx = <_Hit>[];
    for (final p in L('properties')) {
      final recs = (db['fixed'][p['id']] as Map?) ?? {};
      final yms = recs.keys.cast<String>().toList()..sort((a, b) => b.compareTo(a));
      for (final ym in yms) {
        final rec = recs[ym];
        for (final c in fixedCats) {
          final v = rec['items'][c.k];
          if ((matchQ(q, [c.label]) && q.length >= 3 && !sLt(ym, ymAdd(curYM(), -2))) || amountHit(q, [v]) != null) {
            fx.add(_Hit(t: '${c.label} · ${fmtYM(ym)}', s2: '${p['name']}${rec['paid'][c.k] == true ? ' · đã thanh toán' : ' · chưa thanh toán'}', r: money(v), go: (cx) => nav(cx, FixedEditScreen(p['id'], ym))));
          }
        }
      }
    }
    add('Chi phí cố định', fx.take(20).toList());
    add('Tồn kho', [
      for (final k in L('inventory').where((k) => matchQ(q, [k['name'], k['location'], k['note']])))
        _Hit(t: k['name'], s2: k['location'] ?? '', r: '${k['qty']} · ${k['condition']}', go: (c) => stockSheet(c, k)),
    ]);
    add('Thông báo', [
      for (final n in L('notifs').where((n) => matchQ(q, [n['text'], n['title']])).take(15))
        _Hit(t: n['title'] ?? '', s2: '${n['text']} · ${fmtDT(n['time'])}', go: (c) {
          n['read'] = true;
          openRef(c, n['ref']);
        }),
    ]);
  } else if (t0 != null) {
    add('Hóa đơn', [
      for (final h in L('invoices').where((x) => x['tenantId'] == t0['id'] && ['sent', 'paid'].contains(x['status'])).map(invMatch).whereType<({J x, String why})>())
        _Hit(t: 'Hóa đơn ${fmtYM(h.x['period'])}', s2: [h.x['code'], h.why].where((e) => '$e'.isNotEmpty).join(' · '), r: money(invTotal(h.x)), badge: invStatusBadge(h.x), go: (c) => nav(c, TInvoiceScreen(h.x['id']))),
    ]);
    add('Thông báo', [
      for (final n in L('tnotifs').where((n) => n['tenantId'] == t0['id'] && matchQ(q, [n['title'], n['content']])).take(20))
        _Hit(t: n['title'] ?? '', s2: '${n['content']} · ${fmtDT(n['time'])}', go: (c) => openTenantNotif(c, n)),
    ]);
    add('Yêu cầu', [
      for (final m in L('maint').where((m) => m['tenantId'] == t0['id'] && matchQ(q, [m['content'], m['detail'], m['category'], m['resolution']?['detail']])))
        _Hit(t: m['content'], s2: '${m['category']} · ${fmtDate(m['date'])}', badge: mStatusBadge(m), go: (c) => nav(c, TRequestScreen(id: m['id']))),
      for (final c0 in L('complaints').where((c) => c['tenantId'] == t0['id'] && matchQ(q, [c['content'], c['detail']])))
        _Hit(t: c0['content'], s2: 'Phản ánh · ${fmtDate(c0['date'])}', go: (c) => nav(c, TRequestScreen(cid: c0['id']))),
    ]);
    final msgs = L('messages').where((m) => m['tenantId'] == t0['id'] && matchQ(q, [m['text']])).toList();
    add('Tin nhắn', [
      for (final m in msgs.reversed.take(15))
        _Hit(t: m['text'], s2: '${m['from'] == 'owner' ? 'Chủ nhà' : m['from'] == 'tenant' ? 'Bạn' : 'Hệ thống'} · ${fmtDT(m['time'])}', go: (c) => goTab('t_chat', reset: true)),
    ]);
    add('Vi phạm', [
      for (final v in L('violations').where((v) => v['tenantId'] == t0['id'] && matchQ(q, [v['content'], v['handling']])))
        _Hit(t: v['content'], s2: '${fmtDate(v['date'])} · ${v['handling']}', go: (c) {
          TProfileScreen.req.value = 'viol';
          goTab('t_profile', reset: true);
        }),
    ]);
  }
  return g;
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchState();
}

class _SearchState extends State<SearchScreen> with Watch {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final g = searchAll(q);
    final total = g.fold<int>(0, (s, x) => s + x.$2.length);
    return Scr(
      title: 'Tìm kiếm',
      body: [
        TextField(
          autofocus: true,
          onChanged: (v) => setState(() => q = v),
          decoration: InputDecoration(
            hintText: tr(_owner ? 'Tên khách, SĐT, biển số, phòng, số tiền, mã hóa đơn…' : 'Tháng hóa đơn, số tiền, nội dung…'),
            prefixIcon: const Icon(Icons.search, size: 18, color: C.ink3),
          ),
        ),
        const Gap(12),
        if (q.trim().length < 2)
          Note('Gõ ít nhất 2 ký tự. Ví dụ: ${_owner ? 'Tuấn · 59X2 · 0938 · P201 · 507.500 · HD2611' : 'T10 · 507.500 · Wi-Fi'}. Tìm số tiền bằng cách gõ các chữ số (có hoặc không có dấu chấm).')
        else if (total == 0)
          const Empty('search', 'Không tìm thấy kết quả', 'Thử từ khóa khác hoặc bỏ dấu.')
        else ...[
          Text(tr('$total kết quả'), style: tS),
          for (final grp in g) ...[
            Sec('${grp.$1} · ${grp.$2.length}'),
            ListBox([
              for (final it in grp.$2)
                RowItem(
                  leading: it.code,
                  title: it.t,
                  sub: it.s2,
                  wrap: true,
                  trailing: it.r != null || it.badge != null ? RCol(it.r != null ? Text(it.r!, style: tAmt) : const SizedBox(), it.badge) : null,
                  onTap: () => it.go(context),
                ),
            ]),
          ],
        ],
      ],
    );
  }
}
