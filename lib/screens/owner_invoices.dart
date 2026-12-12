// Chủ nhà · Hóa đơn (lập, lô, sửa, đối soát, thanh toán) – chuyển từ 08_owner_invoices.js.
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/util.dart';
import '../core/vietqr.dart';
import '../data/store.dart';
import '../ui/images.dart';
import '../ui/widgets.dart';
import 'search.dart';
import 'owner_overview.dart';
import 'owner_tenants.dart';

/// Nhãn "Đã xem" / "Tự động đối soát" (chỉ chủ nhà thấy).
Widget? seenTag(J? x) {
  if (x == null || Store.i.session?['role'] != 'owner') return null;
  if (x['status'] == 'paid' && x['autoMatched'] == true) return const _Seen('Tự động đối soát', true);
  return x['viewedAt'] != null ? const _Seen('Đã xem', false) : null;
}

class _Seen extends StatelessWidget {
  const _Seen(this.t, this.auto);
  final String t;
  final bool auto;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Text(t, style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, fontWeight: FontWeight.w600, color: auto ? C.green : const Color(0xFF5AA9D6))),
      );
}

Widget nameSeen(String name, J x) => Row(children: [Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: tT)), ?seenTag(x)]);

/// Dòng hóa đơn trong danh sách.
Widget invRow(BuildContext context, J x, {List? sel, ValueChanged<String>? onSel, bool noBadge = false, Widget? Function(J)? screen}) {
  final s = x['status'];
  final noMeter = x['elecMode'] == 'meter' && x['elecNew'] == null && !['sent', 'paid', 'cancelled'].contains(s);
  return RowItem(
    leading: Row(mainAxisSize: MainAxisSize.min, children: [
      if (sel != null) GestureDetector(onTap: () => onSel?.call(x['id']), child: Padding(padding: const EdgeInsets.only(right: 10), child: Cb(sel.contains(x['id'])))),
      CodeBadge(x['roomId'], x['box']),
    ]),
    title: tenantName(x['tenantId']),
    titleW: nameSeen(tenantName(x['tenantId']), x),
    subW: Text.rich(TextSpan(style: tS, children: [
      TextSpan(text: '${prop(x['propId'])?['short'] ?? ''} · ${fmtYM(x['period'])}'),
      if (noMeter) const TextSpan(text: ' · chưa có chỉ số điện', style: TextStyle(color: C.amber)),
    ]), maxLines: 1, overflow: TextOverflow.ellipsis),
    trailing: RCol(Amt(invTotal(x)), noBadge ? null : invStatusBadge(x)),
    onTap: () => nav(context, screen?.call(x) ?? invScreenFor(x)),
  );
}

Widget invScreenFor(J x) => switch (x['status']) {
      'paid' => PaymentDetailScreen(x['id']),
      'sent' => UnpaidDetailScreen(x['id']),
      'cancelled' => InvoiceViewScreen(x['id']),
      _ => InvoiceEditScreen(id: x['id']),
    };

/// Bảng các khoản của hóa đơn.
class InvLines extends StatelessWidget {
  const InvLines(this.x, {super.key});
  final J x;
  Widget ln(String l, String v, {String? d, bool total = false, Color? color}) => Padding(
        padding: EdgeInsets.only(top: total ? 8 : 0, bottom: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l, style: TextStyle(fontSize: total ? 15 : 13.5, fontWeight: total ? FontWeight.w700 : FontWeight.w400)),
              if (d != null && d.isNotEmpty) Text(d, style: const TextStyle(fontSize: 11.5, color: C.ink3)),
            ]),
          ),
          Text(v, style: TextStyle(fontSize: total ? 15 : 13.5, fontWeight: total ? FontWeight.w700 : FontWeight.w600, color: color)),
        ]),
      );
  @override
  Widget build(BuildContext context) {
    final e = invElec(x);
    return Column(children: [
      ln('Tiền thuê ${fmtYM(x['period'])}', money(x['rent'])),
      if (x['elecMode'] == 'flat' ? toNum(x['elecFlat']) > 0 : toNum(x['elecPrice']) > 0)
        ln('Tiền điện', money(e),
          d: x['elecMode'] == 'flat'
              ? 'Phí điện trọn gói'
              : x['elecNew'] == null
                  ? 'Chưa có chỉ số mới'
                  : '${x['elecOld']} → ${x['elecNew']} = ${toNum(x['elecNew']) - toNum(x['elecOld'])} kWh × ${money(x['elecPrice'])}'),
      if (toNum(x['water']) > 0) ln('Tiền nước', money(x['water'])),
      if (toNum(x['wifi']) > 0) ln('Wi-Fi', money(x['wifi'])),
      for (final o in (x['others'] as List?) ?? []) if (toNum(o['amount']) > 0) ln(o['label'], money(o['amount'])),
      if (toNum(x['discount']) > 0) ln('Giảm trừ', '−${money(x['discount'])}', d: x['discountNote'], color: C.green),
      const Divider(height: 1, color: C.line),
      ln('Tổng cộng', money(invTotal(x)), total: true),
    ]);
  }
}

/// Khối QR VietQR + thông tin chuyển khoản.
class QrBlock extends StatelessWidget {
  const QrBlock(this.x, {super.key});
  final J x;
  @override
  Widget build(BuildContext context) {
    final b = invBank(x);
    if (b == null) return const AlertBox('Chưa có tài khoản ngân hàng. Thêm tại Tổng quan → Tài khoản.', kind: 'warn');
    final content = invContent(x);
    Widget meta(String k, String v, [bool copy = false]) => Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k, style: const TextStyle(fontSize: 11.5, color: C.ink3)),
            Row(children: [
              Flexible(child: Text(v, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700))),
              if (copy) ...[const SizedBox(width: 6), Lnk('Sao chép', () => copyText(v))],
            ]),
          ]),
        );
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      GestureDetector(
        onTap: () => showDialog(context: context, useRootNavigator: true, builder: (ctx) => Dialog(backgroundColor: Colors.white, child: Padding(padding: const EdgeInsets.all(16), child: QrBox(invQR(x), size: 280)))),
        child: QrBox(invQR(x)),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          meta('Ngân hàng', bankBy(b['bank']).name),
          meta('Số tài khoản', b['number'], true),
          meta('Chủ tài khoản', b['holder']),
          meta('Số tiền', money(invTotal(x))),
          meta('Nội dung', content, true),
        ]),
      ),
    ]);
  }
}

/// Xem hóa đơn (chỉ đọc) – dùng cho cả chủ nhà và khách.
List<Widget> invView(BuildContext context, J x, String viewer) {
  final t = tenant(x['tenantId']);
  final ev = <(String, String)>[('Tạo hóa đơn', x['createdAt'] ?? '')];
  if (x['sentAt'] != null) ev.add(('Gửi cho khách', x['sentAt']));
  if (x['status'] == 'paid') ev.add(('Thanh toán — ${methodLabel(x['method'])}', x['paidAt']));
  if (x['status'] == 'cancelled') ev.add(('Đã hủy', ''));
  return [
    InvHead('${x['code']} · Kỳ ${fmtYM(x['period'])}', money(invTotal(x)), 'Hạn thanh toán ${fmtDate(x['due'])}', Padding(padding: const EdgeInsets.only(top: 8), child: invStatusBadge(x))),
    const Gap(10),
    KVList([
      KVRow('Nhà', propName(x['propId'])),
      KVRow('Phòng', unitFull(x['roomId'], x['box'])),
      if (viewer == 'owner') KVRow('Khách', t?['name'] ?? '—'),
      if (x['status'] == 'paid') ...[KVRow('Ngày thanh toán', fmtDT(x['paidAt'])), KVRow('Hình thức', methodLabel(x['method']))],
    ]),
    const Sec('Chi tiết'),
    CardBox(child: InvLines(x)),
    if ((x['note'] ?? '') != '') Padding(padding: const EdgeInsets.only(top: 10), child: Note(x['note'])),
    if (x['status'] == 'sent') ...[const Sec('Thanh toán bằng VietQR'), CardBox(child: QrBlock(x))],
    const Sec('Lịch sử'),
    CardBox(
      child: Column(children: [
        for (final e in ev)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              const Icon(Icons.circle, size: 8, color: C.pri),
              const SizedBox(width: 8),
              Expanded(child: Text(e.$1, style: const TextStyle(fontSize: 13.5))),
              Text(e.$2.isEmpty ? '' : fmtDT(e.$2), style: tS),
            ]),
          ),
      ]),
    ),
  ];
}

List<Opt> periodOpts() => [for (final m in [curYM(), ymAdd(curYM(), 1), ymAdd(curYM(), -1)]) (m, 'Kỳ ${fmtYM(m)}')];
List<J> draftPool() => L('invoices').where((x) => x['status'] == 'draft' && x['batchId'] == null).toList();

/* ---------- màn hình chính Hóa đơn ---------- */
class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({super.key});
  static final req = ValueNotifier<Map<String, dynamic>?>(null);
  @override
  State<InvoicesScreen> createState() => _InvoicesState();
}

class _InvoicesState extends State<InvoicesScreen> with Watch {
  String sec = 'send', sub = 'create';
  String? step;
  List<String>? psel;
  List<String> csel = [];
  String period = curYM(), scope = 'all', cprop = 'all', croom = 'all', cq = '';
  String bf = 'open';
  String rsub = 'unpaid', rprop = 'all', rroom = 'all', per = 'all', meth = 'all', rq = '';

  @override
  void initState() {
    super.initState();
    InvoicesScreen.req.addListener(_req);
    _req();
  }

  void _req() {
    final r = InvoicesScreen.req.value;
    if (r == null) return;
    setState(() {
      sec = r['sec'] ?? sec;
      sub = r['sub'] ?? sub;
      step = r['step'] ?? step;
      if (r['addPsel'] != null) psel = [...?psel, r['addPsel']];
      if (r['rmCsel'] != null) csel.remove(r['rmCsel']);
    });
    InvoicesScreen.req.value = null;
  }

  @override
  void dispose() {
    InvoicesScreen.req.removeListener(_req);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pool = draftPool();
    final nOd = L('invoices').where(isOverdue).length;
    List<Widget> body;
    Widget? footer;
    if (sec == 'send') {
      final unsentB = L('batches').where((b) => ['unsent', 'scheduled'].contains(b['status'])).length;
      body = [
        Seg(sub, [('create', 'Lập hóa đơn${pool.isNotEmpty ? ' (${pool.length})' : ''}'), ('saved', 'Hóa đơn đã lưu${unsentB > 0 ? ' ($unsentB)' : ''}')], (v) => setState(() => sub = v)),
        ...(sub == 'create' ? _create(pool) : _saved()),
      ];
      if (sub == 'create') footer = _createFooter(pool);
    } else {
      body = _recon();
    }
    return Scr(
      title: 'Hóa đơn',
      logo: true,
      gbar: const GlobalSearchBar(),
      tabs: TabsBar(sec, [('send', 'Gửi hóa đơn', null), ('recon', 'Đối soát', nOd)], (v) => setState(() => sec = v)),
      body: body,
      footer: footer,
    );
  }

  Widget? _createFooter(List<J> pool) {
    if (step == 'pick' || pool.isEmpty) {
      final n = csel.length;
      return ActionBar(info: 'Đã chọn', infoB: '$n khách', children: [Btn.pri('Tạo ${n > 0 ? n : ''} hóa đơn', n > 0 ? _createDrafts : null, icon: 'plus')]);
    }
    final sel = (psel ?? []).where((id) => pool.any((x) => x['id'] == id)).toList();
    final on = sel.isNotEmpty;
    return Container(
      decoration: const BoxDecoration(color: C.surface, border: Border(top: BorderSide(color: C.line))),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(TextSpan(style: tS, children: [const TextSpan(text: 'Đã chọn '), TextSpan(text: '${sel.length}', style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink)), TextSpan(text: ' hóa đơn · ${money(sumOf(sel.map(invoice), invTotal))}')])),
        const Gap(6),
        BtnRow([
          Btn('Lưu', on ? () => _poolBatch('save') : null, sm: true),
          Btn('Lên lịch gửi', on ? () => _poolBatch('schedule') : null, icon: 'clock', sm: true),
          Btn('Gửi ngay', on ? () => _poolBatch('now') : null, kind: BtnKind.pri, icon: 'send', sm: true),
        ]),
      ]),
    );
  }

  List<Widget> _create(List<J> pool) {
    step ??= pool.isNotEmpty ? 'pool' : 'pick';
    if (pool.isEmpty) step = 'pick';
    final out = <Widget>[];
    if (pool.isNotEmpty) out.add(Seg(step!, [('pool', '1. Hóa đơn đã tạo (${pool.length})'), ('pick', '2. Tạo thêm hóa đơn')], (v) => setState(() => step = v)));
    if (step == 'pool') {
      psel = (psel ?? [for (final x in pool) x['id'] as String]).where((id) => pool.any((x) => x['id'] == id)).toList();
      out.addAll([
        const Text('Kiểm tra và sửa từng hóa đơn, sau đó chọn những hóa đơn cần gửi. Có thể gộp hóa đơn của nhiều nhà, phòng và khách vào cùng một lô.', style: tS),
        Sec('${pool.length} hóa đơn chưa gửi · ${money(sumOf(pool, invTotal))}',
            action: psel!.length == pool.length ? 'Bỏ chọn tất cả' : 'Chọn tất cả', onAction: () => setState(() => psel = psel!.length == pool.length ? [] : [for (final x in pool) x['id'] as String])),
      ]);
      final g = groupBy(pool, (x) => x['propId'] as String);
      for (final pid in g.keys) {
        out.add(Padding(padding: const EdgeInsets.only(top: 8, bottom: 4), child: Text(propName(pid), style: const TextStyle(fontSize: 12.5, color: C.ink3, fontWeight: FontWeight.w600))));
        out.add(ListBox([for (final x in g[pid]!) invRow(context, x, sel: psel, noBadge: true, onSel: (id) => setState(() => psel!.contains(id) ? psel!.remove(id) : psel!.add(id)))]));
      }
      return out;
    }
    bool has(J t) => L('invoices').any((x) => x['tenantId'] == t['id'] && x['period'] == period && x['status'] != 'cancelled');
    var cands = activeTenants().where((t) => !has(t)).toList();
    if (scope == 'prop') cands = cands.where((t) => pidMatch(cprop, t['propId'])).toList();
    if (scope == 'room') cands = cands.where((t) => pidMatch(cprop, t['propId']) && (croom == 'all' || t['roomId'] == croom)).toList();
    if (scope == 'tenant') cands = cands.where((t) => matchQ(cq, [t['name'], t['phone'], unitFull(t['roomId'], t['box'])])).toList();
    cands.sort((a, b) => '${a['propId']}${unitFull(a['roomId'], a['box'])}'.compareTo('${b['propId']}${unitFull(b['roomId'], b['box'])}'));
    csel = csel.where((id) => activeTenants().any((t) => t['id'] == id && !has(t))).toList();
    final done = activeTenants().where(has).length;
    out.addAll([
      CardBox(
        margin: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Kỳ hóa đơn', style: tLabel),
          const Gap(4),
          MonthPick(period, (v) => setState(() => period = v), min: ymAdd(curYM(), -1), max: ymAdd(curYM(), 1), pre: 'Kỳ '),
          const Gap(10),
          const Text('Chọn người nhận', style: tLabel),
          const Gap(6),
          ChipsBar(scope, const [('all', 'Tất cả nhà'), ('prop', 'Theo nhà'), ('room', 'Theo phòng'), ('tenant', 'Theo khách')], (v) => setState(() => scope = v)),
          if (scope == 'prop' || scope == 'room')
            Row(children: [
              Expanded(child: MiniSelect(cprop, propOpts(true), (v) => setState(() {
                    cprop = v;
                    croom = 'all';
                  }))),
              if (scope == 'room') ...[const SizedBox(width: 8), Expanded(child: MiniSelect(croom, roomOpts(cprop, true), (v) => setState(() => croom = v)))],
            ]),
          if (scope == 'tenant') SearchBox(cq, (v) => setState(() => cq = v), ph: 'Tìm tên khách, phòng…'),
        ]),
      ),
      Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('$done khách đã có hóa đơn ${fmtYM(period)} (không hiển thị lại).', style: tS)),
    ]);
    if (cands.isEmpty) return [...out, Empty('check', 'Không còn khách cần lập hóa đơn', 'Tất cả khách trong phạm vi đã có hóa đơn kỳ ${fmtYM(period)}.')];
    out.add(Sec('${cands.length} khách',
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Lnk('Chọn tất cả', () => setState(() => csel = {...csel, for (final t in cands) t['id'] as String}.toList())),
          const Text('  ·  ', style: tS),
          Lnk('Bỏ chọn', () => setState(() => csel = [])),
        ])));
    out.add(ListBox([
      for (final t in cands)
        () {
          final pv = makeInvoice(db, t, period);
          db['seq']['inv'] = (db['seq']['inv'] as int) - 1;
          final noMeter = pv['elecMode'] == 'meter' && pv['elecNew'] == null;
          return RowItem(
            leading: Row(mainAxisSize: MainAxisSize.min, children: [
              GestureDetector(onTap: () => setState(() => csel.contains(t['id']) ? csel.remove(t['id']) : csel.add(t['id'])), child: Padding(padding: const EdgeInsets.only(right: 10), child: Cb(csel.contains(t['id'])))),
              CodeBadge(t['roomId'], t['box']),
            ]),
            title: t['name'],
            subW: Text.rich(TextSpan(style: tS, children: [
              TextSpan(text: '${prop(t['propId'])!['short']} · ${unitFull(t['roomId'], t['box'])}'),
              if (noMeter) const TextSpan(text: ' · chưa ghi chỉ số điện', style: TextStyle(color: C.amber)),
            ]), maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: RCol(Amt(invTotal(pv)), const Text('dự kiến', style: tS)),
            onTap: () => nav(context, InvoiceEditScreen(newFor: t['id'], period: period)),
          );
        }(),
    ]));
    if (cands.any((t) => !isBoxProp(t['propId']) && ((db['meters'][t['roomId']] as Map?) ?? {})[period] == null)) {
      out.add(Padding(padding: const EdgeInsets.only(top: 10), child: Btn('Ghi chỉ số điện trước khi tạo', () => nav(context, const TaskScreen('meter')), icon: 'bolt', block: true)));
    }
    return out;
  }

  void _createDrafts() {
    if (csel.isEmpty) return;
    final made = [for (final id in csel) makeInvoice(db, tenant(id)!, period)];
    (db['invoices'] as List).addAll(made);
    setState(() {
      csel = [];
      step = 'pool';
      psel = [...?psel, for (final x in made) x['id'] as String];
    });
    commit();
    toast('Đã tạo ${made.length} hóa đơn — kiểm tra trước khi gửi');
  }

  Future<void> _poolBatch(String mode) async {
    final ids = (psel ?? []).where((id) => invoice(id) != null && invoice(id)!['status'] == 'draft' && invoice(id)!['batchId'] == null).toList();
    if (ids.isEmpty) return;
    final tot = money(sumOf(ids.map(invoice), invTotal));
    if (mode == 'schedule') {
      final at = await scheduleSheet(context, null, '${ids.length} hóa đơn · $tot');
      if (at == null) return;
      createBatch(ids, 'schedule', at);
      setState(() {
        psel = [];
        sub = 'saved';
      });
      commit();
      toast('Đã lên lịch gửi ${ids.length} hóa đơn lúc ${fmtDT(at)}');
      return;
    }
    if (mode == 'save') {
      createBatch(ids, 'save');
      setState(() {
        psel = [];
        sub = 'saved';
      });
      commit();
      toast('Đã lưu lô ${ids.length} hóa đơn (chưa gửi)');
      return;
    }
    if (!mounted || !await confirmBox(context, title: 'Gửi hóa đơn ngay?', msg: 'Gửi ${ids.length} hóa đơn ($tot) tới khách. Hóa đơn đã gửi sẽ không thể chỉnh sửa.', ok: 'Gửi ngay')) return;
    createBatch(ids, 'now');
    psel = [];
    commit();
    toast('Đã gửi ${ids.length} hóa đơn');
  }

  List<Widget> _saved() {
    final list = L('batches').where((b) => bf == 'all' || (bf == 'open' ? ['unsent', 'scheduled'].contains(b['status']) : b['status'] == bf)).toList()..sort((a, b) => (b['createdAt'] as String).compareTo(a['createdAt']));
    return [
      ChipsBar(bf, const [('open', 'Chưa gửi & đã lên lịch'), ('unsent', 'Chưa gửi'), ('scheduled', 'Đã lên lịch'), ('sent', 'Đã gửi'), ('cancelled', 'Đã hủy'), ('all', 'Tất cả')], (v) => setState(() => bf = v)),
      if (list.isEmpty)
        const Empty('receipt', 'Không có lô hóa đơn', 'Tạo hóa đơn ở tab Lập hóa đơn rồi lưu hoặc lên lịch gửi.')
      else
        ListBox([
          for (final b in list)
            () {
              final live = (b['invoiceIds'] as List).map(invoice).whereType<J>().where((x) => x['status'] != 'cancelled').toList();
              final st = b['status'];
              return RowItem(
                leading: IconChip(st == 'scheduled' ? 'clock' : st == 'sent' ? 'send' : 'receipt', st == 'scheduled' ? 'blue' : st == 'sent' ? 'green' : 'amber'),
                title: b['name'],
                subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Tạo ${fmtDT(b['createdAt'])} · ${live.length} hóa đơn · ${moneyShort(sumOf(live, invTotal))}', style: tS),
                  Text(st == 'sent' ? 'Đã gửi ${fmtDT(b['sentAt'])}' : st == 'scheduled' ? 'Gửi lúc ${fmtDT(b['scheduledAt'])}' : st == 'cancelled' ? 'Đã hủy' : 'Chưa đặt lịch', style: tS),
                ]),
                trailing: batchStatusBadge(b),
                onTap: () => nav(context, BatchScreen(b['id'])),
              );
            }(),
        ]),
    ];
  }

  List<Widget> _recon() {
    bool base(J x) => pidMatch(rprop, x['propId']) && (rroom == 'all' || x['roomId'] == rroom) && (per == 'all' || x['period'] == per) && matchQ(rq, [tenantName(x['tenantId']), unitFull(x['roomId'], x['box'])]);
    final paid = L('invoices').where((x) => x['status'] == 'paid' && base(x)).toList();
    final unpaid = L('invoices').where((x) => x['status'] == 'sent' && base(x)).toList();
    final periods = L('invoices').where((x) => ['sent', 'paid'].contains(x['status'])).map((x) => x['period'] as String).toSet().toList()..sort((a, b) => b.compareTo(a));
    final out = <Widget>[
      Seg(rsub, [('unpaid', 'Chưa thanh toán (${unpaid.length})'), ('paid', 'Đã thanh toán (${paid.length})')], (v) => setState(() => rsub = v)),
      Row(children: [
        Expanded(child: MiniSelect(rprop, propOpts(true), (v) => setState(() {
              rprop = v;
              rroom = 'all';
            }))),
        const SizedBox(width: 6),
        Expanded(child: MiniSelect(rroom, roomOpts(rprop, true), (v) => setState(() => rroom = v))),
        const SizedBox(width: 6),
        Expanded(child: MonthPick(per, (v) => setState(() => per = v), min: periods.isNotEmpty ? periods.last : curYM(), max: periods.isNotEmpty ? periods.first : curYM(), allLabel: 'Mọi kỳ')),
      ]),
      const Gap(10),
      SearchBox(rq, (v) => setState(() => rq = v), ph: 'Tìm theo tên khách hoặc phòng'),
    ];
    if (rsub == 'paid') {
      final list = paid.where((x) => meth == 'all' || x['method'] == meth).toList()..sort((a, b) => (b['paidAt'] as String).compareTo(a['paidAt']));
      out.addAll([
        ChipsBar(meth, const [('all', 'Tất cả'), ('transfer', 'Chuyển khoản'), ('cash', 'Tiền mặt')], (v) => setState(() => meth = v)),
        PillSum([('${list.length} khoản đã thu', money(sumOf(list, invTotal)), C.pri)]),
        if (list.isEmpty)
          const Empty('cash', 'Chưa có khoản thanh toán')
        else
          ListBox([
            for (final x in list)
              RowItem(
                leading: CodeBadge(x['roomId'], x['box']),
                title: tenantName(x['tenantId']),
                titleW: nameSeen(tenantName(x['tenantId']), x),
                sub: '${prop(x['propId'])!['short']} · ${fmtYM(x['period'])} · ${fmtDT(x['paidAt'])}',
                trailing: RCol(Amt(invTotal(x)), Bdg(methodLabel(x['method']), x['method'] == 'cash' ? 'amber' : 'blue')),
                onTap: () => nav(context, PayHistoryScreen(x['tenantId'], inv: x['id'])),
              ),
          ]),
      ]);
      return out;
    }
    unpaid.sort((a, b) => (a['due'] as String).compareTo(b['due']));
    final od = unpaid.where(isOverdue).toList();
    out.addAll([
      Grid2([Stat('Chưa thu', money(sumOf(unpaid, invTotal)), sm: true), Stat('Quá hạn (${od.length})', money(sumOf(od, invTotal)), sm: true, color: C.red)]),
      const Gap(10),
      if (unpaid.isEmpty)
        const Empty('check', 'Không có hóa đơn chưa thanh toán')
      else
        ListBox([
          for (final x in unpaid)
            RowItem(
              leading: CodeBadge(x['roomId'], x['box']),
              title: tenantName(x['tenantId']),
              titleW: nameSeen(tenantName(x['tenantId']), x),
              sub: '${prop(x['propId'])!['short']} · ${fmtYM(x['period'])} · hạn ${fmtDate(x['due'])}',
              trailing: RCol(Amt(invTotal(x)), invStatusBadge(x)),
              onTap: () => nav(context, UnpaidDetailScreen(x['id'])),
            ),
        ]),
    ]);
    return out;
  }
}

/// Sheet chọn thời gian gửi. Trả về 'YYYY-MM-DDTHH:MM' hoặc null.
Future<String?> scheduleSheet(BuildContext context, String? cur0, [String? label]) async {
  final d = DateTime.now().add(const Duration(days: 1));
  final fm = FormCtl({'at': cur0 ?? dtstr(DateTime(d.year, d.month, d.day, 8))});
  String? result;
  await openSheet(
    context,
    title: 'Lên lịch gửi',
    body: (ctx, setS) => [
      if (label != null) Note(label),
      FDate(fm, 'at', 'Ngày và giờ gửi', req: true, time: true),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final q in const [('Sau 2 phút (thử)', 'm2'), ('8:00 sáng mai', 'tm8'), ('19:00 hôm nay', 't19'), ('Ngày 1 tháng sau', 'm1')])
          ChipX(q.$1, false, () {
            final n = DateTime.now();
            final x = switch (q.$2) {
              'tm8' => DateTime(n.year, n.month, n.day + 1, 8),
              't19' => DateTime(n.year, n.month, n.day, 19),
              'm1' => DateTime(n.year, n.month + 1, 1, 8),
              _ => n.add(const Duration(minutes: 2)),
            };
            fm.set('at', dtstr(x));
          }),
      ]),
      const Gap(10),
      const Text('Lô sẽ tự gửi đúng giờ khi ứng dụng đang mở. Trước giờ gửi vẫn có thể sửa hóa đơn, người nhận và thời gian.', style: tS),
    ],
    footer: (ctx, _) => [
      Btn('Hủy', () => Navigator.pop(ctx)),
      Btn.pri('Xác nhận lịch gửi', () {
        if (!fm.validate([('at', 'Chọn thời gian trong tương lai', (v) => v != null && v.toString().isNotEmpty && !sLe(v, nowStr()))])) return;
        result = fm.s('at');
        Navigator.pop(ctx);
      }),
    ],
  );
  fm.dispose();
  return result;
}

/* ---------- lô hóa đơn ---------- */
class BatchScreen extends StatefulWidget {
  const BatchScreen(this.id, {super.key});
  final String id;
  @override
  State<BatchScreen> createState() => _BatchState();
}

class _BatchState extends State<BatchScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final b = batch(widget.id)!;
    final inv = (b['invoiceIds'] as List).map(invoice).whereType<J>().toList();
    final open = ['unsent', 'scheduled'].contains(b['status']);
    final live = inv.where((x) => x['status'] != 'cancelled').toList();
    Widget kv(String k, String v) => Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(k, style: tS), Text(v, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))]));
    return Scr(
      title: 'Lô hóa đơn',
      sub: b['name'],
      body: [
        CardBox(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [batchStatusBadge(b), const Spacer(), Text('Tạo ${fmtDT(b['createdAt'])}', style: tS)]),
            const Gap(10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              kv('Số hóa đơn', '${live.length}'),
              kv('Tổng tiền', moneyShort(sumOf(live, invTotal))),
              kv(b['status'] == 'sent' ? 'Đã gửi' : 'Thời gian gửi', b['status'] == 'sent' ? fmtDT(b['sentAt']) : b['scheduledAt'] != null ? fmtDT(b['scheduledAt']) : 'Chưa đặt'),
            ]),
            if (b['status'] == 'sent') ...[
              const Gap(10),
              Row(children: [
                Expanded(child: Text.rich(TextSpan(style: const TextStyle(fontSize: 12.5), children: [const TextSpan(text: 'Đã thanh toán: '), TextSpan(text: '${live.where((x) => x['status'] == 'paid').length}', style: const TextStyle(fontWeight: FontWeight.w700, color: C.pri))]))),
                Expanded(child: Text.rich(TextSpan(style: const TextStyle(fontSize: 12.5), children: [const TextSpan(text: 'Chưa thanh toán: '), TextSpan(text: '${live.where((x) => x['status'] == 'sent').length}', style: const TextStyle(fontWeight: FontWeight.w700, color: C.red))]))),
              ]),
            ],
          ]),
        ),
        if (open) ...[
          const Gap(10),
          BtnRow([
            Btn(b['scheduledAt'] != null ? 'Sửa giờ gửi' : 'Lên lịch', () => _time(b), icon: 'clock', sm: true),
            Btn('Thêm người nhận', () => _add(b), icon: 'plus', sm: true),
          ]),
          const Gap(10),
          const AlertBox('Lô chưa gửi: có thể sửa từng hóa đơn (số tiền, thông tin thanh toán), bỏ bớt người nhận hoặc hủy.'),
        ] else if (b['status'] == 'sent') ...[
          const Gap(10),
          const AlertBox('Hóa đơn đã gửi không thể chỉnh sửa.'),
        ],
        const Sec('Hóa đơn trong lô'),
        ListBox([
          for (final x in inv)
            Column(children: [
              invRow(context, x),
              if (open && x['status'] != 'cancelled')
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                  child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Btn('Bỏ khỏi lô', () {
                      (b['invoiceIds'] as List).remove(x['id']);
                      x['batchId'] = null;
                      x['status'] = 'draft';
                      if ((b['invoiceIds'] as List).isEmpty) b['status'] = 'cancelled';
                      commit();
                      toast('Đã chuyển hóa đơn về danh sách chưa gửi');
                    }, kind: BtnKind.ghost, sm: true),
                    const SizedBox(width: 6),
                    Btn('Hủy hóa đơn', () => invCancel(context, x), kind: BtnKind.danger, sm: true),
                  ]),
                ),
            ]),
        ]),
        if (open) ...[
          const Gap(14),
          Btn('Hủy cả lô', () async {
            if (!await confirmBox(context, title: 'Hủy lô hóa đơn?', msg: 'Tất cả hóa đơn chưa gửi trong lô sẽ bị hủy. Khách sẽ không nhận được các hóa đơn này.', ok: 'Hủy lô', cancel: 'Không', danger: true)) return;
            cancelBatch(b);
            commit();
            toast('Đã hủy lô hóa đơn');
          }, kind: BtnKind.danger, icon: 'x', block: true),
        ],
      ],
      footer: open
          ? ActionBar(children: [
              Btn.pri('Gửi ngay', () async {
                final n = (b['invoiceIds'] as List).where((id) => invoice(id)?['status'] != 'cancelled').length;
                if (n == 0) return toast('Lô không còn hóa đơn để gửi', 'info');
                if (!await confirmBox(context, title: 'Gửi lô hóa đơn ngay?', msg: '$n hóa đơn sẽ được gửi tới khách ngay bây giờ. Sau khi gửi không thể chỉnh sửa.', ok: 'Gửi ngay')) return;
                sendBatch(b);
                commit();
                toast('Đã gửi $n hóa đơn');
              }, icon: 'send', block: true),
            ])
          : null,
    );
  }

  Future<void> _time(J b) async {
    final at = await scheduleSheet(context, b['scheduledAt'], b['name']);
    if (at == null) return;
    b['scheduledAt'] = at;
    b['status'] = 'scheduled';
    for (final id in b['invoiceIds'] as List) {
      final x = invoice(id);
      if (x != null && x['status'] == 'draft') x['status'] = 'scheduled';
    }
    commit();
    toast('Đã đặt lịch ${fmtDT(at)}');
  }

  Future<void> _add(J b) async {
    final sel = <String>[];
    await openSheet(
      context,
      title: 'Thêm hóa đơn vào lô',
      body: (ctx, setS) {
        final pool = draftPool();
        if (pool.isEmpty) return [const Empty('receipt', 'Không có hóa đơn chưa gửi', 'Tạo hóa đơn mới ở tab Lập hóa đơn trước.')];
        return [
          const Text('Chọn hóa đơn đã tạo (chưa thuộc lô nào) để thêm vào lô này.', style: tS),
          const Gap(8),
          ListBox([
            for (final x in pool)
              RowItem(
                leading: Row(mainAxisSize: MainAxisSize.min, children: [Cb(sel.contains(x['id'])), const SizedBox(width: 10), CodeBadge(x['roomId'], x['box'])]),
                title: tenantName(x['tenantId']),
                sub: '${prop(x['propId'])!['short']} · ${fmtYM(x['period'])}',
                trailing: Amt(invTotal(x)),
                onTap: () => setS(() => sel.contains(x['id']) ? sel.remove(x['id']) : sel.add(x['id'])),
              ),
          ]),
        ];
      },
      footer: (ctx, _) => [
        Btn('Hủy', () => Navigator.pop(ctx)),
        Btn.pri('Thêm vào lô', () {
          for (final id in sel) {
            final x = invoice(id)!;
            x['batchId'] = b['id'];
            x['status'] = b['status'] == 'scheduled' ? 'scheduled' : 'draft';
            (b['invoiceIds'] as List).add(id);
          }
          b['name'] = (b['name'] as String).replaceFirst(RegExp(r'\d+ khách$'), '${(b['invoiceIds'] as List).length} khách');
          Navigator.pop(ctx);
          commit();
          toast('Đã thêm ${sel.length} hóa đơn');
        }),
      ],
    );
  }
}

Future<void> invCancel(BuildContext context, J x, {bool popAfter = false}) async {
  if (!await confirmBox(context, title: 'Hủy hóa đơn?', msg: 'Hủy hóa đơn ${x['code']} của ${tenantName(x['tenantId'])} (${money(invTotal(x))}). Bạn có thể tạo lại hóa đơn mới cho khách sau.', ok: 'Hủy hóa đơn', cancel: 'Không', danger: true)) return;
  cancelInvoice(x['id']);
  if (popAfter && context.mounted) Navigator.pop(context);
  commit();
  toast('Đã hủy hóa đơn');
}

/* ---------- sửa / tạo hóa đơn ---------- */
class InvoiceEditScreen extends StatefulWidget {
  const InvoiceEditScreen({super.key, this.id, this.newFor, this.period});
  final String? id, newFor, period;
  @override
  State<InvoiceEditScreen> createState() => _InvoiceEditState();
}

class _InvoiceEditState extends State<InvoiceEditScreen> with Watch {
  late J base;
  late FormCtl fm;
  final others = <(TextEditingController, TextEditingController)>[];

  @override
  void initState() {
    super.initState();
    final x = widget.id != null ? invoice(widget.id) : null;
    if (x != null) {
      base = x;
    } else {
      base = makeInvoice(db, tenant(widget.newFor)!, widget.period!);
      db['seq']['inv'] = (db['seq']['inv'] as int) - 1;
    }
    fm = FormCtl({
      'rent': base['rent'], 'elecOld': base['elecOld']?.toString() ?? '', 'elecNew': base['elecNew']?.toString() ?? '', 'elecPrice': base['elecPrice'], 'elecFlat': base['elecFlat'],
      'water': base['water'], 'wifi': base['wifi'], 'discount': toNum(base['discount']) > 0 ? base['discount'] : null, 'discountNote': base['discountNote'] ?? '',
      'due': base['due'], 'note': base['note'] ?? '', 'bankId': base['bankId'] ?? '',
    });
    for (final o in (base['others'] as List?) ?? []) {
      others.add((TextEditingController(text: o['label']), TextEditingController(text: fmtNum(o['amount']))));
    }
  }

  @override
  void dispose() {
    fm.dispose();
    for (final o in others) {
      o.$1.dispose();
      o.$2.dispose();
    }
    super.dispose();
  }

  J fromForm() {
    final f = fm.f;
    int n(String k) => parseMoney(f[k]);
    return {
      ...base,
      'rent': n('rent'), 'elecOld': fm.s('elecOld').isEmpty ? null : n('elecOld'), 'elecNew': fm.s('elecNew').isEmpty ? null : n('elecNew'),
      'elecPrice': n('elecPrice'), 'elecFlat': n('elecFlat'), 'water': n('water'), 'wifi': n('wifi'), 'discount': n('discount'), 'discountNote': fm.s('discountNote'),
      'due': fm.s('due'), 'note': fm.s('note'), 'bankId': fm.s('bankId').isEmpty ? null : fm.s('bankId'),
      'others': [
        for (final o in others)
          if (o.$1.text.isNotEmpty || o.$2.text.isNotEmpty) {'label': o.$1.text.isEmpty ? 'Khoản khác' : o.$1.text, 'amount': parseMoney(o.$2.text)},
      ],
    };
  }

  void upd(_) => setState(() {});

  @override
  Widget build(BuildContext context) {
    final x = widget.id != null ? invoice(widget.id) : null;
    if (x != null && ['sent', 'paid', 'cancelled'].contains(x['status'])) {
      return Scr(
        title: 'Chi tiết hóa đơn',
        sub: x['code'],
        body: invView(context, x, 'owner'),
        footer: x['status'] == 'sent' ? ActionBar(children: [Btn.pri('Đối soát hóa đơn này', () => nav(context, UnpaidDetailScreen(x['id'])), block: true)]) : null,
      );
    }
    final b = base;
    final tmp = fromForm();
    final t = tenant(b['tenantId']);
    final rb = resolveBank(b['propId'], b['roomId']);
    final bt = x?['batchId'] != null ? batch(x!['batchId']) : null;
    return Scr(
      title: widget.newFor != null ? 'Hóa đơn mới' : 'Chi tiết hóa đơn',
      sub: x != null ? x['code'] : fmtYM(widget.period!),
      body: [
        if (x != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(spacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              invStatusBadge(x),
              if (bt != null) Text('Thuộc lô: ${bt['name']}${bt['scheduledAt'] != null ? ' · gửi ${fmtDT(bt['scheduledAt'])}' : ''}', style: tS),
            ]),
          ),
        KVList([KVRow('Nhà', propName(b['propId'])), KVRow('Phòng', unitFull(b['roomId'], b['box'])), KVRow('Khách', t?['name'] ?? '—'), KVRow('Kỳ', fmtYM(b['period']))]),
        const Sec('Khoản thu'),
        FText(fm, 'rent', 'Tiền thuê', req: true, money: true, onChanged: upd),
        if (b['elecMode'] == 'meter') ...[
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: FText(fm, 'elecOld', 'Chỉ số cũ', number: true, onChanged: upd)),
            const SizedBox(width: 6),
            Expanded(child: FText(fm, 'elecNew', 'Chỉ số mới', number: true, onChanged: upd)),
            const SizedBox(width: 6),
            Expanded(child: FText(fm, 'elecPrice', 'Đơn giá/kWh', money: true, onChanged: upd)),
          ]),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: fm.s('elecNew').isEmpty
                ? const Text('Chưa có chỉ số mới — tiền điện đang tính 0đ', style: TextStyle(fontSize: 12.5, color: C.amber))
                : Text.rich(TextSpan(style: const TextStyle(fontSize: 12.5), children: [
                    const TextSpan(text: 'Tiền điện: '),
                    TextSpan(text: money(invElec(tmp)), style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: ' (${toNum(tmp['elecNew']) - toNum(tmp['elecOld'])} kWh)'),
                  ])),
          ),
        ] else
          FText(fm, 'elecFlat', 'Phí điện (cố định)', money: true, onChanged: upd),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: FText(fm, 'water', 'Tiền nước', money: true, onChanged: upd)),
          const SizedBox(width: 8),
          Expanded(child: FText(fm, 'wifi', 'Wi-Fi', money: true, onChanged: upd)),
        ]),
        Field(
          label: 'Khoản khác',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < others.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(children: [
                  Expanded(flex: 14, child: TextField(controller: others[i].$1, onChanged: upd, style: const TextStyle(fontSize: 13.5), decoration: const InputDecoration(hintText: 'Tên khoản'))),
                  const SizedBox(width: 6),
                  Expanded(flex: 10, child: TextField(controller: others[i].$2, onChanged: upd, keyboardType: TextInputType.number, style: const TextStyle(fontSize: 13.5), decoration: const InputDecoration(hintText: 'Số tiền'))),
                  IconButton(
                    tooltip: 'Xóa khoản',
                    icon: const Icon(Icons.close, size: 18, color: C.ink2),
                    onPressed: () => setState(() {
                      final o = others.removeAt(i);
                      o.$1.dispose();
                      o.$2.dispose();
                    }),
                  ),
                ]),
              ),
            Btn('Thêm khoản', () => setState(() => others.add((TextEditingController(), TextEditingController()))), icon: 'plus', sm: true),
          ]),
        ),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: FText(fm, 'discount', 'Giảm trừ', money: true, onChanged: upd)),
          const SizedBox(width: 8),
          Expanded(child: FText(fm, 'discountNote', 'Lý do giảm', ph: 'VD: Bù ngày cúp nước')),
        ]),
        FDate(fm, 'due', 'Hạn thanh toán', req: true, onChanged: upd),
        FSelect(
          fm,
          'bankId',
          'Tài khoản nhận tiền',
          [('', 'Tự động — ${rb != null ? '${bankBy(rb['bank']).name} ${rb['number']}' : 'chưa có'}'), for (final k in L('banks')) (k['id'] as String, '${bankBy(k['bank']).name} · ${k['number']} · ${k['holder']}')],
          onChanged: upd,
        ),
        FText(fm, 'note', 'Ghi chú trên hóa đơn', lines: 2, ph: 'VD: Vui lòng ghi đúng nội dung chuyển khoản'),
        const Sec('Xem trước hóa đơn'),
        CardBox(child: InvLines(tmp)),
        const Sec('Mã VietQR'),
        CardBox(child: QrBlock(tmp)),
        if (x != null) ...[const Gap(14), Btn('Hủy hóa đơn', () => invCancel(context, x, popAfter: true), kind: BtnKind.danger, block: true)],
      ],
      footer: ActionBar(info: 'Tổng cộng', infoB: money(invTotal(tmp)), children: [
        Btn('Hủy', () => Navigator.pop(context)),
        Btn.pri(widget.newFor != null ? 'Tạo hóa đơn' : 'Lưu', _save),
      ]),
    );
  }

  void _save() {
    if (!fm.validate([
      ('rent', 'Nhập tiền thuê', (v) => (v ?? '').toString().trim().isNotEmpty && parseMoney(v) >= 0),
      ('due', 'Chọn hạn thanh toán', null),
      ('elecNew', 'Chỉ số mới phải ≥ chỉ số cũ', (v) => (v ?? '').toString().isEmpty || fm.s('elecOld').isEmpty || parseMoney(v) >= parseMoney(fm.f['elecOld'])),
    ])) {
      return;
    }
    final data = fromForm();
    if (widget.newFor != null) {
      db['seq']['inv'] = (db['seq']['inv'] as int) + 1;
      final seq = db['seq']['inv'];
      final p = data['period'] as String;
      data['id'] = 'i$seq';
      data['code'] = 'HD${p.substring(2, 4)}${p.substring(5)}-$seq';
      data['createdAt'] = nowStr();
      (db['invoices'] as List).add(data);
      InvoicesScreen.req.value = {'addPsel': data['id'], 'rmCsel': data['tenantId'], 'step': 'pool'};
      Navigator.pop(context);
      commit();
      toast('Đã tạo hóa đơn ${data['code']}');
      return;
    }
    final x = invoice(widget.id)!;
    for (final k in ['rent', 'elecOld', 'elecNew', 'elecPrice', 'elecFlat', 'water', 'wifi', 'discount', 'discountNote', 'due', 'note', 'bankId', 'others']) {
      x[k] = data[k];
    }
    if (x['elecNew'] != null && x['elecMode'] == 'meter') {
      final m = (db['meters'][x['roomId']] ??= <String, dynamic>{}) as Map;
      m[x['period']] = x['elecNew'];
    }
    Navigator.pop(context);
    commit();
    toast('Đã lưu hóa đơn ${x['code']}');
  }
}

class InvoiceViewScreen extends StatelessWidget {
  const InvoiceViewScreen(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context) {
    final x = invoice(id)!;
    return Scr(title: 'Hóa đơn', sub: x['code'], body: invView(context, x, 'owner'));
  }
}

/* ---------- đối soát hóa đơn chưa thanh toán ---------- */
class UnpaidDetailScreen extends StatefulWidget {
  const UnpaidDetailScreen(this.id, {super.key});
  final String id;
  @override
  State<UnpaidDetailScreen> createState() => _UnpaidState();
}

class _UnpaidState extends State<UnpaidDetailScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final x = invoice(widget.id)!;
    if (x['status'] == 'paid') return PaymentDetailScreen(x['id']);
    if (x['status'] != 'sent') return Scr(title: 'Đối soát hóa đơn', sub: x['code'], body: invView(context, x, 'owner'));
    final t = tenant(x['tenantId']);
    final all = L('invoices').where((i) => i['tenantId'] == x['tenantId'] && ['sent', 'paid'].contains(i['status'])).toList()..sort((a, b) => (b['period'] as String).compareTo(a['period']));
    final owe = all.where((i) => i['status'] == 'sent').toList();
    final prev = all.where((i) => i['id'] != x['id']).toList();
    return Scr(
      title: 'Đối soát hóa đơn',
      sub: x['code'],
      body: [
        CardBox(
          child: Row(children: [
            CodeBadge(x['roomId'], x['box']),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Flexible(child: Text(t?['name'] ?? '—', style: const TextStyle(fontWeight: FontWeight.w700))), ?seenTag(x)]),
                Text(x['viewedAt'] != null ? 'Khách đã xem hóa đơn lúc ${fmtDT(x['viewedAt'])}' : 'Khách chưa mở xem hóa đơn', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: x['viewedAt'] != null ? const Color(0xFF5AA9D6) : C.ink3)),
                Text(placeLabel(x['roomId'], x['box']), style: tS),
              ]),
            ),
            if (t != null) Btn('Hồ sơ', () => nav(context, TenantDetailScreen(t['id'])), sm: true),
          ]),
        ),
        const Gap(10),
        Grid2([
          CardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Hóa đơn này', style: TextStyle(fontSize: 12, color: C.ink3)), Text(money(invTotal(x)), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)), const Gap(3), invStatusBadge(x)])),
          Stat('Tổng công nợ hiện tại', money(sumOf(owe, invTotal)), sm: true, color: C.red, sub: '${owe.length} hóa đơn chưa trả'),
        ]),
        Sec('Chi tiết hóa đơn ${fmtYM(x['period'])}'),
        CardBox(
          child: Column(children: [
            InvLines(x),
            const Divider(color: C.line),
            for (final kv in [('Mã hóa đơn', x['code']), ('Gửi lúc', fmtDT(x['sentAt'])), ('Hạn thanh toán', fmtDate(x['due'])), ('Nội dung CK', invContent(x))])
              Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [Text(kv.$1, style: tS), const Spacer(), Text(kv.$2, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))])),
          ]),
        ),
        const Sec('Lịch sử thanh toán trước đây'),
        if (prev.isEmpty)
          const CardBox(child: Text('Đây là hóa đơn đầu tiên của khách.', style: tS))
        else
          ListBox([
            for (final i in prev)
              RowItem(
                title: '${fmtYM(i['period'])} · ${money(invTotal(i))}',
                sub: i['status'] == 'paid' ? '${methodLabel(i['method'])} · ${fmtDT(i['paidAt'])}' : 'Hạn ${fmtDate(i['due'])}',
                trailing: invStatusBadge(i),
              ),
          ]),
      ],
      footer: ActionBar(children: [
        Btn('Nhắc', () async {
          if (!await confirmBox(context, title: 'Gửi nhắc thanh toán', msg: 'Gửi nhắc ${tenantName(x['tenantId'])} thanh toán hóa đơn ${fmtYM(x['period'])} (${money(invTotal(x))})?', ok: 'Gửi nhắc nhở')) return;
          sendReminders([x['id']]);
          commit();
          toast('Đã gửi nhắc nhở');
        }, icon: 'bell'),
        Btn.pri('Xác nhận thủ công', () => manualPay(context, x), icon: 'cash'),
      ]),
    );
  }
}

Future<void> manualPay(BuildContext context, J x) async {
  final fm = FormCtl({'date': today(), 'time': nowStr().substring(11), 'note': '', 'method': ''});
  var review = false;
  var done = false;
  await openSheet(
    context,
    title: 'Xác nhận khách đã thanh toán',
    body: (ctx, setS) => [
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(children: [
          Expanded(child: Container(height: 4, margin: const EdgeInsets.only(right: 6), decoration: BoxDecoration(color: C.pri, borderRadius: BorderRadius.circular(2)))),
          Expanded(child: Container(height: 4, decoration: BoxDecoration(color: review ? C.pri : C.line, borderRadius: BorderRadius.circular(2)))),
        ]),
      ),
      if (!review) ...[
        Note('${tenantName(x['tenantId'])} · ${placeLabel(x['roomId'], x['box'])}\nHóa đơn ${x['code']} · ${fmtYM(x['period'])}'),
        Field(
          label: 'Số tiền nhận',
          hint: 'Xác nhận thủ công áp dụng khi khách đã trả đủ số tiền của hóa đơn.',
          child: Container(width: double.infinity, padding: const EdgeInsets.all(11), decoration: BoxDecoration(color: C.surface2, border: Border.all(color: C.line2), borderRadius: BorderRadius.circular(8)), child: Text(money(invTotal(x)), style: const TextStyle(fontWeight: FontWeight.w700))),
        ),
        ListenableBuilder(
          listenable: fm,
          builder: (_, _) {
            final bk = invBank(x);
            return Field(
              label: 'Hình thức thanh toán',
              req: true,
              err: fm.err['method'],
              hint: fm.f['method'] == 'transfer' && bk != null ? 'Tài khoản nhận: ${bankBy(bk['bank']).name} · ${bk['number']} · nội dung “${invContent(x)}”' : null,
              child: BtnRow([
                Btn('Tiền mặt', () => fm.set('method', 'cash'), kind: fm.f['method'] == 'cash' ? BtnKind.pri : BtnKind.normal, icon: 'cash'),
                Btn('Chuyển khoản', () => fm.set('method', 'transfer'), kind: fm.f['method'] == 'transfer' ? BtnKind.pri : BtnKind.normal, icon: 'bank'),
              ]),
            );
          },
        ),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: FDate(fm, 'date', 'Ngày thanh toán', req: true)),
          const SizedBox(width: 8),
          Expanded(
            child: ListenableBuilder(
              listenable: fm,
              builder: (_, _) => Field(
                label: 'Giờ',
                child: InkWell(
                  onTap: () async {
                    final p = fm.s('time').split(':');
                    final t = await showTimePicker(context: ctx, initialTime: TimeOfDay(hour: int.tryParse(p[0]) ?? 12, minute: int.tryParse(p.length > 1 ? p[1] : '0') ?? 0));
                    if (t != null) fm.set('time', '${pad(t.hour)}:${pad(t.minute)}');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
                    decoration: BoxDecoration(border: Border.all(color: C.line2), borderRadius: BorderRadius.circular(8)),
                    child: Row(children: [Expanded(child: Text(fm.s('time'))), const Icon(Icons.schedule, size: 16, color: C.ink3)]),
                  ),
                ),
              ),
            ),
          ),
        ]),
        FText(fm, 'note', 'Ghi chú', lines: 2, ph: 'VD: Nhận tại văn phòng, người thu: chị Hạnh / khách chuyển sai nội dung, đã kiểm tra sao kê'),
      ] else ...[
        const Text('Kiểm tra lại', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const Gap(10),
        KVList([
          KVRow('Khách', tenantName(x['tenantId'])),
          KVRow('Phòng', unitFull(x['roomId'], x['box'])),
          KVRow('Hóa đơn', '${x['code']} · ${fmtYM(x['period'])}'),
          KVRow('Số tiền', money(invTotal(x)), bold: true),
          KVRow('Ngày thanh toán', '${fmtDate(fm.s('date'))} ${fm.s('time')}'),
          KVRow('Hình thức', methodLabel(fm.f['method']), bold: true),
          if (fm.s('note').isNotEmpty) KVRow('Ghi chú', fm.s('note')),
        ]),
        const Gap(10),
        const Text('Sau khi xác nhận: hóa đơn chuyển sang Đã thanh toán, cập nhật lịch sử thanh toán của khách, doanh thu và tạo thông báo.', style: tS),
      ],
    ],
    footer: (ctx, setS) => review
        ? [
            Btn('Quay lại', () => setS(() => review = false)),
            Btn.pri('Xác nhận hoàn tất', () {
              final m = '${fm.f['method']}';
              payInvoice(x['id'], m, '${fm.s('date')}T${fm.s('time').isEmpty ? '12:00' : fm.s('time')}', true);
              if (fm.s('note').isNotEmpty) x['note'] = '${(x['note'] ?? '') != '' ? '${x['note']} · ' : ''}${m == 'cash' ? 'Thu tiền mặt: ' : 'Xác nhận chuyển khoản: '}${fm.s('note')}';
              done = true;
              Navigator.pop(ctx);
              commit();
              toast('Đã xác nhận thanh toán — ${methodLabel(m).toLowerCase()}');
            }),
          ]
        : [
            Btn('Hủy', () => Navigator.pop(ctx)),
            Btn.pri('Tiếp tục', () {
              if (!fm.validate([
                ('method', 'Chọn hình thức thanh toán: Tiền mặt hoặc Chuyển khoản', (v) => v == 'cash' || v == 'transfer'),
                ('date', 'Chọn ngày thanh toán (không sau hôm nay)', (v) => v != null && v.toString().isNotEmpty && sLe(v, today())),
              ])) {
                return;
              }
              setS(() => review = true);
            }),
          ],
  );
  fm.dispose();
  if (done && context.mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => PaymentDetailScreen(x['id'])));
}

/* ---------- chi tiết thanh toán ---------- */
class PaymentDetailScreen extends StatefulWidget {
  const PaymentDetailScreen(this.id, {super.key});
  final String id;
  @override
  State<PaymentDetailScreen> createState() => _PaymentState();
}

class _PaymentState extends State<PaymentDetailScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final x = invoice(widget.id)!;
    if (x['status'] != 'paid') return Scr(title: 'Chi tiết thanh toán', sub: x['code'], body: invView(context, x, 'owner'));
    final t = tenant(x['tenantId']);
    final hist = L('invoices').where((i) => i['tenantId'] == x['tenantId'] && i['status'] == 'paid').toList()..sort((a, b) => (b['paidAt'] as String).compareTo(a['paidAt']));
    final bk = invBank(x);
    return Scr(
      title: 'Chi tiết thanh toán',
      sub: x['code'],
      body: [
        InvHead('Đã thanh toán · ${methodLabel(x['method'])}', money(invTotal(x)), fmtDT(x['paidAt'])),
        if (x['autoMatched'] == true && x['txn'] != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: AlertBox('', kind: 'ok', child: Text.rich(TextSpan(style: const TextStyle(fontSize: 13, color: C.green), children: [
              const TextSpan(text: 'Tự động đối soát', style: TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: ' — biến động số dư +${money(x['txn']['amount'])}${(x['txn']['fromBank'] ?? '') != '' ? ' từ ${x['txn']['fromBank']}' : ''}, nội dung “${x['txn']['content']}” khớp hóa đơn lúc ${fmtDT(x['txn']['at'])}.'),
            ]))),
          ),
        const Gap(12),
        KVList([
          KVRow('Khách', null, vw: t != null ? Lnk('${t['name']} ›', () => nav(context, TenantDetailScreen(t['id']))) : const Text('—')),
          KVRow('Phòng', placeLabel(x['roomId'], x['box'])),
          KVRow('Hóa đơn', '${x['code']} · ${fmtYM(x['period'])}'),
          KVRow('Số tiền', money(invTotal(x))),
          KVRow('Ngày thanh toán', fmtDT(x['paidAt'])),
          KVRow('Hình thức', methodLabel(x['method'])),
          if (x['method'] == 'transfer') ...[
            KVRow('Tài khoản nhận', bk != null ? '${bankBy(bk['bank']).name} · ${bk['number']}' : '—'),
            KVRow('Nội dung CK', invContent(x)),
          ],
        ]),
        const Sec('Chi tiết hóa đơn'),
        CardBox(child: InvLines(x)),
        Sec('Lịch sử thanh toán của khách', action: 'Xem tất cả', onAction: () => nav(context, PayHistoryScreen(x['tenantId']))),
        ListBox([for (final i in hist) RowItem(title: fmtYM(i['period']), sub: '${fmtDT(i['paidAt'])} · ${methodLabel(i['method'])}', trailing: Amt(invTotal(i)))]),
      ],
    );
  }
}

class PayHistoryScreen extends StatefulWidget {
  const PayHistoryScreen(this.id, {super.key, this.inv});
  final String id;
  final String? inv;
  @override
  State<PayHistoryScreen> createState() => _PayHistoryState();
}

class _PayHistoryState extends State<PayHistoryScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final t = tenant(widget.id);
    final all = L('invoices').where((i) => i['tenantId'] == widget.id && i['status'] != 'cancelled').toList()
      ..sort((a, b) {
        final c = (b['period'] as String).compareTo(a['period']);
        return c != 0 ? c : (b['createdAt'] ?? '').toString().compareTo((a['createdAt'] ?? '').toString());
      });
    final owe = all.where((i) => i['status'] == 'sent').toList(), paid = all.where((i) => i['status'] == 'paid').toList();
    return Scr(
      title: 'Lịch sử thanh toán',
      sub: tenantName(widget.id),
      body: [
        CardBox(
          child: Row(children: [
            if (t != null) ...[CodeBadge(t['roomId'], t['box']), const SizedBox(width: 10)],
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(tenantName(widget.id), style: const TextStyle(fontWeight: FontWeight.w700)), if (t != null) Text(placeLabel(t['roomId'], t['box']), style: tS)])),
          ]),
        ),
        const Gap(10),
        Row(children: [
          Expanded(child: Stat('Đã trả', moneyShort(sumOf(paid, invTotal)), sm: true, color: C.green)),
          const SizedBox(width: 8),
          Expanded(child: Stat('Còn nợ', moneyShort(sumOf(owe, invTotal)), sm: true, color: owe.isNotEmpty ? C.red : null)),
          const SizedBox(width: 8),
          Expanded(child: Stat('Số hóa đơn', '${all.length}', sm: true)),
        ]),
        const Sec('Tất cả hóa đơn & giao dịch'),
        if (all.isEmpty)
          const Empty('receipt', 'Chưa có hóa đơn')
        else
          ListBox([
            for (final x in all)
              RowItem(
                bg: widget.inv == x['id'] ? C.priSoft : null,
                title: '${fmtYM(x['period'])} · ${x['code']}',
                sub: x['status'] == 'paid' ? 'Trả ${fmtDT(x['paidAt'])} · ${methodLabel(x['method'])}' : x['status'] == 'sent' ? 'Hạn ${fmtDate(x['due'])}' : 'Chưa gửi',
                trailing: RCol(Amt(invTotal(x)), invStatusBadge(x)),
                onTap: () => nav(context, invScreenFor(x)),
              ),
          ]),
      ],
    );
  }
}
