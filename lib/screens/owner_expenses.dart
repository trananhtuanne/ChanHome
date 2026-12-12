// Chủ nhà · Chi phí (cố định, lưu động) – chuyển từ 09_owner_exp_maint.js.
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../ui/chart.dart';
import '../ui/images.dart';
import '../ui/widgets.dart';
import 'search.dart';
import 'owner_maint.dart';
import 'pm.dart';

const vtypeIcon = <String, (String, String)>{
  'Bảo trì': ('wrench', 'amber'),
  'Mua mới': ('plus', 'green'),
  'Thay thế': ('repeat', 'blue'),
  'Hoa hồng': ('users', 'violet'),
  'Chi phí khác': ('wallet', 'violet'),
};

Widget varRow(BuildContext context, J e) {
  final ic0 = vtypeIcon[e['type']] ?? vtypeIcon['Chi phí khác']!;
  final r = e['roomId'] != null ? room(e['roomId']) : null;
  return RowItem(
    leading: IconChip(ic0.$1, ic0.$2),
    title: '${e['type']} · ${e['equip']}',
    subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${propName(e['propId'])}${r != null ? ' · ${r['code']}' : ''} · ${fmtDate(e['date'])}${e['maintId'] != null ? ' · từ bảo trì' : ''}', style: tS, maxLines: 1, overflow: TextOverflow.ellipsis),
      if ((e['note'] ?? '') != '') Text(e['note'], style: tS, maxLines: 1, overflow: TextOverflow.ellipsis),
    ]),
    trailing: Amt(toNum(e['amount'])),
    onTap: () => nav(context, VarEditScreen(id: e['id'])),
  );
}

List<Opt> monthOptsAll() => [for (var m = curYM(); !sLt(m, dataStart); m = ymAdd(m, -1)) (m, fmtYM(m))];

/// Trình sửa chi phí cố định (dùng chung cho tab Chi phí và màn hình riêng).
class FixedCtl {
  FixedCtl(this.fprop, this.fym, this.refresh) {
    load();
  }
  String fprop, fym;
  final VoidCallback refresh;
  FormCtl fm = FormCtl();

  void load() {
    final rec = (db['fixed'][fprop] ?? {})[fym];
    final f = <String, dynamic>{};
    for (final c in fixedCats) {
      f['fx_${c.k}'] = rec != null && toNum(rec['items'][c.k]) != 0 ? fmtNum(rec['items'][c.k]) : '';
      f['fp_${c.k}'] = rec != null && rec['paid'][c.k] == true;
      final pr = rec?['proof']?[c.k];
      f['pf_${c.k}'] = pr != null ? List.of((pr['imgs'] as List?) ?? const []) : <dynamic>[];
      f['pn_${c.k}'] = pr?['note'] ?? '';
    }
    fm.dispose();
    fm = FormCtl(f);
  }

  void go(String p, String y) {
    fprop = p;
    fym = y;
    load();
    refresh();
  }

  num total() => fixedCats.fold<num>(0, (a, c) => a + fm.m('fx_${c.k}'));

  List<Widget> body(BuildContext context) {
    final rec = (db['fixed'][fprop] ?? {})[fym];
    final prev = (db['fixed'][fprop] ?? {})[ymAdd(fym, -1)];
    final hist = ((db['fixed'][fprop] as Map?)?.keys.cast<String>().toList() ?? [])..sort((a, b) => b.compareTo(a));
    return [
      ListenableBuilder(
        listenable: fm,
        builder: (_, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: MiniSelect(fprop, propOpts(), (v) => go(v, fym))),
            const SizedBox(width: 8),
            Expanded(child: MonthPick(fym, (v) => go(fprop, v))),
          ]),
          const Gap(10),
          if (rec != null)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Đã nhập · cập nhật ${fmtDT(rec['updatedAt'])}. Có thể sửa và lưu lại.', style: tS))
          else
            AlertBox('', kind: 'warn', child: Row(children: [
              Expanded(child: Text('Chưa nhập chi phí cố định ${fmtYM(fym)}.', style: const TextStyle(fontSize: 13, color: C.amber))),
              if (prev != null)
                Lnk('Lấy số tháng trước', () {
                  for (final c in fixedCats) {
                    fm.set('fx_${c.k}', toNum(prev['items'][c.k]) != 0 ? fmtNum(prev['items'][c.k]) : '');
                    fm.f['fp_${c.k}'] = false;
                  }
                  refresh();
                  toast('Đã điền theo tháng trước — kiểm tra và lưu');
                }),
            ])),
          ListBox([
            for (final c in fixedCats)
              () {
                final k = 'fx_${c.k}';
                final e = fm.err[k];
                return RowItem(
                  title: '',
                  titleW: Text.rich(TextSpan(style: tT, children: [TextSpan(text: c.label), const TextSpan(text: '  Lịch sử ›', style: TextStyle(color: C.pri, fontSize: 12, fontWeight: FontWeight.w600))])),
                  onTap: () => nav(context, FixedCatHistoryScreen(fprop, c.k)),
                  subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (prev != null) Text('Tháng trước: ${money(prev['items'][c.k])}', style: tS),
                    if (fm.f['fp_${c.k}'] == true) _proofLink(context, c),
                    if (e != null) Text(e, style: const TextStyle(fontSize: 12, color: C.red)),
                  ]),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                      width: 120,
                      child: TextField(
                        controller: fm.ctl(k, money: true),
                        textAlign: TextAlign.right,
                        keyboardType: TextInputType.number,
                        onChanged: (v) {
                          final d = v.replaceAll(RegExp(r'\D'), '');
                          final t = d.isEmpty ? '' : fmtNum(int.parse(d));
                          if (t != v) fm.ctl(k).value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
                          refresh();
                        },
                        style: const TextStyle(fontSize: 13.5),
                        decoration: InputDecoration(hintText: '0', contentPadding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: e != null ? C.red : C.line2))),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Tooltip(
                      message: 'Đã thanh toán',
                      child: GestureDetector(onTap: () => fm.set('fp_${c.k}', !(fm.f['fp_${c.k}'] == true)), child: Cb(fm.f['fp_${c.k}'] == true)),
                    ),
                  ]),
                );
              }(),
          ]),
          const Padding(padding: EdgeInsets.only(top: 6, right: 2), child: Align(alignment: Alignment.centerRight, child: Text('Ô vuông bên phải: đã thanh toán', style: tS))),
        ]),
      ),
      const Sec('Các tháng đã nhập'),
      ListBox([
        for (final ym in hist.take(12))
          () {
            final r = db['fixed'][fprop][ym];
            final unpaid = fixedCats.where((c) => toNum(r['items'][c.k]) > 0 && r['paid'][c.k] != true).length;
            return RowItem(
              bg: ym == fym ? C.priSoft : null,
              title: fmtYM(ym),
              sub: unpaid > 0 ? '$unpaid khoản chưa thanh toán' : 'Đã thanh toán đủ',
              trailing: Amt(sumOf<dynamic>((r['items'] as Map).values, toNum)),
              onTap: () => go(fprop, ym),
            );
          }(),
      ]),
    ];
  }

  Widget _proofLink(BuildContext context, ({String k, String label}) c) {
    final im = (fm.f['pf_${c.k}'] as List?) ?? const [];
    final nt = '${fm.f['pn_${c.k}'] ?? ''}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Lnk(im.isNotEmpty || nt.isNotEmpty ? 'Chứng từ: ${im.isNotEmpty ? '${im.length} ảnh' : ''}${im.isNotEmpty && nt.isNotEmpty ? ' · ' : ''}${nt.isNotEmpty ? 'có ghi chú' : ''} · sửa' : 'Thêm ảnh / ghi chú thanh toán', () => _proofSheet(context, c)),
      if (nt.isNotEmpty) Text(nt, style: tS),
    ]);
  }

  Future<void> _proofSheet(BuildContext context, ({String k, String label}) c) async {
    final pf = FormCtl({'imgs': List.of((fm.f['pf_${c.k}'] as List?) ?? const []), 'note': fm.f['pn_${c.k}'] ?? ''});
    var saved = false;
    await openSheet(
      context,
      title: '${c.label} · ${fmtYM(fym)}',
      body: (ctx, setS) => [
        const Padding(padding: EdgeInsets.only(bottom: 10), child: Text('Không bắt buộc. Lưu ảnh biên lai / chuyển khoản và ghi chú cho khoản đã thanh toán.', style: tS)),
        Field(
          label: 'Ảnh chứng từ',
          child: ThumbRow(
            pf.f['imgs'],
            onAdd: () async {
              final got = await pickImages(ctx);
              if (got.isNotEmpty) setS(() => (pf.f['imgs'] as List).addAll(got));
            },
            onRemove: (i) => setS(() => (pf.f['imgs'] as List).removeAt(i)),
          ),
        ),
        FText(pf, 'note', 'Ghi chú', lines: 2, ph: 'VD: CK Vietcombank ngày 05/11, mã GD 1234'),
      ],
      footer: (ctx, _) => [
        Btn('Hủy', () => Navigator.pop(ctx)),
        Btn.pri('Lưu', () {
          fm.f['pf_${c.k}'] = pf.f['imgs'];
          fm.f['pn_${c.k}'] = pf.s('note');
          saved = true;
          Navigator.pop(ctx);
        }),
      ],
    );
    pf.dispose();
    if (saved) save();
  }

  Widget footer() => ActionBar(info: 'Tổng chi phí cố định', infoB: money(total()), children: [Btn.pri('Lưu', save)]);

  void save() {
    fm.err = {};
    for (final c in fixedCats) {
      final v = fm.s('fx_${c.k}');
      if (v.isNotEmpty && !RegExp(r'^[\d.\s]+$').hasMatch(v)) fm.err['fx_${c.k}'] = 'Số tiền không hợp lệ';
    }
    if (fixedCats.every((c) => fm.m('fx_${c.k}') == 0)) fm.err['fx_nha'] = 'Nhập ít nhất một khoản chi phí';
    if (fm.err.isNotEmpty) {
      fm.refresh();
      toast('Vui lòng kiểm tra số liệu', 'alert');
      return;
    }
    final fx = (db['fixed'][fprop] ??= <String, dynamic>{}) as Map;
    final old = fx[fym];
    final items = {for (final c in fixedCats) c.k: fm.m('fx_${c.k}')};
    final paid = {for (final c in fixedCats) c.k: fm.f['fp_${c.k}'] == true};
    final proof = <String, dynamic>{
      for (final c in fixedCats)
        if (paid[c.k]! && ((fm.f['pf_${c.k}'] as List).isNotEmpty || '${fm.f['pn_${c.k}']}'.trim().isNotEmpty)) c.k: {'imgs': fm.f['pf_${c.k}'], 'note': '${fm.f['pn_${c.k}']}'.trim()},
    };
    fx[fym] = {'items': items, 'paid': paid, 'proof': proof, 'updatedAt': nowStr()};
    final p = prop(fprop)!;
    final tot = items.values.fold<num>(0, (a, b) => a + b);
    notify('expense', 'Chi phí cố định', '${old != null ? 'Đã cập nhật' : 'Đã ghi'} chi phí cố định ${p['name']} tháng ${fmtYM(fym)}: ${money(tot)}.', {'kind': 'fixed', 'propId': p['id'], 'ym': fym}, p['id']);
    for (final c in fixedCats) {
      if (paid[c.k]! && items[c.k]! > 0 && !(old != null && old['paid'][c.k] == true)) {
        notify('expense', 'Chi phí cố định', 'Đã đóng ${c.label.toLowerCase()} ${p['name']} tháng ${fmtYM(fym)} (${money(items[c.k])}).', {'kind': 'fixed', 'propId': p['id'], 'ym': fym, 'cat': c.k}, p['id']);
      }
    }
    load();
    commit();
    toast('Đã lưu chi phí cố định ${fmtYM(fym)}');
  }
}

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});
  @override
  State<ExpensesScreen> createState() => _ExpensesState();
}

class _ExpensesState extends State<ExpensesScreen> with Watch {
  String etab = 'fixed';
  late final FixedCtl fc = FixedCtl('p1', curYM(), () => setState(() {}));
  String vprop = 'all', vroom = 'all', vtype = 'all', vequip = 'all', vfrom = ymAdd(curYM(), -2), vto = curYM(), q = '';

  @override
  void dispose() {
    fc.fm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tabs = TabsBar(etab, const [('fixed', 'Chi phí cố định', null), ('var', 'Chi phí lưu động', null)], (v) => setState(() => etab = v));
    if (etab == 'fixed') return Scr(title: 'Chi phí', logo: true, gbar: const GlobalSearchBar(), tabs: tabs, body: fc.body(context), footer: fc.footer());
    final since = sLe(vfrom, vto) ? vfrom : vto, until = sLe(vfrom, vto) ? vto : vfrom;
    final list = L('varExp').where((e) => pidMatch(vprop, e['propId']) && (vroom == 'all' || e['roomId'] == vroom) && (vtype == 'all' || e['type'] == vtype) && (vequip == 'all' || e['equip'] == vequip) && !sLt((e['date'] as String).substring(0, 7), since) && sLe((e['date'] as String).substring(0, 7), until) && matchQ(q, [e['note'], e['equip'], e['type']])).toList()
      ..sort((a, b) => (b['date'] as String).compareTo(a['date']));
    return Stack(children: [
      Scr(title: 'Chi phí', logo: true, gbar: const GlobalSearchBar(), tabs: tabs, body: [
        Row(children: [
          Expanded(child: MiniSelect(vprop, propOpts(true), (v) => setState(() {
                vprop = v;
                vroom = 'all';
              }))),
          const SizedBox(width: 8),
          Expanded(child: MiniSelect(vroom, roomOpts(vprop, true), (v) => setState(() => vroom = v))),
        ]),
        const Gap(8),
        MiniSelect(vequip, [('all', 'Tất cả hạng mục'), for (final e in equips) (e, e)], (v) => setState(() => vequip = v)),
        const Gap(8),
        Row(children: [
          const Text('Từ ', style: tS),
          Expanded(child: MonthPick(vfrom, (v) => setState(() => vfrom = v))),
          const Text('  đến ', style: tS),
          Expanded(child: MonthPick(vto, (v) => setState(() => vto = v))),
        ]),
        if (sLt(vto, vfrom)) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Đã tự đảo lại: từ ${fmtYM(since)} đến ${fmtYM(until)}', style: tS)),
        const Gap(10),
        ChipsBar(vtype, [('all', 'Tất cả loại'), for (final t in varTypes) (t, t)], (v) => setState(() => vtype = v)),
        SearchBox(q, (v) => setState(() => q = v), ph: 'Tìm theo ghi chú'),
        PillSum([('${list.length} khoản', money(sumOf(list, (e) => toNum(e['amount']))), null)]),
        if (list.isEmpty) const Empty('wallet', 'Không có chi phí phù hợp', 'Thử đổi bộ lọc.') else ListBox([for (final e in list) varRow(context, e)]),
        const SizedBox(height: 70),
      ]),
      Positioned(
        right: 14,
        bottom: 14,
        child: FloatingActionButton.extended(
          heroTag: 'addvar',
          backgroundColor: C.pri,
          foregroundColor: Colors.white,
          onPressed: () => nav(context, const VarEditScreen()),
          icon: const Icon(Icons.add),
          label: const Text('Thêm chi phí', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
      ),
    ]);
  }
}

class FixedEditScreen extends StatefulWidget {
  const FixedEditScreen(this.pid, this.ym, {super.key});
  final String pid, ym;
  @override
  State<FixedEditScreen> createState() => _FixedEditState();
}

class _FixedEditState extends State<FixedEditScreen> with Watch {
  late final FixedCtl fc = FixedCtl(widget.pid, widget.ym, () => setState(() {}));
  @override
  void dispose() {
    fc.fm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scr(title: 'Chi phí cố định', sub: '${propName(fc.fprop)} · ${fmtYM(fc.fym)}', body: fc.body(context), footer: fc.footer());
}

/* ---------- chi phí lưu động ---------- */
class VarEditScreen extends StatefulWidget {
  const VarEditScreen({super.key, this.id});
  final String? id;
  @override
  State<VarEditScreen> createState() => _VarEditState();
}

class _VarEditState extends State<VarEditScreen> with Watch {
  J? get e => widget.id == null ? null : L('varExp').cast<J?>().firstWhere((x) => x!['id'] == widget.id, orElse: () => null);
  late final FormCtl fm;

  @override
  void initState() {
    super.initState();
    final x = e;
    fm = FormCtl(x != null
        ? {'type': x['type'], 'equip': x['equip'], 'amount': x['amount'], 'note': x['note'], 'propId': x['propId'], 'roomId': x['roomId'] ?? '', 'date': x['date'], 'receipt': x['receipt'] == null ? <dynamic>[] : List.of(x['receipt'] is List ? x['receipt'] : [x['receipt']])}
        : {'type': 'Bảo trì', 'equip': 'Máy lạnh', 'amount': '', 'note': '', 'propId': firstPropId(), 'roomId': '', 'date': today(), 'receipt': <dynamic>[]});
  }

  @override
  void dispose() {
    fm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final x = e;
    final m = x?['maintId'] != null ? maintById(x!['maintId']) : null;
    return ListenableBuilder(
      listenable: fm,
      builder: (_, _) => Scr(
        title: widget.id != null ? 'Chi phí lưu động' : 'Thêm chi phí lưu động',
        body: [
          if (m != null) AlertBox('', child: Row(children: [const Text('Tạo từ bảo trì: ', style: TextStyle(fontSize: 13, color: C.blue)), Flexible(child: Lnk('${m['content']} ›', () => nav(context, MaintDetailScreen(m['id'])), color: C.blue))])),
          FChips(fm, 'type', 'Loại chi phí', [for (final t in varTypes) (t, t)], req: true),
          FSelect(fm, 'equip', 'Thiết bị / hạng mục', [for (final t in equips) (t, t)], req: true),
          FText(fm, 'amount', 'Số tiền', req: true, money: true),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: FSelect(fm, 'propId', 'Nhà', propOpts(), req: true, onChanged: (_) => fm.f['roomId'] = '')),
            const SizedBox(width: 8),
            Expanded(child: FSelect(fm, 'roomId', 'Phòng', [('', 'Khu vực chung'), ...roomOpts(fm.f['propId'])])),
          ]),
          FDate(fm, 'date', 'Ngày chi', req: true),
          FText(fm, 'note', 'Ghi chú', lines: 3, ph: 'VD: Đổi từ tủ 90L lên tủ 125L'),
          Field(
            label: 'Ảnh hóa đơn / chứng từ (không bắt buộc)',
            child: ThumbRow(
              fm.f['receipt'],
              onAdd: () async {
                final got = await pickImages(context);
                if (got.isNotEmpty) fm.set('receipt', [...fm.f['receipt'], ...got]);
              },
              onRemove: (i) => fm.set('receipt', [...fm.f['receipt']]..removeAt(i)),
            ),
          ),
          Btn('Lịch sử', () => nav(context, EquipHistoryScreen(fm.s('propId'), fm.s('roomId').isEmpty ? null : fm.s('roomId'), fm.s('equip'))), icon: 'clock', block: true),
          const Gap(8),
          if (x != null)
            Btn('Xóa khoản chi', () async {
              if (!await confirmBox(context, title: 'Xóa khoản chi?', msg: 'Khoản chi sẽ bị xóa khỏi lịch sử và báo cáo tài chính.', ok: 'Xác nhận xóa', danger: true)) return;
              (db['varExp'] as List).remove(x);
              if (context.mounted) Navigator.pop(context);
              commit();
              toast('Đã xóa khoản chi');
            }, kind: BtnKind.danger, icon: 'trash', block: true),
        ],
        footer: ActionBar(children: [Btn('Hủy', () => Navigator.pop(context)), Btn.pri('Lưu', _save)]),
      ),
    );
  }

  void _save() {
    if (!fm.validate([
      ('type', 'Chọn loại', null),
      ('equip', 'Chọn thiết bị', null),
      ('amount', 'Nhập số tiền lớn hơn 0', (v) => parseMoney(v) > 0),
      ('date', 'Chọn ngày (không sau hôm nay)', (v) => v != null && v.toString().isNotEmpty && sLe(v, today())),
    ])) {
      return;
    }
    var x = e;
    final isNew = x == null;
    if (x == null) {
      x = {'id': uid('v'), 'maintId': null};
      (db['varExp'] as List).insert(0, x);
    }
    final rc = fm.f['receipt'] as List;
    x.addAll({'type': fm.s('type'), 'equip': fm.s('equip'), 'amount': fm.m('amount'), 'note': fm.s('note'), 'propId': fm.s('propId'), 'roomId': fm.s('roomId').isEmpty ? null : fm.s('roomId'), 'date': fm.s('date'), 'receipt': rc.isEmpty ? null : rc});
    if (isNew) {
      notify('expense', 'Chi phí lưu động', 'Đã ghi ${(x['type'] as String).toLowerCase()} ${(x['equip'] as String).toLowerCase()} — ${propName(x['propId'])}${x['roomId'] != null ? ' ${room(x['roomId'])!['code']}' : ''}: ${money(x['amount'])}.', {'kind': 'expense', 'id': x['id']}, x['propId']);
    }
    Navigator.pop(context);
    commit();
    toast(isNew ? 'Đã thêm chi phí — báo cáo đã cập nhật' : 'Đã lưu thay đổi');
  }
}

/// Lịch sử một khoản chi phí cố định 12 tháng gần nhất (o_fixed_cat – v7).
class FixedCatHistoryScreen extends StatefulWidget {
  const FixedCatHistoryScreen(this.pid, this.cat, {super.key});
  final String pid, cat;
  @override
  State<FixedCatHistoryScreen> createState() => _FixedCatHistoryState();
}

class _FixedCatHistoryState extends State<FixedCatHistoryScreen> with Watch {
  late String cprop = widget.pid;

  void openMonth(String ym) => nav(context, cprop == 'all' ? FixedMonthScreen('all', ym, widget.cat) : FixedEditScreen(cprop, ym));

  @override
  Widget build(BuildContext context) {
    final label = fixedLabel(widget.cat);
    final months = monthsRange(ymAdd(curYM(), -11), curYM());
    final rows = [
      for (final ym in months)
        () {
          final recs = [for (final pp in L('properties').where((pp) => pidMatch(cprop, pp['id']))) if ((db['fixed'][pp['id']] ?? {})[ym] != null) (db['fixed'][pp['id']] as Map)[ym]];
          return (ym: ym, entered: recs.isNotEmpty, amt: sumOf<dynamic>(recs, (r) => toNum(r['items'][widget.cat])), unpaid: recs.where((r) => toNum(r['items'][widget.cat]) > 0 && r['paid'][widget.cat] != true).length, n: recs.length);
        }(),
    ];
    final withData = rows.where((r) => r.entered).toList();
    final total = sumOf(withData, (r) => r.amt);
    final avg = withData.isEmpty ? 0 : total / withData.length;
    final byAmt = [...withData]..sort((a, b) => b.amt.compareTo(a.amt));
    final maxR = byAmt.isEmpty ? null : byAmt.first, minR = byAmt.isEmpty ? null : byAmt.last;
    final last = withData.isNotEmpty ? withData.last : null, prevR = withData.length > 1 ? withData[withData.length - 2] : null;
    return Scr(
      title: label,
      sub: '${cprop == 'all' ? 'Tất cả nhà' : propName(cprop)} · 12 tháng gần nhất',
      body: [
        MiniSelect(cprop, propOpts(true), (v) => setState(() => cprop = v)),
        const Gap(10),
        PillSum([('Tổng ${label.toLowerCase()} · ${withData.length} tháng có dữ liệu', money(total), null)]),
        Row(children: [
          Expanded(child: Stat('Trung bình/tháng', moneyShort(avg), sm: true)),
          const SizedBox(width: 8),
          Expanded(child: Stat('Cao nhất', maxR != null ? moneyShort(maxR.amt) : '—', sm: true, sub: maxR != null ? fmtYM(maxR.ym) : null)),
          const SizedBox(width: 8),
          Expanded(child: Stat('Thấp nhất', minR != null ? moneyShort(minR.amt) : '—', sm: true, sub: minR != null ? fmtYM(minR.ym) : null)),
        ]),
        if (withData.isEmpty)
          Empty('wallet', 'Chưa có dữ liệu', 'Chưa nhập ${label.toLowerCase()} trong 12 tháng gần nhất.')
        else ...[
          const Gap(10),
          CardBox(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Biến động ${label.toLowerCase()} theo tháng${last != null && prevR != null ? ' · tháng gần nhất ${last.amt >= prevR.amt ? 'tăng' : 'giảm'} ${fmtPct(pct((last.amt - prevR.amt).abs(), prevR.amt == 0 ? 1 : prevR.amt))} so với tháng trước' : ''}', style: tS),
              BarChart(
                groups: [for (final r in rows) ChartGroup('T${int.parse(r.ym.substring(5))}/${r.ym.substring(2, 4)}', long: fmtYM(r.ym))],
                series: [ChartSeries(label, C.fixed, [for (final r in rows) r.amt])],
                onTap: (i) => openMonth(rows[i].ym),
                hint: false,
              ),
              const Text('Chạm vào cột để xem chi tiết tháng', style: tS),
            ]),
          ),
          const Sec('Lịch sử từng tháng'),
          ListBox([
            for (final r in rows.reversed)
              RowItem(
                title: fmtYM(r.ym),
                sub: '${!r.entered ? 'Chưa nhập chi phí cố định' : r.unpaid > 0 ? '${r.unpaid} nhà chưa thanh toán' : 'Đã thanh toán'}${cprop == 'all' && r.entered ? ' · ${r.n} nhà' : ''}',
                trailing: r.entered ? Amt(r.amt) : const Bdg('Chưa nhập'),
                chev: true,
                onTap: () => openMonth(r.ym),
              ),
          ]),
        ],
      ],
    );
  }
}

/// Một khoản chi phí cố định của tất cả nhà trong một tháng.
class FixedMonthScreen extends StatefulWidget {
  const FixedMonthScreen(this.pid, this.ym, this.cat, {super.key});
  final String pid, ym, cat;
  @override
  State<FixedMonthScreen> createState() => _FixedMonthState();
}

class _FixedMonthState extends State<FixedMonthScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final label = fixedLabel(widget.cat);
    final recs = [for (final pp in L('properties').where((pp) => pidMatch(widget.pid, pp['id']))) (pp: pp, r: (db['fixed'][pp['id']] ?? {})[widget.ym])];
    return Scr(
      title: '$label ${fmtYM(widget.ym)}',
      sub: widget.pid == 'all' ? 'Tất cả nhà' : propName(widget.pid),
      body: [
        PillSum([('Tổng ${label.toLowerCase()}', money(sumOf(recs.where((o) => o.r != null), (o) => toNum(o.r['items'][widget.cat]))), null)]),
        ListBox([
          for (final o in recs)
            RowItem(
              title: o.pp['name'],
              sub: o.r != null ? 'Tổng chi phí cố định tháng: ${money(sumOf<dynamic>((o.r['items'] as Map).values, toNum))} · cập nhật ${fmtDT(o.r['updatedAt'])}' : 'Chưa nhập',
              wrap: true,
              trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                if (o.r != null) Amt(toNum(o.r['items'][widget.cat])),
                if (o.r != null && toNum(o.r['items'][widget.cat]) > 0) o.r['paid'][widget.cat] == true ? const Bdg('Đã thanh toán', 'green') : const Bdg('Chưa thanh toán', 'amber'),
                const SizedBox(height: 4),
                Btn(o.r != null ? 'Sửa' : 'Nhập', () => nav(context, FixedEditScreen(o.pp['id'], widget.ym)), icon: 'edit', sm: true),
              ]),
            ),
        ]),
      ],
    );
  }
}

/* ---------- lịch sử sửa chữa & bảo trì của một thiết bị ---------- */
class EqEv {
  EqEv(this.date, this.kind, this.id, this.title, this.sub, this.cost, this.done, [this.expId]);
  final String date, kind, id, title, sub;
  final num cost;
  final bool done;
  final String? expId;
}

List<EqEv> equipEvents(String propId, String? roomId, String equip) {
  final ev = <EqEv>[];
  final used = <String>{};
  for (final e in L('varExp').where((e) => e['propId'] == propId && e['roomId'] == roomId && e['equip'] == equip)) {
    final m = e['maintId'] != null ? maintById(e['maintId']) : null;
    if (m != null) used.add(m['id']);
    ev.add(EqEv(e['date'], m != null ? 'maint' : 'exp', m != null ? m['id'] : e['id'], m != null ? m['content'] : ((e['note'] ?? '') != '' ? e['note'] : e['type']), '${e['type']}${m != null ? ' · ${m['reporter'] ?? ''}' : ''}', toNum(e['amount']), true, e['id']));
  }
  for (final m in L('maint').where((m) => m['propId'] == propId && m['roomId'] == roomId && !used.contains(m['id']) && (m['resolution']?['equip'] == equip || equipOf[m['category']] == equip || m['category'] == equip))) {
    ev.add(EqEv(m['date'], 'maint', m['id'], m['content'], '${m['reporter'] ?? ''} · ${m['status'] == 'done' ? 'Đã xử lý' : 'Chưa xử lý'}', toNum(m['resolution']?['expense']), m['status'] == 'done'));
  }
  for (final pm in ((db['pm'] as List?) ?? const []).where((pm) => pm['propId'] == propId && pm['roomId'] == roomId && pm['equip'] == equip)) {
    for (final h in ((pm['history'] as List?) ?? const []).where((h) => h['expId'] == null)) {
      ev.add(EqEv(h['date'], 'pm', pm['id'], (h['note'] ?? '') != '' ? h['note'] : 'Bảo trì định kỳ', 'Bảo trì định kỳ', toNum(h['cost']), true));
    }
  }
  ev.sort((a, b) => b.date.compareTo(a.date));
  return ev;
}

class EquipHistoryScreen extends StatefulWidget {
  const EquipHistoryScreen(this.propId, this.roomId, this.equip, {super.key});
  final String propId, equip;
  final String? roomId;
  @override
  State<EquipHistoryScreen> createState() => _EquipHistoryState();
}

class _EquipHistoryState extends State<EquipHistoryScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final ev = equipEvents(widget.propId, widget.roomId, widget.equip);
    final total = ev.fold<num>(0, (s, e) => s + e.cost);
    return Scr(
      title: 'Lịch sử · ${widget.equip}',
      sub: '${propName(widget.propId)} · ${widget.roomId != null ? (room(widget.roomId)?['code'] ?? '') : 'Khu vực chung'}',
      body: ev.isEmpty
          ? const [Empty('clock', 'Chưa có lịch sử', 'Thiết bị này chưa từng được ghi nhận sửa chữa hay bảo trì.')]
          : [
              PillSum([('${ev.length} lần sửa chữa / bảo trì', money(total), null)]),
              ListBox([
                for (final e in ev)
                  RowItem(
                    title: e.title,
                    sub: '${fmtDate(e.date)} · ${e.sub}',
                    trailing: RCol(e.cost > 0 ? Amt(e.cost) : const Text('Không tốn phí', style: tS), e.done ? null : const Bdg('Chưa xử lý', 'amber')),
                    onTap: () {
                      if (e.kind == 'maint') {
                        nav(context, MaintDetailScreen(e.id));
                        return;
                      }
                      if (e.kind == 'pm') {
                        nav(context, PmScreen(e.id));
                        return;
                      }
                      nav(context, VarEditScreen(id: e.id));
                    },
                  ),
              ]),
            ],
    );
  }
}
