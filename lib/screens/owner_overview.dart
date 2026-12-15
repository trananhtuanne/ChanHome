// Chủ nhà · Tổng quan (Việc cần xử lý, Dữ liệu, Thông báo, Tài khoản) – chuyển từ 06_owner_overview.js.
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/util.dart';
import '../core/vietqr.dart';
import '../data/store.dart';
import '../ui/chart.dart';
import '../ui/widgets.dart';
import 'auth.dart';
import 'owner_expenses.dart';
import 'owner_invoices.dart';
import 'owner_maint.dart';
import 'owner_tenants.dart';
import 'pm.dart';
import 'properties.dart';
import 'search.dart';
import 'storage.dart';
import '../ui/images.dart';
import '../core/i18n.dart';
import '../core/build_flags.dart';
import 'sheets_settings.dart';
import '../data/sheets_sync.dart';

const ntype = <String, (String, String, String)>{
  'payment': ('cash', 'green', 'Thanh toán'),
  'maint': ('wrench', 'amber', 'Bảo trì'),
  'invoice': ('receipt', 'blue', 'Hóa đơn'),
  'reminder': ('bell', 'red', 'Nhắc nhở'),
  'expense': ('wallet', 'violet', 'Chi phí'),
  'tenant': ('user', 'blue', 'Khách'),
  'broadcast': ('mega', 'green', 'Thông báo'),
  'anon': ('mask', 'violet', 'Ẩn danh'),
  'system': ('image', 'gray', 'Bộ nhớ'),
};

/// Bảng đơn giản (thay cho <table class="tbl">).
class SimpleTable extends StatelessWidget {
  const SimpleTable({super.key, required this.head, required this.rows, this.onTap, this.colors});
  final List<String> head;
  final List<List<String>> rows;
  final void Function(int i)? onTap;
  final List<List<Color?>>? colors;
  @override
  Widget build(BuildContext context) => CardBox(
        pad: false,
        child: Column(children: [
          Container(
            color: C.surface2,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              for (var c = 0; c < head.length; c++)
                Expanded(flex: c == 0 ? 3 : 2, child: Text(head[c], textAlign: c == 0 ? TextAlign.left : TextAlign.right, style: const TextStyle(fontSize: 12, color: C.ink3, fontWeight: FontWeight.w600))),
            ]),
          ),
          for (var r = 0; r < rows.length; r++)
            InkWell(
              onTap: onTap == null ? null : () => onTap!(r),
              child: Container(
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.line))),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                child: Row(children: [
                  for (var c = 0; c < rows[r].length; c++)
                    Expanded(
                      flex: c == 0 ? 3 : 2,
                      child: Text(rows[r][c], textAlign: c == 0 ? TextAlign.left : TextAlign.right, style: TextStyle(fontSize: 12.5, color: colors?[r][c] ?? C.ink, fontWeight: c == rows[r].length - 1 ? FontWeight.w600 : FontWeight.w400)),
                    ),
                ]),
              ),
            ),
        ]),
      );
}

Color posNeg(num v) => v >= 0 ? C.green : C.red;

class OverviewScreen extends StatefulWidget {
  const OverviewScreen({super.key});
  static final req = ValueNotifier<Map<String, String>?>(null);
  @override
  State<OverviewScreen> createState() => _OverviewState();
}

class _OverviewState extends State<OverviewScreen> with Watch {
  String tab = 'tasks', tsub = 'ops';
  // dữ liệu
  String dprop = 'all', dfrom = '2026-01', dto = curYM(), dunit = 'month', dcat = 'total', dexp = 'chung', dfix = 'all', dgrp = 'equip', dsort = 'amount';
  // thông báo
  String nsub = 'hist', ntypeF = 'all', bcf = 'all';

  @override
  void initState() {
    super.initState();
    OverviewScreen.req.addListener(_req);
  }

  void _req() {
    final r = OverviewScreen.req.value;
    if (r == null) return;
    setState(() {
      tab = r['tab'] ?? tab;
      nsub = r['nsub'] ?? nsub;
    });
    OverviewScreen.req.value = null;
  }

  @override
  void dispose() {
    OverviewScreen.req.removeListener(_req);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nTasks = opsTasks().length + unresolvedMaint().length + pmDue().length;
    return Scr(
      title: const {'tasks': 'Tổng quan', 'data': 'Dữ liệu', 'notif': 'Thông báo', 'account': 'Tài khoản'}[tab]!,
      sub: 'Xin chào, ${db['owner']['name']}',
      logo: true,
      gbar: const GlobalSearchBar(),
      tabs: TabsBar(tab, [('tasks', 'Việc cần xử lý', nTasks), ('data', 'Dữ liệu', null), ('notif', 'Thông báo', ownerUnread()), ('account', 'Tài khoản', null)], (v) => setState(() => tab = v)),
      body: switch (tab) { 'data' => _data(), 'notif' => _notif(), 'account' => _account(), _ => _tasks() },
    );
  }

  /* ---------- việc cần xử lý ---------- */
  List<Widget> _tasks() {
    final tasks = opsTasks();
    final mt = sortMaint(unresolvedMaint());
    final pd = pmDue();
    final out = <Widget>[
      Seg(tsub, [('ops', 'Vận hành${tasks.isNotEmpty ? ' (${tasks.length})' : ''}'), ('maint', 'Bảo trì${mt.length + pd.length > 0 ? ' (${mt.length + pd.length})' : ''}')], (v) => setState(() => tsub = v)),
    ];
    if (tsub == 'ops') {
      if (tasks.isEmpty) return [...out, const Empty('check', 'Không có việc nào cần xử lý.')];
      out.add(ListBox([
        for (final t in tasks)
          RowItem(
            leading: Row(mainAxisSize: MainAxisSize.min, children: [
              IconChip(t.icon, t.tone),
              if (t.n != null) Padding(padding: const EdgeInsets.only(left: 10), child: Text('${t.n}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: C.tone(t.tone)))),
            ]),
            title: capFirst(t.label),
            sub: t.sub,
            chev: true,
            onTap: () => nav(context, TaskScreen(t.key)),
          ),
      ]));
      final occ = activeTenants().length, units = propUnits('all');
      final ym = curYM();
      final rev = revenueOf('all', ym);
      final billed = sumOf(L('invoices').where((x) => x['period'] == ym && ['sent', 'paid'].contains(x['status'])), invTotal);
      out.addAll([
        Sec('Tháng ${fmtYM(ym)}', action: 'Xem dữ liệu', onAction: () => setState(() => tab = 'data')),
        Grid2([
          CardBox(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Đã thu / đã gửi hóa đơn', style: TextStyle(fontSize: 12, color: C.ink3)),
              Text('${moneyShort(rev)} / ${moneyShort(billed)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Meter(billed > 0 ? rev / billed : 0),
            ]),
          ),
          Stat('Tỉ lệ lấp đầy', fmtPct(pct(occ, units)), sm: true, sub: '$occ/$units phòng · box · ${units - occ} trống'),
        ]),
      ]);
      return out;
    }
    if (mt.isEmpty && pd.isEmpty) return [...out, const Empty('check', 'Không có việc nào cần xử lý.', 'Tất cả yêu cầu bảo trì đã được xử lý.')];
    return [
      ...out,
      if (pd.isNotEmpty) ...[Sec('Bảo trì định kỳ sắp đến hạn · ${pd.length}', first: true), ListBox([for (final pm in pd) pmRow(context, pm)])],
      if (mt.isNotEmpty) ...[if (pd.isNotEmpty) Sec('Yêu cầu bảo trì · ${mt.length}'), ListBox([for (final m in mt) maintRow(context, m)])],
    ];
  }

  /* ---------- dữ liệu ---------- */
  List<Opt> monthOpts() => [for (var m = curYM(); !sLt(m, dataStart); m = ymAdd(m, -1)) (m, fmtYM(m))];

  void openReport(Period g) => nav(context, ReportScreen(dprop, g.long, g.months));

  Widget _filters() {
    final presets = [('2026-01', curYM(), 'Năm nay'), (ymAdd(curYM(), -5), curYM(), '6 tháng'), ('2025-09', '2026-06', 'T9/25 → T6/26'), ('2025-01', '2025-12', 'Năm 2025')];
    return CardBox(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Nhà', style: tLabel),
        const SizedBox(height: 4),
        MiniSelect(dprop, propOpts(true), (v) => setState(() => dprop = v)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Từ tháng', style: tLabel), const SizedBox(height: 4), MonthPick(dfrom, (v) => setState(() => dfrom = v))])),
          const SizedBox(width: 8),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Đến tháng', style: tLabel), const SizedBox(height: 4), MonthPick(dto, (v) => setState(() => dto = v))])),
        ]),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final p in presets)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChipX(p.$3, dfrom == p.$1 && dto == p.$2, () => setState(() {
                      dfrom = p.$1;
                      dto = p.$2;
                    })),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        Seg(dunit, const [('month', 'Theo tháng'), ('year', 'Theo năm')], (v) => setState(() => dunit = v), margin: const EdgeInsets.only(bottom: 8)),
        Seg(dcat, const [('cost', 'Chi phí'), ('total', 'Tổng'), ('occ', 'Tỉ lệ lấp đầy')], (v) => setState(() => dcat = v), margin: EdgeInsets.zero),
      ]),
    );
  }

  List<Widget> _data() {
    final out = <Widget>[_filters()];
    if (sLt(dto, dfrom)) return [...out, const AlertBox('Tháng bắt đầu phải trước hoặc bằng tháng kết thúc.', kind: 'err')];
    final groups = groupPeriods(dfrom, dto, dunit);
    final months = monthsRange(dfrom, dto);
    final cg = [for (final g in groups) ChartGroup(g.label, sub: g.sub, long: g.long)];
    final pname = dprop == 'all' ? 'Tất cả nhà' : propName(dprop);
    out.add(Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('$pname · ${fmtYM(dfrom)} → ${fmtYM(dto)} · ${months.length} tháng', style: tS)));
    void tapG(int i) => openReport(groups[i]);
    final per = dunit == 'year' ? 'năm' : 'tháng';

    if (dcat == 'total') {
      final m = metricsFor(dprop, months);
      final rev = [for (final g in groups) sumOf(g.months, (x) => revenueOf(dprop, x))];
      final cost = [for (final g in groups) sumOf(g.months, (x) => fixedOf(dprop, x) + varOf(dprop, x))];
      out.addAll([
        Row(children: [
          Expanded(child: Stat('Doanh thu', moneyShort(m.rev), sm: true)),
          const SizedBox(width: 8),
          Expanded(child: Stat('Chi phí', moneyShort(m.cost), sm: true)),
          const SizedBox(width: 8),
          Expanded(child: Stat('Lợi nhuận', moneyShort(m.profit), sm: true, color: posNeg(m.profit))),
        ]),
        const Gap(10),
        CardBox(
          child: BarChart(
            groups: cg,
            series: [ChartSeries('Doanh thu', C.rev, rev), ChartSeries('Lợi nhuận', C.profit, [for (var i = 0; i < rev.length; i++) rev[i] - cost[i]], negColor: C.red)],
            onTap: tapG,
          ),
        ),
        const Padding(padding: EdgeInsets.only(top: 4), child: Text('Lợi nhuận = Doanh thu − Chi phí (cố định + lưu động). Cột đỏ: lỗ.', style: tS)),
        Sec('Chi tiết theo $per'),
        SimpleTable(
          head: const ['Kỳ', 'Doanh thu', 'Chi phí', 'Lợi nhuận'],
          rows: [for (var i = 0; i < groups.length; i++) [groups[i].long, moneyShort(rev[i]), moneyShort(cost[i]), moneyShort(rev[i] - cost[i])]],
          colors: [for (var i = 0; i < groups.length; i++) [null, null, null, posNeg(rev[i] - cost[i])]],
          onTap: tapG,
        ),
        const Gap(8),
        const Text('Doanh thu tính theo hóa đơn đã thanh toán của từng kỳ. Xác nhận thanh toán mới sẽ cập nhật ngay.', style: tS),
      ]);
      return out;
    }
    if (dcat == 'occ') {
      final m = metricsFor(dprop, months);
      final rates = [for (final g in groups) (sumOf(g.months, (x) => pct(occOf(dprop, x), unitsAt(dprop, x))) / g.months.length * 10).round() / 10];
      final vac = [for (final g in groups) ((m.units - sumOf(g.months, (x) => occOf(dprop, x)) / g.months.length) * 10).round() / 10];
      out.addAll([
        Grid2([
          Stat('Đang thuê (${fmtYM(dto)})', '${numStr(m.occ)} / ${m.units}'),
          Stat('Còn trống', numStr(m.vacant)),
          Stat('Tỉ lệ lấp đầy', fmtPct(m.occRate), color: C.green),
          Stat('Tỉ lệ trống', fmtPct(((100 - m.occRate) * 10).round() / 10), color: C.red),
        ]),
        const Gap(10),
        CardBox(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Tỉ lệ lấp đầy${dunit == 'year' ? ' trung bình' : ''} (%)', style: tS),
            BarChart(groups: cg, series: [ChartSeries('Tỉ lệ lấp đầy', C.rev, rates)], max: 100, fmt: (v) => '$v%', onTap: tapG),
          ]),
        ),
        const Gap(10),
        CardBox(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Số phòng/box trống${dunit == 'year' ? ' trung bình' : ''}', style: tS),
            BarChart(groups: cg, series: [ChartSeries('Phòng trống', C.red, vac)], fmt: (v) => numStr(v), onTap: tapG),
          ]),
        ),
        const Sec('Theo nhà · hiện tại'),
        ListBox([
          for (final p in L('properties').where((p) => dprop == 'all' || p['id'] == dprop))
            () {
              final u = propUnits(p['id']), o = occOf(p['id'], curYM());
              return RowItem(
                title: p['name'],
                subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Meter(u == 0 ? 0 : o / u)),
                  Text('${numStr(o)}/$u ${p['type'] == 'sleepbox' ? 'box' : 'phòng'} · ${numStr(u - o)} trống', style: tS),
                ]),
                trailing: Text(fmtPct(pct(o, u)), style: tAmt),
                chev: true,
                onTap: () => nav(context, VacantScreen(p['id'])),
              );
            }(),
        ]),
      ]);
      return out;
    }
    // chi phí
    out.add(ChipsBar(dexp, const [('chung', 'Chi phí chung'), ('codinh', 'Chi phí cố định'), ('luudong', 'Chi phí lưu động')], (v) => setState(() => dexp = v)));
    if (dexp == 'chung') {
      final fx = [for (final g in groups) sumOf(g.months, (x) => fixedOf(dprop, x))];
      final vr = [for (final g in groups) sumOf(g.months, (x) => varOf(dprop, x))];
      final tot = [for (var i = 0; i < groups.length; i++) fx[i] + vr[i]];
      out.addAll([
        PillSum([('Tổng chi phí', money(sumOf(tot, (v) => v)), null)]),
        Grid2([Stat('Cố định', money(sumOf(fx, (v) => v)), sm: true), Stat('Lưu động', money(sumOf(vr, (v) => v)), sm: true)]),
        const Gap(10),
        CardBox(child: BarChart(groups: cg, series: [ChartSeries('Cố định', C.fixed, fx), ChartSeries('Lưu động', C.cost, vr)], onTap: tapG)),
        const Sec('Chi tiết'),
        SimpleTable(
          head: const ['Kỳ', 'Cố định', 'Lưu động', 'Tổng'],
          rows: [for (var i = 0; i < groups.length; i++) [groups[i].long, moneyShort(fx[i]), moneyShort(vr[i]), moneyShort(tot[i])]],
          onTap: tapG,
        ),
      ]);
      return out;
    }
    if (dexp == 'codinh') {
      final cat = dfix == 'all' ? null : dfix;
      final cl = cat != null ? fixedLabel(cat) : 'Tất cả chi phí cố định';
      final vals = [for (final g in groups) sumOf(g.months, (x) => fixedOf(dprop, x, cat))];
      final total = sumOf(vals, (v) => v);
      out.addAll([
        ChipsBar(dfix, [('all', 'Tất cả'), for (final c in fixedCats) (c.k, c.label)], (v) => setState(() => dfix = v)),
        PillSum([(cl, money(total), null)]),
        CardBox(child: BarChart(groups: cg, series: [ChartSeries(cl, C.fixed, vals)], onTap: tapG)),
        if (cat == null) ...[
          const Sec('Theo khoản mục'),
          ListBox([
            for (final c in fixedCats)
              () {
                final v = sumOf(months, (x) => fixedOf(dprop, x, c.k));
                return RowItem(
                  title: c.label,
                  subW: Padding(padding: const EdgeInsets.only(top: 5), child: Meter(total == 0 ? 0 : v / total, color: C.meterFixed)),
                  trailing: RCol(Amt(v), Text(fmtPct(pct(v, total)), style: tS)),
                  onTap: () => setState(() => dfix = c.k),
                );
              }(),
          ]),
        ],
        Sec('Chi tiết theo $per'),
        ListBox([for (var i = 0; i < groups.length; i++) RowItem(title: groups[i].long, trailing: Amt(vals[i]), chev: true, onTap: () => tapG(i))]),
      ]);
      return out;
    }
    // lưu động
    final exps = L('varExp').where((e) {
      final ym = (e['date'] as String).substring(0, 7);
      return !sLt(ym, dfrom) && sLe(ym, dto) && pidMatch(dprop, e['propId']);
    }).toList();
    final vals = [for (final g in groups) sumOf(g.months, (x) => varOf(dprop, x))];
    final gmap = groupBy(exps, (e) => (dgrp == 'equip' ? e['equip'] : e['type']) as String);
    final ranked = [for (final k in gmap.keys) (k: k, total: sumOf(gmap[k]!, (e) => toNum(e['amount'])), n: gmap[k]!.length)];
    ranked.sort((a, b) {
      final c1 = dsort == 'amount' ? b.total.compareTo(a.total) : b.n.compareTo(a.n);
      if (c1 != 0) return c1;
      return dsort == 'amount' ? b.n.compareTo(a.n) : b.total.compareTo(a.total);
    });
    num maxV = 1;
    for (final r in ranked) {
      final v = dsort == 'amount' ? r.total : r.n;
      if (v > maxV) maxV = v;
    }
    out.addAll([
      PillSum([('Tổng chi phí lưu động', money(sumOf(exps, (e) => toNum(e['amount']))), null)]),
      CardBox(child: BarChart(groups: cg, series: [ChartSeries('Lưu động', C.cost, vals)], onTap: tapG)),
      const Sec('Xếp hạng'),
      Row(children: [
        Expanded(child: Seg(dgrp, const [('equip', 'Thiết bị'), ('type', 'Loại chi')], (v) => setState(() => dgrp = v), margin: EdgeInsets.zero)),
        const SizedBox(width: 8),
        Expanded(child: Seg(dsort, const [('amount', 'Theo số tiền'), ('freq', 'Theo tần suất')], (v) => setState(() => dsort = v), margin: EdgeInsets.zero)),
      ]),
      const Gap(8),
      if (ranked.isEmpty)
        const Empty('wallet', 'Chưa có chi phí lưu động', 'Không có khoản chi nào trong khoảng thời gian này.')
      else
        ListBox([
          for (var i = 0; i < ranked.length; i++)
            RowItem(
              leading: SizedBox(width: 28, height: 28, child: CodeChip('${i + 1}')),
              title: ranked[i].k,
              subW: Padding(padding: const EdgeInsets.only(top: 5), child: Meter((dsort == 'amount' ? ranked[i].total : ranked[i].n) / maxV, color: C.meterCost)),
              trailing: RCol(Amt(ranked[i].total), Text('${ranked[i].n} lần', style: tS)),
              chev: true,
              onTap: () => nav(context, VarHistoryScreen(dprop, dfrom, dto, equip: dgrp == 'equip' ? ranked[i].k : null, type: dgrp == 'type' ? ranked[i].k : null)),
            ),
        ]),
    ]);
    return out;
  }

  /* ---------- thông báo ---------- */
  List<Widget> _notif() {
    final out = <Widget>[
      Seg(nsub, const [('hist', 'Lịch sử'), ('comp', 'Thông báo đã soạn')], (v) => setState(() => nsub = v)),
      Padding(padding: const EdgeInsets.only(bottom: 12), child: Btn.pri('Gửi thông báo', () => nav(context, const ComposeScreen()), icon: 'plus', block: true)),
    ];
    if (nsub == 'hist') {
      final un = ownerUnread();
      if (un > 0) {
        out.add(Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Expanded(child: Text('$un thông báo chưa đọc', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: C.red))),
            Lnk('Đánh dấu đã đọc hết', () {
              for (final n in L('notifs')) {
                n['read'] = true;
              }
              commit();
              toast('Đã đánh dấu đã đọc tất cả');
            }),
          ]),
        ));
      }
      out.add(ChipsBar(ntypeF, [('all', 'Tất cả'), for (final e in ntype.entries) (e.key, e.value.$3)], (v) => setState(() => ntypeF = v)));
      final list = L('notifs').where((n) => ntypeF == 'all' || n['type'] == ntypeF).toList()..sort((a, b) => (b['time'] as String).compareTo(a['time']));
      if (list.isEmpty) return [...out, const Empty('bell', 'Chưa có thông báo')];
      final g = groupBy(list, (n) => (n['time'] as String).substring(0, 10));
      final days = g.keys.toList()..sort((a, b) => b.compareTo(a));
      for (final d in days) {
        out.add(Sec(d == today() ? 'Hôm nay' : fmtDate(d)));
        out.add(ListBox([
          for (final n in g[d]!)
            () {
              final t = ntype[n['type']] ?? ntype['tenant']!;
              final unread = n['read'] == false;
              return RowItem(
                bg: unread ? const Color(0xFFF6F9FF) : null,
                leading: IconChip(t.$1, t.$2),
                title: '',
                titleW: Row(children: [
                  if (unread) Container(width: 7, height: 7, margin: const EdgeInsets.only(right: 6), decoration: const BoxDecoration(color: C.red, shape: BoxShape.circle)),
                  Expanded(child: Text('${t.$3} · ${(n['time'] as String).substring(11, 16)}${n['propId'] != null ? ' · ${propName(n['propId'])}' : ''}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: C.ink2))),
                ]),
                subW: Text(n['text'] ?? '', style: TextStyle(fontSize: 13.5, color: C.ink, fontWeight: unread ? FontWeight.w600 : FontWeight.w400)),
                chev: true,
                onTap: () {
                  if (unread) {
                    n['read'] = true;
                    commit();
                  }
                  openRef(context, n['ref']);
                },
              );
            }(),
        ]));
      }
      return out;
    }
    final bcs = L('broadcasts').toList();
    String key(J b) => (b['sentAt'] ?? b['scheduledAt'] ?? b['createdAt']) as String;
    bcs.sort((a, b) => key(b).compareTo(key(a)));
    out.add(ChipsBar(bcf, const [('all', 'Tất cả'), ('draft', 'Bản nháp'), ('scheduled', 'Đã lên lịch'), ('sent', 'Đã gửi'), ('cancelled', 'Đã hủy')], (v) => setState(() => bcf = v)));
    final list = bcs.where((b) => bcf == 'all' || b['status'] == bcf).toList();
    if (list.isEmpty) return [...out, const Empty('mega', 'Chưa có thông báo')];
    out.add(ListBox([
      for (final b in list)
        RowItem(
          leading: IconChip('mega', b['status'] == 'sent' ? 'green' : b['status'] == 'scheduled' ? 'blue' : 'amber'),
          title: b['title'],
          subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(bcTargetLabel(b['target']), style: tS, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(
              b['status'] == 'sent'
                  ? 'Gửi ${fmtDT(b['sentAt'])} · ${(b['recipients'] as List).length} người nhận'
                  : b['status'] == 'scheduled'
                      ? 'Gửi lúc ${fmtDT(b['scheduledAt'])}'
                      : 'Tạo ${fmtDT(b['createdAt'])}',
              style: tS,
            ),
          ]),
          trailing: bcStatusBadge(b['status']),
          onTap: () => nav(context, b['status'] == 'sent' ? BcDetailScreen(b['id']) : ComposeScreen(id: b['id'])),
        ),
    ]));
    return out;
  }

  /* ---------- tài khoản ---------- */
  List<Widget> _account() {
    final owner = db['owner'];
    return [
      CardBox(
        child: Row(children: [
          Container(width: 46, height: 46, decoration: const BoxDecoration(color: C.pri, shape: BoxShape.circle), alignment: Alignment.center, child: const Text('C', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(owner['name'], style: const TextStyle(fontWeight: FontWeight.w700)),
              Text('Chủ nhà · ${owner['phone']} · ${L('properties').length} nhà, ${propUnits('all')} phòng/box', style: tS),
            ]),
          ),
        ]),
      ),
      Sec('Nhà & phòng (${L('properties').length} nhà · ${propUnits('all')} phòng/box)', action: '+ Thêm nhà', onAction: () => nav(context, const PropFormScreen())),
      ListBox([
        for (final p in L('properties'))
          () {
            final u = propUnits(p['id']), o = activeTenants().where((t) => t['propId'] == p['id']).length;
            return RowItem(
              leading: IconChip('building', p['type'] == 'sleepbox' ? 'violet' : 'blue'),
              title: p['name'],
              subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${propTypeLabel(p['type'])} · ${(p['address'] ?? '') == '' ? 'Chưa có địa chỉ' : p['address']}', style: tS, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${roomsOf(p['id']).length} phòng${p['type'] == 'sleepbox' ? ' · $u box' : ''} · $o đang thuê · ${u - o} trống', style: tS),
              ]),
              trailing: Text(u > 0 ? fmtPct(pct(o, u)) : '—', style: tAmt),
              chev: true,
              onTap: () => nav(context, PropDetailScreen(p['id'])),
            );
          }(),
      ]),
      const Sec('Bộ nhớ'),
      const StorageCard(),
      Sec('Tài khoản ngân hàng', action: '+ Thêm', onAction: () => bankSheet(context)),
      const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('Dùng để tạo mã VietQR trên hóa đơn. Ưu tiên: tài khoản theo phòng → theo nhà → mặc định.', style: tS)),
      if (L('banks').isEmpty)
        const Empty('bank', 'Chưa có tài khoản ngân hàng', 'Thêm tài khoản để tạo mã VietQR cho hóa đơn.')
      else
        ListBox([
          for (final b in L('banks'))
            RowItem(
              leading: IconChip('bank', b['isDefault'] == true ? 'green' : 'blue'),
              title: '${bankBy(b['bank']).name} · ${b['number']}',
              subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(b['holder'], style: tS), Text('Áp dụng: ${bankScopeLabel(b)}', style: tS)]),
              trailing: b['isDefault'] == true ? const Bdg('Mặc định', 'green') : null,
              onTap: () => bankSheet(context, b),
            ),
        ]),
      if (L('banks').isNotEmpty) ...[
        const Sec('Cú pháp nội dung chuyển khoản'),
        const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('Tự động dùng khi tạo hóa đơn và mã VietQR. Cài đặt riêng cho từng tài khoản.', style: tS)),
        ListBox([
          for (final b in L('banks'))
            () {
              final sy = bankSyntax(b);
              return RowItem(
                leading: const IconChip('filter', 'violet'),
                title: '${bankBy(b['bank']).name} · ${b['number']}',
                subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Trọ: ${roomSyn.firstWhere((o) => o.$1 == sy.room).$2} · VD “${synSample(b, false)}”', style: tS),
                  Text('Sleepbox: ${boxSyn.firstWhere((o) => o.$1 == sy.sleep).$2} · VD “${synSample(b, true)}”', style: tS),
                ]),
                chev: true,
                onTap: () => synSheet(context, b),
              );
            }(),
        ]),
      ],
      const Sec('Lưu trữ dữ liệu'),
      ListBox([
        RowItem(
          leading: const IconChip('list', 'green'),
          title: 'Google Sheets',
          sub: SheetsSync.i.configured ? 'Đã kết nối${SheetsSync.i.lastSync != null ? ' · đồng bộ ${fmtDT(SheetsSync.i.lastSync)}' : ''}' : 'Chưa kết nối — dữ liệu chỉ lưu trên máy',
          chev: true,
          onTap: () => nav(context, const SheetsSettingsScreen()),
        ),
      ]),
      const Sec('Khác'),
      ListBox([
        if (MediaQuery.sizeOf(context).width >= 1100)
          RowItem(
            leading: const IconChip('chart', 'blue'),
            title: Store.i.viewPref == 'phone' ? 'Xem dạng laptop' : 'Xem dạng điện thoại',
            sub: Store.i.viewPref == 'phone' ? 'Menu bên trái, danh sách và chi tiết cạnh nhau' : 'Thu gọn như màn hình điện thoại',
            onTap: () => Store.i.setViewPref(Store.i.viewPref == 'phone' ? 'auto' : 'phone'),
          ),
        RowItem(leading: const IconChip('lock', 'blue'), title: 'Đổi mật khẩu chủ nhà', sub: 'Mật khẩu dùng để đăng nhập trang chủ nhà', chev: true, onTap: () => ownerPwSheet(context)),
        if (kDemoMode) RowItem(leading: const IconChip('refresh', 'amber'), title: 'Khôi phục dữ liệu mẫu', sub: 'Xóa thay đổi và nạp lại dữ liệu ban đầu', onTap: () => resetData(context)),
        RowItem(
          leading: const IconChip('logout', 'red'),
          title: 'Đăng xuất',
          onTap: () async {
            if (await confirmBox(context, title: 'Đăng xuất', msg: 'Bạn muốn đăng xuất khỏi ChanHome?', ok: 'Đăng xuất')) logout();
          },
        ),
      ]),
    ];
  }
}

Future<void> ownerPwSheet(BuildContext context) async {
  final fm = FormCtl();
  await openSheet(
    context,
    title: 'Đổi mật khẩu chủ nhà',
    body: (ctx, _) => [
      FText(fm, 'old', 'Mật khẩu hiện tại', req: true, obscure: true),
      FText(fm, 'n1', 'Mật khẩu mới', req: true, obscure: true, hint: 'Tối thiểu 6 ký tự'),
      FText(fm, 'n2', 'Nhập lại mật khẩu mới', req: true, obscure: true),
    ],
    footer: (ctx, _) => [
      Btn('Hủy', () => Navigator.pop(ctx)),
      Btn.pri('Đổi mật khẩu', () {
        if (!fm.validate([
          ('old', 'Mật khẩu hiện tại không đúng', (v) => v == db['owner']['password']),
          ('n1', 'Tối thiểu 6 ký tự', (v) => v != null && v.toString().length >= 6),
          ('n2', 'Mật khẩu nhập lại không khớp', (v) => v == fm.f['n1']),
        ])) {
          return;
        }
        db['owner'] = {...(db['owner'] as Map), 'password': fm.f['n1']};
        Navigator.pop(ctx);
        commit();
        toast('Đã đổi mật khẩu chủ nhà');
      }),
    ],
  );
  fm.dispose();
}

Future<void> resetData(BuildContext context) async {
  if (!await confirmBox(context, title: 'Khôi phục dữ liệu mẫu?', msg: 'Mọi thay đổi bạn đã thực hiện sẽ bị xóa và dữ liệu mẫu ban đầu được nạp lại.${SheetsSync.i.configured ? ' Dữ liệu trên Google Sheet cũng sẽ bị thay bằng dữ liệu mẫu.' : ''}', ok: 'Khôi phục', danger: true)) return;
  Store.i.reset();
  final s = Store.i.session;
  Store.i.setSession(s == null ? null : {...s});
  toast('Đã khôi phục dữ liệu mẫu');
}

/* ---------- mở tham chiếu thông báo ---------- */
void openRef(BuildContext context, dynamic ref) {
  if (ref == null) return;
  final k = ref['kind'];
  if (k == 'invoice') {
    final x = invoice(ref['id']);
    if (x == null) return toast('Hóa đơn không còn tồn tại', 'info');
    nav(context, x['status'] == 'paid' ? PaymentDetailScreen(x['id']) : x['status'] == 'sent' ? UnpaidDetailScreen(x['id']) : InvoiceEditScreen(id: x['id']));
  } else if (k == 'maint') {
    nav(context, MaintDetailScreen(ref['id']));
  } else if (k == 'reminder') {
    nav(context, ReminderScreen(ref['id']));
  } else if (k == 'batch') {
    nav(context, BatchScreen(ref['id']));
  } else if (k == 'fixed') {
    nav(context, ref['cat'] != null ? FixedCatHistoryScreen(ref['propId'], ref['cat']) : FixedEditScreen(ref['propId'], ref['ym']));
  } else if (k == 'tenant') {
    final t = tenant(ref['id']);
    if (t == null || t['status'] == 'deleted') return toast('Hồ sơ khách đã bị xóa', 'info');
    nav(context, TenantDetailScreen(ref['id']));
  } else if (k == 'broadcast') {
    final b = L('broadcasts').cast<J?>().firstWhere((x) => x!['id'] == ref['id'], orElse: () => null);
    nav(context, b != null && b['status'] == 'sent' ? BcDetailScreen(ref['id']) : ComposeScreen(id: ref['id']));
  } else if (k == 'anon') {
    final a = L('anon').cast<J?>().firstWhere((x) => x!['id'] == ref['id'], orElse: () => null);
    if (a != null) nav(context, TenantDetailScreen(a['toTenantId'], tab: 'chat'));
  } else if (k == 'pm') {
    MaintScreen.req.value = 'pm';
    goTab('o_maint', reset: true);
  } else if (k == 'prop') {
    if (prop(ref['id']) != null) {
      nav(context, PropDetailScreen(ref['id']));
    } else {
      toast('Nhà này đã bị xóa', 'info');
    }
  } else if (k == 'expense') {
    nav(context, VarEditScreen(id: ref['id']));
  }
}

/* ---------- màn hình chi tiết việc ---------- */
class TaskScreen extends StatefulWidget {
  const TaskScreen(this.k, {super.key});
  final String k;
  @override
  State<TaskScreen> createState() => _TaskState();
}

class _TaskState extends State<TaskScreen> with Watch {
  List<String>? sel;
  final meter = FormCtl();

  @override
  void dispose() {
    meter.dispose();
    super.dispose();
  }

  static const titles = {
    'notsent': 'Khách chưa gửi hóa đơn',
    'overdue': 'Khách trễ hạn thanh toán',
    'expiring': 'Hợp đồng sắp hết hạn',
    'expired': 'Hợp đồng đã hết hạn',
    'fixed': 'Chi phí cố định chưa thanh toán',
    'meter': 'Ghi chỉ số điện',
    'residence': 'Giấy xác nhận tạm trú',
    'codereq': 'Cấp lại mã đăng nhập',
    'anonrep': 'Báo cáo nhắc nhở ẩn danh',
  };

  @override
  Widget build(BuildContext context) {
    final k = widget.k;
    final body = switch (k) {
      'notsent' => _notsent(),
      'overdue' => _overdue(),
      'expiring' => contractList(context, (t) {
          final e = contractEnd(t);
          return !sLt(e, today()) && daysBetween(today(), e) <= 30;
        }),
      'expired' => contractList(context, (t) => sLt(contractEnd(t), today())),
      'fixed' => _fixed(),
      'meter' => [MeterForm(fm: meter, ym: curYM())],
      'codereq' => _codereq(),
      'anonrep' => _anonrep(),
      _ => _residence(),
    };
    Widget? footer;
    if (k == 'overdue' && L('invoices').any(isOverdue)) {
      final n = (sel ?? []).length;
      footer = ActionBar(info: 'Đã chọn', infoB: '$n khách', children: [Btn.pri('Gửi nhắc nhở', n > 0 ? _sendReminder : null, icon: 'bell')]);
    } else if (k == 'notsent') {
      footer = ActionBar(children: [Btn.pri('Đi tới lập hóa đơn', () => gotoCreateInvoices(context), icon: 'receipt', block: true)]);
    } else if (k == 'meter' && (meterPending(curYM()).isNotEmpty || meter.f.isNotEmpty)) {
      footer = ActionBar(children: [Btn.pri('Lưu chỉ số', () => saveMeters(meter, curYM()), block: true)]);
    }
    return Scr(title: titles[k]!, sub: k == 'meter' ? 'Kỳ ${fmtYM(curYM())}' : null, body: body, footer: footer);
  }

  List<Widget> _notsent() {
    final ym = curYM();
    final list = activeTenants().where((t) => !L('invoices').any((x) => x['tenantId'] == t['id'] && x['period'] == ym && ['sent', 'paid'].contains(x['status']))).toList();
    if (list.isEmpty) return [const Empty('check', 'Không có việc nào cần xử lý.', 'Tất cả khách đã được gửi hóa đơn kỳ này.')];
    return [
      Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('Khách đang ở chưa nhận hóa đơn kỳ ${fmtYM(ym)}. Hóa đơn đã tạo hoặc đã lên lịch nhưng chưa gửi vẫn được tính.', style: tS)),
      ListBox([
        for (final t in list)
          () {
            final x = L('invoices').cast<J?>().firstWhere((i) => i!['tenantId'] == t['id'] && i['period'] == ym && ['draft', 'scheduled'].contains(i['status']), orElse: () => null);
            return RowItem(
              leading: CodeBadge(t['roomId'], t['box']),
              title: t['name'],
              sub: '${propName(t['propId'])} · ${unitFull(t['roomId'], t['box'])}',
              trailing: x == null
                  ? const Bdg('Chưa tạo', 'amber')
                  : x['status'] == 'scheduled'
                      ? Bdg('Lên lịch ${fmtDT(batch(x['batchId'])?['scheduledAt'])}', 'blue')
                      : const Bdg('Đã tạo, chưa gửi'),
              onTap: () => nav(context, TenantDetailScreen(t['id'])),
            );
          }(),
      ]),
    ];
  }

  List<Widget> _overdue() {
    final list = L('invoices').where(isOverdue).toList()..sort((a, b) => (a['due'] as String).compareTo(b['due']));
    if (list.isEmpty) return [const Empty('check', 'Không có việc nào cần xử lý.', 'Không có khách trễ hạn.')];
    sel ??= [for (final x in list) x['id'] as String];
    final rems = L('reminders');
    return [
      PillSum([('${list.length} hóa đơn quá hạn', money(sumOf(list, invTotal)), C.red)]),
      Sec('Chọn khách để nhắc', action: sel!.length == list.length ? 'Bỏ chọn tất cả' : 'Chọn tất cả', onAction: () => setState(() => sel = sel!.length == list.length ? [] : [for (final x in list) x['id'] as String])),
      ListBox([
        for (final x in list)
          () {
            final lastR = rems.cast<J?>().firstWhere((r) => (r!['items'] as List).any((i) => i['invoiceId'] == x['id']), orElse: () => null);
            return RowItem(
              leading: GestureDetector(
                onTap: () => setState(() => sel!.contains(x['id']) ? sel!.remove(x['id']) : sel!.add(x['id'])),
                child: Padding(padding: const EdgeInsets.all(4), child: Cb(sel!.contains(x['id']))),
              ),
              title: '${tenantName(x['tenantId'])} · ${unitCode(x['roomId'], x['box'])}',
              subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${propName(x['propId'])} · ${fmtYM(x['period'])} · hạn ${fmtDate(x['due'])}', style: tS),
                Text(lastR != null ? 'Đã nhắc ${fmtDT(lastR['time'])}' : 'Chưa nhắc', style: tS),
              ]),
              trailing: RCol(Amt(invTotal(x)), Bdg('${daysBetween(x['due'], today())} ngày', 'red')),
              onTap: () => nav(context, UnpaidDetailScreen(x['id'])),
            );
          }(),
      ]),
      if (rems.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text('Lần nhắc gần nhất: ${fmtDT(rems.first['time'])} · ${(rems.first['items'] as List).length} khách.', style: tS)),
    ];
  }

  Future<void> _sendReminder() async {
    final ids = sel ?? [];
    if (!await confirmBox(context, title: 'Gửi nhắc nhở thanh toán', msg: 'Gửi thông báo nhắc thanh toán tới ${ids.length} khách đã chọn? Khách sẽ nhận thông báo trong ứng dụng.', ok: 'Gửi nhắc nhở')) return;
    final r = sendReminders(ids);
    commit();
    toast('Đã gửi nhắc nhở cho ${r != null ? (r['items'] as List).length : 0} khách');
  }

  List<Widget> _fixed() {
    final ym = curYM();
    final items = <(J, String, String, num)>[];
    for (final p in L('properties')) {
      final f = (db['fixed'][p['id']] ?? {})[ym];
      if (f == null) continue;
      for (final c in fixedCats) {
        if (toNum(f['items'][c.k]) > 0 && f['paid'][c.k] != true) items.add((p, c.k, c.label, toNum(f['items'][c.k])));
      }
    }
    if (items.isEmpty) return [const Empty('check', 'Không có việc nào cần xử lý.', 'Tất cả chi phí cố định tháng này đã thanh toán.')];
    return [
      ListBox([
        for (final it in items)
          RowItem(
            title: '${it.$3} — ${it.$1['name']}',
            sub: 'Tháng ${fmtYM(ym)}',
            trailing: RCol(Amt(it.$4), Padding(padding: const EdgeInsets.only(top: 2), child: Btn.pri('Đã thanh toán', () => payFixed(it.$1['id'], it.$2), sm: true))),
          ),
      ]),
      const Gap(12),
      Btn('Mở Chi phí cố định', () => goTab('o_expenses', reset: true), icon: 'wallet', block: true),
    ];
  }

  List<Widget> _codereq() {
    final list = activeTenants().where((t) => t['account']?['resetReq'] != null).toList();
    if (list.isEmpty) return const [Empty('check', 'Không có việc nào cần xử lý.', 'Không có khách nào đang chờ cấp lại mã.')];
    return [
      const Padding(padding: EdgeInsets.only(bottom: 10), child: Text('Khách cần mã để kích hoạt tài khoản hoặc đặt lại mật khẩu. Cấp mã mới rồi gửi cho khách qua Zalo/SMS; mã cũ hết hiệu lực ngay. Mỗi mã chỉ dùng 1 lần.', style: tS)),
      ListBox([
        for (final t in list)
          RowItem(
            leading: CodeBadge(t['roomId'], t['box']),
            title: t['name'],
            sub: '${t['phone']} · yêu cầu ${fmtDT(t['account']['resetReq'])}',
            trailing: Btn.pri('Cấp mã mới', () => reissueCode(context, t), sm: true),
          ),
      ]),
    ];
  }

  List<Widget> _anonrep() {
    final list = L('anon').where((a) => a['report'] != null && a['report']['seenAt'] == null && tenant(a['toTenantId'])?['status'] == 'active').toList()
      ..sort((x, y) => '${y['report']['time']}'.compareTo('${x['report']['time']}'));
    if (list.isEmpty) return const [Empty('check', 'Không có việc nào cần xử lý.', 'Không còn báo cáo nào chưa xem.')];
    return [
      const Padding(padding: EdgeInsets.only(bottom: 10), child: Text('Khách nhận nhắc nhở ẩn danh gửi phản hồi cho chủ nhà. Chỉ bạn thấy danh tính hai bên.', style: tS)),
      for (final a in list)
        () {
          final to = tenant(a['toTenantId'])!, fr = tenant(a['fromTenantId']);
          return CardBox(
            margin: const EdgeInsets.only(bottom: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('${to['name']} · ${unitCode(to['roomId'], to['box'])}', style: const TextStyle(fontWeight: FontWeight.w700))),
                Bdg(anonRepLabel(a['report']['type']), 'amber'),
              ]),
              const Gap(6),
              Text('Nhắc nhở nhận được (từ ${fr != null ? '${fr['name']} · ${unitCode(fr['roomId'], fr['box'])}' : '—'}, ${fmtDT(a['time'])}):', style: tS),
              const Gap(2),
              Text(a['content'] ?? ''),
              if (((a['imgs'] as List?) ?? const []).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: ThumbRow(a['imgs'])),
              AnonReportBlock(a, forOwner: true),
              const Gap(10),
              BtnRow([
                Btn('Nhắn khách', () => nav(context, TenantDetailScreen(to['id'], tab: 'chat'))),
                Btn.pri('Đã xem', () {
                  a['report']['seenAt'] = nowStr();
                  commit();
                  toast('Đã đánh dấu đã xem');
                }),
              ]),
            ]),
          );
        }(),
    ];
  }

  List<Widget> _residence() {
    final list = pendingResidence();
    final done = L('residence').where((r) => r['status'] == 'done' && tenant(r['tenantId']) != null).toList();
    return [
      if (list.isEmpty)
        const Empty('check', 'Không có việc nào cần xử lý.')
      else
        ListBox([
          for (final r in list)
            () {
              final t = tenant(r['tenantId'])!;
              return RowItem(
                title: '${t['name']} · ${unitCode(t['roomId'], t['box'])}',
                subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${propName(t['propId'])} · yêu cầu ${fmtDate(r['requestedAt'])}', style: tS),
                  if ((r['note'] ?? '') != '') Text(r['note'], style: tS),
                ]),
                trailing: Btn.pri('Đã cấp giấy', () => _residenceDone(r), sm: true),
                onTap: () => nav(context, TenantDetailScreen(t['id'])),
              );
            }(),
        ]),
      if (done.isNotEmpty) ...[
        const Sec('Đã cấp'),
        ListBox([for (final r in done) RowItem(title: tenant(r['tenantId'])!['name'], sub: 'Cấp ngày ${fmtDate(r['doneAt'])}', trailing: const Bdg('Hoàn tất', 'green'))]),
      ],
    ];
  }

  Future<void> _residenceDone(J r) async {
    final t = tenant(r['tenantId'])!;
    if (!await confirmBox(context, title: 'Xác nhận đã cấp giấy', msg: 'Đánh dấu đã cấp giấy xác nhận tạm trú cho ${t['name']}? Khách sẽ nhận thông báo.')) return;
    r['status'] = 'done';
    r['doneAt'] = today();
    tnotify(t['id'], 'announce', 'Giấy xác nhận tạm trú', 'Giấy xác nhận tạm trú của bạn đã sẵn sàng. Vui lòng nhận tại văn phòng quản lý.');
    notify('tenant', 'Tạm trú', 'Đã cấp giấy xác nhận tạm trú cho ${t['name']}.', {'kind': 'tenant', 'id': t['id']}, t['propId'], t['id']);
    commit();
    toast('Đã cập nhật');
  }
}

void payFixed(String pid, String k) {
  final ym = curYM();
  final f = db['fixed'][pid][ym];
  f['paid'][k] = true;
  final label = fixedLabel(k);
  notify('expense', 'Chi phí cố định', 'Đã đóng ${label.toLowerCase()} ${propName(pid)} tháng ${int.parse(ym.substring(5))}/${ym.substring(0, 4)} (${money(f['items'][k])}).', {'kind': 'fixed', 'propId': pid, 'ym': ym, 'cat': k}, pid);
  commit();
  toast('Đã ghi nhận thanh toán ${label.toLowerCase()}');
}

void gotoCreateInvoices(BuildContext context) {
  InvoicesScreen.req.value = {'sec': 'send', 'sub': 'create'};
  goTab('o_invoices', reset: true);
}

/// Danh sách hợp đồng sắp/đã hết hạn + nút gia hạn.
List<Widget> contractList(BuildContext context, bool Function(J) filter) {
  final list = activeTenants().where(filter).toList()..sort((a, b) => contractEnd(a).compareTo(contractEnd(b)));
  if (list.isEmpty) return [const Empty('check', 'Không có việc nào cần xử lý.')];
  return [
    ListBox([
      for (final t in list)
        () {
          final e = contractEnd(t);
          final d = daysBetween(today(), e);
          return RowItem(
            leading: CodeBadge(t['roomId'], t['box']),
            title: t['name'],
            sub: '${propName(t['propId'])} · hết hạn ${fmtDate(e)}',
            trailing: RCol(Bdg(d < 0 ? 'Quá ${-d} ngày' : 'Còn $d ngày', d < 0 ? 'red' : d <= 10 ? 'amber' : 'blue'), Padding(padding: const EdgeInsets.only(top: 3), child: Btn('Gia hạn', () => renewSheet(context, t), sm: true))),
            onTap: () => nav(context, TenantDetailScreen(t['id'])),
          );
        }(),
    ]),
  ];
}

Future<void> renewSheet(BuildContext context, J t) async {
  final fm = FormCtl({'add': '6'});
  await openSheet(
    context,
    title: 'Gia hạn hợp đồng',
    body: (ctx, setS) => [
      Note('', child: Text.rich(TextSpan(style: const TextStyle(fontSize: 12.5, color: C.ink2), children: [
        TextSpan(text: '${t['name']} · ${placeLabel(t['roomId'], t['box'])}\nHết hạn hiện tại: '),
        TextSpan(text: fmtDate(contractEnd(t)), style: const TextStyle(fontWeight: FontWeight.w700)),
      ]))),
      FChips(fm, 'add', 'Gia hạn thêm', const [('3', '3 tháng'), ('6', '6 tháng'), ('12', '12 tháng')], onChanged: (_) => setS(() {})),
      FText(fm, 'price', 'Giá thuê mới (để trống nếu giữ nguyên)', money: true, ph: fmtNum(t['price'])),
      Note('', child: Text.rich(TextSpan(style: const TextStyle(fontSize: 12.5, color: C.ink2), children: [
        const TextSpan(text: 'Hết hạn mới: '),
        TextSpan(text: fmtDate(addMonths(contractEnd(t), int.parse(fm.s('add').isEmpty ? '0' : fm.s('add')))), style: const TextStyle(fontWeight: FontWeight.w700)),
      ]))),
    ],
    footer: (ctx, _) => [
      Btn('Hủy', () => Navigator.pop(ctx)),
      Btn.pri('Xác nhận gia hạn', () {
        extendContract(t, int.parse(fm.s('add')));
        t['moveOutDate'] = null;
        if (fm.m('price') > 0) t['price'] = fm.m('price');
        notify('tenant', 'Gia hạn hợp đồng', 'Đã gia hạn hợp đồng ${t['name']} đến ${fmtDate(contractEnd(t))}.', {'kind': 'tenant', 'id': t['id']}, t['propId'], t['id']);
        tnotify(t['id'], 'announce', 'Hợp đồng đã được gia hạn', 'Hợp đồng thuê của bạn được gia hạn đến ${fmtDate(contractEnd(t))}.');
        Navigator.pop(ctx);
        commit();
        toast('Đã gia hạn hợp đồng');
      }),
    ],
  );
  fm.dispose();
}

/// Ô nhập chỉ số điện theo phòng.
class MeterForm extends StatelessWidget {
  const MeterForm({super.key, required this.fm, required this.ym});
  final FormCtl fm;
  final String ym;
  @override
  Widget build(BuildContext context) {
    final rooms = L('rooms').where((r) => r['boxes'] == null && tenantsInRoom(r['id']).isNotEmpty).toList();
    final byProp = groupBy(rooms, (r) => r['propId'] as String);
    return ListenableBuilder(
      listenable: fm,
      builder: (_, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Nhập chỉ số công tơ cuối kỳ ${fmtYM(ym)}. Hóa đơn chưa gửi của phòng sẽ tự cập nhật tiền điện. Sleepbox tính phí điện cố định nên không cần ghi.', style: tS),
        for (final pid in byProp.keys) ...[
          Sec('${propName(pid)} · ${money(elecPriceOf(pid))}/kWh'),
          ListBox([
            for (final r in byProp[pid]!)
              () {
                final m = (db['meters'][r['id']] as Map?) ?? {};
                final old = m[ymAdd(ym, -1)];
                final k = 'm_${r['id']}';
                if (!fm.f.containsKey(k) && m[ym] != null) fm.ctl(k).text = '${m[ym]}';
                final raw = (fm.f[k] ?? (m[ym] ?? '')).toString().trim();
                final use = raw.isNotEmpty && old != null ? (int.tryParse(raw) ?? 0) - toNum(old) : null;
                final e = fm.err[k];
                final missing = m[ym] == null && (fm.f[k] ?? '').toString().isEmpty;
                return RowItem(
                  leading: CodeChip(r['code']),
                  title: tenantsInRoom(r['id']).map((t) => t['name']).join(', '),
                  subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text.rich(TextSpan(style: tS, children: [
                      TextSpan(text: 'Kỳ trước: ${old != null ? fmtNum(old) : '—'}'),
                      if (use != null) ...[
                        const TextSpan(text: ' · Tiêu thụ '),
                        TextSpan(text: '${numStr(use)} kWh', style: TextStyle(fontWeight: FontWeight.w700, color: use < 0 ? C.red : C.ink)),
                      ],
                    ])),
                    if (e != null) Text(e, style: const TextStyle(fontSize: 12, color: C.red)),
                  ]),
                  trailing: SizedBox(
                    width: 96,
                    child: TextField(
                      controller: fm.ctl(k),
                      keyboardType: TextInputType.number,
                      onChanged: (_) => fm.refresh(),
                      style: const TextStyle(fontSize: 13.5),
                      decoration: InputDecoration(
                        hintText: 'Chỉ số mới',
                        contentPadding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: e != null ? C.red : missing ? C.amber : C.line2)),
                      ),
                    ),
                  ),
                );
              }(),
          ]),
        ],
      ]),
    );
  }
}

void saveMeters(FormCtl fm, String ym) {
  fm.err = {};
  final upd = <(String, int)>[];
  for (final k in fm.f.keys.where((k) => k.startsWith('m_'))) {
    final rid = k.substring(2);
    final raw = fm.f[k].toString().trim();
    if (raw.isEmpty) continue;
    final v = int.tryParse(raw.replaceAll(RegExp(r'\D'), ''));
    final old = ((db['meters'][rid] as Map?) ?? {})[ymAdd(ym, -1)];
    if (v == null || (old != null && v < toNum(old))) {
      fm.err[k] = 'Chỉ số mới phải ≥ kỳ trước ($old)';
      continue;
    }
    upd.add((rid, v));
  }
  if (fm.err.isNotEmpty) {
    fm.refresh();
    toast('Có chỉ số không hợp lệ', 'alert');
    return;
  }
  var n = 0;
  for (final (rid, v) in upd) {
    final m = (db['meters'][rid] ??= <String, dynamic>{}) as Map;
    if (m[ym] != v) n++;
    m[ym] = v;
    for (final x in L('invoices').where((x) => x['roomId'] == rid && x['period'] == ym && ['draft', 'scheduled'].contains(x['status']))) {
      x['elecNew'] = v;
    }
    for (final x in L('invoices').where((x) => x['roomId'] == rid && x['period'] == ymAdd(ym, 1) && ['draft', 'scheduled'].contains(x['status']))) {
      x['elecOld'] = v;
    }
  }
  fm.f.clear();
  commit();
  fm.refresh();
  toast(n > 0 ? 'Đã lưu chỉ số $n phòng' : 'Không có thay đổi');
}

/* ---------- báo cáo kỳ ---------- */
class ReportScreen extends StatefulWidget {
  const ReportScreen(this.pid, this.label, this.months, {super.key});
  final String pid, label;
  final List<String> months;
  @override
  State<ReportScreen> createState() => _ReportState();
}

class _ReportState extends State<ReportScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final p = widget;
    final m = metricsFor(p.pid, p.months);
    final multi = p.months.length > 1;
    final fx = [for (final c in fixedCats) (c.label, sumOf(p.months, (x) => fixedOf(p.pid, x, c.k)))].where((x) => x.$2 != 0).toList();
    final ve = L('varExp').where((e) => p.months.contains((e['date'] as String).substring(0, 7)) && pidMatch(p.pid, e['propId'])).toList()..sort((a, b) => toNum(b['amount']).compareTo(toNum(a['amount'])));
    final paid = L('invoices').where((x) => x['status'] == 'paid' && p.months.contains(x['period']) && pidMatch(p.pid, x['propId'])).toList();
    return Scr(
      title: 'Báo cáo ${p.label}',
      sub: p.pid == 'all' ? 'Tất cả nhà' : propName(p.pid),
      body: [
        InvHead('Lợi nhuận', money(m.profit), multi ? '${p.months.length} tháng · ${fmtYM(p.months.first)} → ${fmtYM(p.months.last)}' : 'Tháng ${fmtYM(p.months.first)}'),
        const Gap(12),
        KVList([
          KVRow('Doanh thu', money(m.rev), color: C.green),
          KVRow('Chi phí cố định', money(m.fixed)),
          KVRow('Chi phí lưu động', money(m.vr)),
          KVRow('Tổng chi phí', money(m.cost), color: C.red),
          KVRow('Lợi nhuận', money(m.profit), bold: true, color: posNeg(m.profit)),
          KVRow('Phòng/box trống${multi ? ' (cuối kỳ)' : ''}', '${numStr(m.vacant)} / ${m.units}'),
          KVRow('Tỉ lệ lấp đầy${multi ? ' (cuối kỳ)' : ''}', fmtPct(m.occRate)),
          if (multi) KVRow('Tỉ lệ lấp đầy trung bình', fmtPct(m.avgOccRate)),
        ]),
        if (p.pid == 'all') ...[
          const Sec('Theo nhà'),
          () {
            final ps = L('properties');
            final ms = [for (final pp in ps) metricsFor(pp['id'], p.months)];
            return SimpleTable(
              head: const ['Nhà', 'Thu', 'Chi', 'Lãi', 'Lấp đầy'],
              rows: [for (var i = 0; i < ps.length; i++) [ps[i]['name'], moneyShort(ms[i].rev), moneyShort(ms[i].cost), moneyShort(ms[i].profit), fmtPct(ms[i].occRate)]],
              colors: [for (var i = 0; i < ps.length; i++) [null, null, null, posNeg(ms[i].profit), null]],
              onTap: (i) => nav(context, ReportScreen(ps[i]['id'], p.label, p.months)),
            );
          }(),
        ],
        if (fx.isNotEmpty) ...[const Sec('Chi phí cố định'), KVList([for (final x in fx) KVRow(x.$1, money(x.$2))])],
        Sec('Chi phí lưu động (${ve.length})'),
        if (ve.isEmpty)
          const CardBox(child: Text('Không có chi phí lưu động.', style: tS))
        else ...[
          ListBox([for (final e in ve.take(12)) varRow(context, e)]),
          if (ve.length > 12) Padding(padding: const EdgeInsets.only(top: 6), child: Text('và ${ve.length - 12} khoản khác…', style: tS)),
        ],
        if (paid.isNotEmpty) ...[
          Sec('Hóa đơn đã thu (${paid.length})'),
          ListBox([for (final x in paid.take(10)) invRow(context, x)]),
        ] else if (p.months.any((mm) => sLe(mm, histEnd)))
          const Padding(padding: EdgeInsets.only(top: 10), child: Text('Doanh thu trước T10/2026 là số liệu tổng hợp đã nhập từ sổ sách cũ.', style: tS)),
      ],
    );
  }
}

/// Khối tiêu đề tối (inv-head).
class InvHead extends StatelessWidget {
  const InvHead(this.label, this.value, [this.foot, this.extra, this.alert = false]);
  final String label, value;
  final String? foot;
  final Widget? extra;
  /// Viền đỏ bên trái (quá hạn).
  final bool alert;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: C.priSoft, borderRadius: BorderRadius.circular(radius), border: Border.all(color: C.priLine)),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (alert) Container(width: 4, color: C.red),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: const TextStyle(fontSize: 12, color: C.deepSub)),
                  Text(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: C.deep, fontFeatures: [FontFeature.tabularFigures()])),
                  if (foot != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(foot!, style: const TextStyle(fontSize: 12, color: C.deepSub))),
                  ?extra,
                ]),
              ),
            ),
          ]),
        ),
      );
}

class VacantScreen extends StatefulWidget {
  const VacantScreen(this.pid, {super.key});
  final String pid;
  @override
  State<VacantScreen> createState() => _VacantState();
}

class _VacantState extends State<VacantScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final fu = freeUnits(widget.pid);
    return Scr(
      title: 'Phòng trống',
      sub: propName(widget.pid),
      body: fu.isEmpty
          ? [const Empty('check', 'Không còn phòng trống')]
          : [
              ListBox([
                for (final u in fu)
                  RowItem(
                    leading: CodeBadge(u['roomId'], u['box']),
                    title: unitFull(u['roomId'], u['box']),
                    sub: 'Giá niêm yết ${money(room(u['roomId'])!['price'])}/tháng',
                    trailing: Btn.pri('Thêm khách', () => nav(context, TenantFormScreen(propId: widget.pid, roomId: u['roomId'], box: u['box'])), sm: true),
                  ),
              ]),
            ],
    );
  }
}

class VarHistoryScreen extends StatefulWidget {
  const VarHistoryScreen(this.pid, this.from, this.to, {super.key, this.equip, this.type});
  final String pid, from, to;
  final String? equip, type;
  @override
  State<VarHistoryScreen> createState() => _VarHistoryState();
}

class _VarHistoryState extends State<VarHistoryScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final p = widget;
    final list = L('varExp').where((e) {
      final ym = (e['date'] as String).substring(0, 7);
      return !sLt(ym, p.from) && sLe(ym, p.to) && pidMatch(p.pid, e['propId']) && (p.equip == null || e['equip'] == p.equip) && (p.type == null || e['type'] == p.type);
    }).toList()
      ..sort((a, b) => (b['date'] as String).compareTo(a['date']));
    return Scr(
      title: p.equip ?? p.type ?? 'Lịch sử chi phí',
      sub: '${p.pid == 'all' ? 'Tất cả nhà' : propName(p.pid)} · ${fmtYM(p.from)} → ${fmtYM(p.to)}',
      body: [
        Grid2([Stat('Tổng chi', money(sumOf(list, (e) => toNum(e['amount']))), sm: true), Stat('Số lần', '${list.length} lần', sm: true)]),
        const Gap(10),
        if (list.isEmpty) const Empty('wallet', 'Không có dữ liệu') else ListBox([for (final e in list) varRow(context, e)]),
      ],
    );
  }
}

class ReminderScreen extends StatefulWidget {
  const ReminderScreen(this.id, {super.key});
  final String id;
  @override
  State<ReminderScreen> createState() => _ReminderState();
}

class _ReminderState extends State<ReminderScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final r = L('reminders').firstWhere((x) => x['id'] == widget.id);
    final items = [for (final i in r['items'] as List) (i: i, x: invoice(i['invoiceId']))].where((o) => o.x != null).toList();
    final paid = items.where((o) => o.x!['status'] == 'paid').toList();
    return Scr(
      title: 'Nhắc nhở thanh toán',
      sub: fmtDT(r['time']),
      body: [
        Row(children: [
          Expanded(child: Stat('Đã nhắc', '${items.length}')),
          const SizedBox(width: 8),
          Expanded(child: Stat('Đã thanh toán', '${paid.length}', color: C.green)),
          const SizedBox(width: 8),
          Expanded(child: Stat('Còn nợ', moneyShort(sumOf(items.where((o) => o.x!['status'] != 'paid'), (o) => invTotal(o.x))), sm: true, color: C.red)),
        ]),
        const Sec('Danh sách khách'),
        ListBox([
          for (final o in items)
            RowItem(
              leading: CodeBadge(o.x!['roomId'], o.x!['box']),
              title: tenantName(o.x!['tenantId']),
              subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${propName(o.x!['propId'])} · ${o.x!['code']} · ${fmtYM(o.x!['period'])} · hạn ${fmtDate(o.x!['due'])}', style: tS),
                const Text('Đã gửi nhắc · đã nhận thông báo', style: tS),
              ]),
              trailing: RCol(Amt(toNum(o.i['amount'])), o.x!['status'] == 'paid' ? Bdg('Đã trả ${fmtDate(o.x!['paidAt'])}', 'green') : invStatusBadge(o.x!)),
              onTap: () => nav(context, o.x!['status'] == 'paid' ? PaymentDetailScreen(o.x!['id']) : UnpaidDetailScreen(o.x!['id'])),
            ),
        ]),
      ],
    );
  }
}

/* ---------- soạn thông báo ---------- */
class ComposeScreen extends StatefulWidget {
  const ComposeScreen({super.key, this.id});
  final String? id;
  @override
  State<ComposeScreen> createState() => _ComposeState();
}

class _ComposeState extends State<ComposeScreen> with Watch {
  late FormCtl fm;
  List propIds = [], roomIds = [], tenantIds = [];
  String rprop = 'p1', q = '';

  J? get bc => widget.id == null ? null : L('broadcasts').cast<J?>().firstWhere((b) => b!['id'] == widget.id, orElse: () => null);

  @override
  void initState() {
    super.initState();
    _init();
  }

  void _init() {
    final b = bc;
    fm = FormCtl(b != null ? {'title': b['title'], 'content': b['content'], 'mode': b['target']['mode'], 'at': b['scheduledAt'] ?? ''} : {'title': '', 'content': '', 'mode': 'all', 'at': ''});
    propIds = b != null ? List.of(b['target']['propIds']) : [];
    roomIds = b != null ? List.of(b['target']['roomIds']) : [];
    tenantIds = b != null ? List.of(b['target']['tenantIds']) : [];
  }

  @override
  void dispose() {
    fm.dispose();
    super.dispose();
  }

  J get target => {'mode': fm.f['mode'], 'propIds': propIds, 'roomIds': roomIds, 'tenantIds': tenantIds};

  void toggle(List a, dynamic id) => setState(() => a.contains(id) ? a.remove(id) : a.add(id));

  @override
  Widget build(BuildContext context) {
    final b = bc;
    if (b != null && b['status'] == 'cancelled') {
      return Scr(title: 'Sửa thông báo', body: [
        const AlertBox('Thông báo này đã bị hủy. Bạn có thể khôi phục thành bản nháp để chỉnh sửa.', kind: 'warn'),
        CardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(b['title'], style: const TextStyle(fontWeight: FontWeight.w700)), const Gap(6), Text(b['content'], style: const TextStyle(fontSize: 13))])),
        const Gap(12),
        Btn('Khôi phục thành bản nháp', () {
          b['status'] = 'draft';
          fm.dispose();
          _init();
          commit();
        }, block: true),
      ]);
    }
    return ListenableBuilder(
      listenable: fm,
      builder: (_, _) {
        final mode = fm.f['mode'];
        final rec = bcRecipients(target);
        return Scr(
          title: widget.id != null ? 'Sửa thông báo' : 'Gửi thông báo',
          body: [
            if (b != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(children: [bcStatusBadge(b['status']), const SizedBox(width: 6), Text('Tạo ${fmtDT(b['createdAt'])}', style: tS)])),
            FText(fm, 'title', 'Tiêu đề', req: true, ph: 'VD: Lịch cúp điện ngày 30/11'),
            FText(fm, 'content', 'Nội dung', req: true, lines: 4, ph: 'Nội dung thông báo gửi tới khách thuê'),
            FChips(fm, 'mode', 'Người nhận', const [('all', 'Tất cả nhà'), ('prop', 'Chọn nhà'), ('room', 'Chọn phòng'), ('tenant', 'Chọn khách')], req: true),
            if (mode == 'prop')
              ListBox([
                for (final pp in L('properties'))
                  RowItem(leading: Cb(propIds.contains(pp['id'])), title: pp['name'], sub: '${activeTenants().where((t) => t['propId'] == pp['id']).length} khách', onTap: () => toggle(propIds, pp['id'])),
              ]),
            if (mode == 'room') ...[
              MiniSelect(rprop, propOpts(), (v) => setState(() => rprop = v)),
              const Gap(8),
              ListBox([
                for (final r in roomsOf(rprop))
                  () {
                    final n = tenantsInRoom(r['id']).length;
                    return Opacity(
                      opacity: n > 0 ? 1 : .5,
                      child: RowItem(leading: Cb(roomIds.contains(r['id'])), title: r['code'], sub: n > 0 ? '$n khách' : 'Phòng trống', onTap: n > 0 ? () => toggle(roomIds, r['id']) : null),
                    );
                  }(),
              ]),
            ],
            if (mode == 'tenant') ...[
              SearchBox(q, (v) => setState(() => q = v), ph: 'Tìm tên, phòng, số điện thoại'),
              ListBox([
                for (final t in activeTenants().where((t) => matchQ(q, [t['name'], t['phone'], unitFull(t['roomId'], t['box'])])))
                  RowItem(leading: Cb(tenantIds.contains(t['id'])), title: t['name'], sub: '${prop(t['propId'])!['short']} · ${unitFull(t['roomId'], t['box'])}', onTap: () => toggle(tenantIds, t['id']), dense: true),
              ]),
            ],
            const Gap(12),
            Note('', icon: 'users', child: Text.rich(TextSpan(style: const TextStyle(fontSize: 12.5, color: C.ink2), children: [
              const TextSpan(text: 'Sẽ gửi tới '),
              TextSpan(text: '${rec.length}', style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: ' khách${rec.isNotEmpty && rec.length <= 4 ? ': ${rec.map(tenantName).join(', ')}' : ''}'),
            ]))),
            FDate(fm, 'at', 'Thời gian gửi (nếu lên lịch)', time: true, hint: 'Để trống nếu gửi ngay. Thông báo đã lên lịch vẫn có thể sửa trước giờ gửi.'),
            if (b != null && (b['status'] == 'scheduled' || b['status'] == 'draft'))
              Btn(b['status'] == 'scheduled' ? 'Hủy thông báo đã lên lịch' : 'Hủy bản nháp', () => _cancel(b), kind: BtnKind.danger, block: true),
          ],
          footer: ActionBar(children: [
            Btn('Lưu nháp', () => _save('draft'), sm: true),
            Btn('Lên lịch', () => _save('schedule'), icon: 'clock', sm: true),
            Btn('Gửi ngay', () => _save('now'), kind: BtnKind.pri, icon: 'send', sm: true),
          ]),
        );
      },
    );
  }

  Future<void> _cancel(J b) async {
    if (!await confirmBox(context, title: 'Hủy thông báo?', msg: 'Thông báo sẽ chuyển sang trạng thái Đã hủy và không được gửi.', ok: 'Hủy thông báo', danger: true, cancel: 'Không')) return;
    b['status'] = 'cancelled';
    b['scheduledAt'] = null;
    if (mounted) Navigator.pop(context);
    commit();
    toast('Đã hủy thông báo');
  }

  Future<void> _save(String mode) async {
    final tg = target;
    final rules = <(String, String, bool Function(dynamic)?)>[('title', 'Vui lòng nhập tiêu đề', null), ('content', 'Vui lòng nhập nội dung', null)];
    if (mode != 'draft') rules.add(('mode', 'Chưa chọn người nhận', (_) => bcRecipients(tg).isNotEmpty));
    if (mode == 'schedule') rules.add(('at', 'Chọn thời gian gửi trong tương lai', (v) => v != null && v.toString().isNotEmpty && !sLe(v, nowStr())));
    if (!fm.validate(rules)) return;
    if (mode == 'now' && !await confirmBox(context, title: 'Gửi thông báo ngay?', msg: '"${fm.s('title')}" sẽ được gửi tới ${bcRecipients(tg).length} khách. Sau khi gửi không thể chỉnh sửa.', ok: 'Gửi ngay')) return;
    var b = bc;
    if (b == null) {
      b = {'id': uid('bc'), 'createdAt': nowStr(), 'recipients': <dynamic>[], 'sentAt': null};
      (db['broadcasts'] as List).insert(0, b);
    }
    b.addAll({'title': fm.s('title'), 'content': fm.s('content'), 'target': tg, 'scheduledAt': mode == 'schedule' ? fm.s('at') : null, 'status': mode == 'schedule' ? 'scheduled' : 'draft'});
    if (mode == 'now') sendBroadcast(b);
    OverviewScreen.req.value = {'tab': 'notif', 'nsub': mode == 'now' ? 'hist' : 'comp'};
    if (mounted) Navigator.pop(context);
    commit();
    toast(mode == 'now' ? 'Đã gửi tới ${(b['recipients'] as List).length} khách' : mode == 'schedule' ? 'Đã lên lịch gửi ${fmtDT(b['scheduledAt'])}' : 'Đã lưu bản nháp');
  }
}

class BcDetailScreen extends StatefulWidget {
  const BcDetailScreen(this.id, {super.key});
  final String id;
  @override
  State<BcDetailScreen> createState() => _BcDetailState();
}

class _BcDetailState extends State<BcDetailScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final b = L('broadcasts').firstWhere((x) => x['id'] == widget.id);
    return Scr(title: 'Chi tiết thông báo', body: [
      CardBox(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          bcStatusBadge(b['status']),
          const Gap(6),
          Text(b['title'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const Gap(8),
          Text(b['content'], style: const TextStyle(fontSize: 13.5)),
        ]),
      ),
      const Gap(12),
      KVList([KVRow('Phạm vi', bcTargetLabel(b['target'])), KVRow('Đã gửi lúc', fmtDT(b['sentAt'])), KVRow('Người nhận', '${(b['recipients'] as List).length} khách')]),
      const Gap(12),
      const AlertBox('Thông báo đã gửi không thể chỉnh sửa.'),
      const Sec('Người nhận'),
      ListBox([
        for (final id in b['recipients'] as List)
          if (tenant(id) != null)
            () {
              final t = tenant(id)!;
              final tn = L('tnotifs').cast<J?>().firstWhere((n) => n!['tenantId'] == id && n['ref'] != null && n['ref']['id'] == b['id'], orElse: () => null);
              final read = tn != null && tn['read'] == true;
              return RowItem(leading: CodeBadge(t['roomId'], t['box']), title: t['name'], sub: propName(t['propId']), trailing: Bdg(read ? 'Đã xem' : 'Chưa xem', read ? 'green' : 'gray'));
            }(),
      ]),
    ]);
  }
}

/* ---------- tài khoản ngân hàng ---------- */
Future<void> bankSheet(BuildContext context, [J? b]) async {
  final fm = FormCtl(b != null
      ? {'bank': b['bank'], 'holder': b['holder'], 'number': b['number'], 'scope': b['scope'], 'propId': b['propId'] ?? firstPropId(), 'roomId': b['roomId'] ?? '', 'isDefault': b['isDefault'] == true}
      : {'bank': 'VCB', 'holder': '', 'number': '', 'scope': 'all', 'propId': firstPropId(), 'roomId': '', 'isDefault': L('banks').isEmpty});
  await openSheet(
    context,
    title: b != null ? 'Sửa tài khoản ngân hàng' : 'Thêm tài khoản ngân hàng',
    body: (ctx, setS) {
      final f = fm.f;
      return [
        FSelect(fm, 'bank', 'Ngân hàng', [for (final x in banks) (x.code, x.name)], req: true),
        FText(fm, 'holder', 'Chủ tài khoản', req: true, ph: 'VD: NGUYEN VAN CHANH', hint: 'Viết in hoa không dấu, đúng như trên thẻ'),
        FText(fm, 'number', 'Số tài khoản', req: true, number: true, ph: '6–19 chữ số'),
        FChips(fm, 'scope', 'Áp dụng cho', const [('all', 'Tất cả nhà'), ('prop', 'Một nhà'), ('room', 'Một phòng')], onChanged: (_) => setS(() {})),
        if (f['scope'] != 'all')
          FSelect(fm, 'propId', 'Nhà', propOpts(), req: true, onChanged: (_) => setS(() {
                fm.f['roomId'] = '';
              })),
        if (f['scope'] == 'room') FSelect(fm, 'roomId', 'Phòng', roomOpts(f['propId']), req: true, ph: 'Chọn phòng'),
        if (f['scope'] == 'all')
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(children: [
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Đặt làm tài khoản mặc định', style: tT),
                  Text('Dùng cho nhà/phòng chưa cấu hình riêng', style: tS),
                ]),
              ),
              Toggle(f['isDefault'] == true, (v) => setS(() => f['isDefault'] = v)),
            ]),
          ),
        if (b != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Btn('Xóa tài khoản', () async {
              if (!await confirmBox(ctx, title: 'Xóa tài khoản ngân hàng?', msg: '${bankBy(b['bank']).name} · ${b['number']} sẽ bị xóa. Hóa đơn chưa gửi sẽ dùng tài khoản khác theo thứ tự ưu tiên.', ok: 'Xác nhận xóa', danger: true)) return;
              (db['banks'] as List).remove(b);
              for (final x in L('invoices')) {
                if (x['bankId'] == b['id']) x['bankId'] = null;
              }
              final bs = L('banks');
              if (bs.isNotEmpty && !bs.any((x) => x['isDefault'] == true)) {
                bs.firstWhere((x) => x['scope'] == 'all', orElse: () => bs.first)['isDefault'] = true;
              }
              if (ctx.mounted) Navigator.pop(ctx);
              commit();
              toast('Đã xóa tài khoản');
            }, kind: BtnKind.danger, icon: 'trash', block: true),
          ),
      ];
    },
    footer: (ctx, _) => [
      Btn('Hủy', () => Navigator.pop(ctx)),
      Btn.pri('Lưu', () {
        final f = fm.f;
        fm.set('holder', unaccent(fm.s('holder')).toUpperCase());
        fm.set('number', fm.s('number').replaceAll(RegExp(r'\s'), ''));
        if (!fm.validate([
          ('holder', 'Nhập tên chủ tài khoản', null),
          ('number', 'Số tài khoản gồm 6–19 chữ số', (v) => RegExp(r'^\d{6,19}$').hasMatch(v.toString())),
          ('roomId', 'Chọn phòng', (v) => f['scope'] != 'room' || (v ?? '').toString().isNotEmpty),
        ])) {
          return;
        }
        var x = b;
        if (x == null) {
          x = {'id': uid('a')};
          (db['banks'] as List).add(x);
        }
        x.addAll({
          'bank': f['bank'], 'holder': f['holder'], 'number': f['number'], 'scope': f['scope'],
          'propId': f['scope'] == 'all' ? null : f['propId'], 'roomId': f['scope'] == 'room' ? f['roomId'] : null,
          'isDefault': f['scope'] == 'all' && f['isDefault'] == true,
        });
        if (x['isDefault'] == true) {
          for (final y in L('banks')) {
            if (y != x) y['isDefault'] = false;
          }
        }
        if (!L('banks').any((y) => y['isDefault'] == true)) {
          final a = L('banks').cast<J?>().firstWhere((y) => y!['scope'] == 'all', orElse: () => null);
          if (a != null) a['isDefault'] = true;
        }
        Navigator.pop(ctx);
        commit();
        toast('Đã lưu tài khoản ngân hàng');
      }),
    ],
  );
  fm.dispose();
}


/// Khối báo cáo của người nhận nhắc nhở ẩn danh.
class AnonReportBlock extends StatelessWidget {
  const AnonReportBlock(this.a, {super.key, this.forOwner = false});
  final J a;
  final bool forOwner;
  @override
  Widget build(BuildContext context) {
    final r = a['report'];
    if (r == null) return const SizedBox();
    final imgs = (r['imgs'] as List?) ?? const [];
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: C.amberSoft, borderRadius: BorderRadius.circular(8)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${tr(forOwner ? 'Người nhận báo cáo' : 'Bạn đã báo cáo chủ nhà')} · ${tr(anonRepLabel(r['type']))} · ${fmtDT(r['time'])}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        if ((r['content'] ?? '') != '') Padding(padding: const EdgeInsets.only(top: 2), child: Text(r['content'])),
        if (imgs.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: ThumbRow(imgs)),
        if (r['seenAt'] != null)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text('${tr('Chủ nhà đã xem')} ${fmtDT(r['seenAt'])}', style: tS))
        else if (!forOwner)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text(tr('Chủ nhà chưa xem'), style: tS)),
      ]),
    );
  }
}

/// Cấp mã mới cho khách (mã cũ hết hiệu lực ngay). Khách dùng mã để kích hoạt / đặt lại mật khẩu.
Future<void> reissueCode(BuildContext context, J t) async {
  if (!await confirmBox(context, title: 'Cấp mã mới', msg: 'Mã cũ của ${t['name']} sẽ hết hiệu lực ngay. Khách dùng mã mới (1 lần) để ${tenantHasPw(t) ? 'đặt lại mật khẩu' : 'kích hoạt tài khoản'}. Bạn cần gửi mã mới cho khách.', ok: 'Cấp mã mới')) return;
  issueLoginCode(t);
  notify('tenant', 'Cấp mã mới cho khách', 'Đã cấp mã mới cho ${t['name']} (${placeLabel(t['roomId'], t['box'])}).', {'kind': 'tenant', 'id': t['id']}, t['propId'], t['id']);
  commit();
  if (!context.mounted) return;
  await openSheet(
    context,
    title: 'Mã mới cho khách',
    body: (ctx, _) => [
      CardBox(
        child: Column(children: [
          Text(tenantHasPw(t) ? 'Mã đặt lại mật khẩu (1 lần)' : 'Mã kích hoạt (1 lần)', style: tS),
          Text('${t['account']['code']}', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: 6)),
          Text('${t['name']} · ${t['phone']}', style: tS),
        ]),
      ),
      const Sec('Nội dung gửi khách (SMS / Zalo)'),
      Note(loginCodeMsg(t), icon: 'mail'),
    ],
    footer: (ctx, _) => [
      Btn('Đóng', () => Navigator.pop(ctx)),
      Btn.pri('Sao chép gửi khách', () => copyText(loginCodeMsg(t)), icon: 'copy'),
    ],
  );
}


/* ---------- cú pháp nội dung chuyển khoản theo tài khoản ---------- */
J? synTenantFor(J b, bool box) => activeTenants().cast<J?>().firstWhere((t) => ((t!['box'] ?? '') != '') == box && resolveBank(t['propId'], t['roomId'])?['id'] == b['id'], orElse: () => null);

String synSample(J b, bool box, [String? mode]) {
  final s = bankSyntax(b);
  mode ??= box ? s.sleep : s.room;
  final t = synTenantFor(b, box);
  if (t != null) {
    final x = L('invoices').cast<J?>().firstWhere((i) => i!['tenantId'] == t['id'] && !['sent', 'paid'].contains(i['status']), orElse: () => null) ??
        {'code': 'HD${curYM().substring(2, 4)}${curYM().substring(5)}-1001', 'propId': t['propId'], 'roomId': t['roomId'], 'box': t['box']};
    return synContent(mode, roomCode: room(t['roomId'])?['code'] ?? '', box: t['box'], name: t['name'], legacy: invContentLegacy(x));
  }
  return synContent(mode, roomCode: 'P201', box: '102B', name: 'Nguyễn Văn A', legacy: box ? 'HD26111023 GVP102B' : 'HD26111043 BTP201');
}

Future<void> synSheet(BuildContext context, J b) async {
  final s0 = bankSyntax(b);
  final fm = FormCtl({'room': s0.room, 'sleep': s0.sleep});
  await openSheet(
    context,
    title: 'Cú pháp chuyển khoản',
    body: (ctx, setS) {
      final tmp = {...b, 'syntax': {'room': fm.f['room'], 'sleep': fm.f['sleep']}};
      final tr0 = synTenantFor(b, false), tb0 = synTenantFor(b, true);
      Widget pv(bool box, String mode, J? t) => Note('', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(style: const TextStyle(fontSize: 12.5, color: C.ink2), children: [const TextSpan(text: 'Xem trước: '), TextSpan(text: synSample(tmp, box, mode), style: const TextStyle(fontWeight: FontWeight.w700))])),
            Text(t != null ? 'Theo khách ${t['name']} · ${placeLabel(t['roomId'], box ? t['box'] : null)}' : 'Ví dụ mẫu', style: tS),
          ]));
      return [
        Note('${bankBy(b['bank']).name} · ${b['number']}\n${b['holder']} · Áp dụng: ${bankScopeLabel(b)}'),
        FChips(fm, 'room', 'Căn trọ thông thường', roomSyn, onChanged: (_) => setS(() {})),
        if (tr0 == null) const Padding(padding: EdgeInsets.only(bottom: 6), child: Text('Tài khoản này hiện chưa nhận tiền của phòng trọ thường nào.', style: tS)),
        pv(false, fm.f['room'], tr0),
        FChips(fm, 'sleep', 'Căn Sleepbox', boxSyn, onChanged: (_) => setS(() {})),
        if (tb0 == null) const Padding(padding: EdgeInsets.only(bottom: 6), child: Text('Tài khoản này hiện chưa nhận tiền của box sleepbox nào.', style: tS)),
        pv(true, fm.f['sleep'], tb0),
        const Text('Nội dung được viết không dấu và tự áp dụng cho hóa đơn chưa gửi và mã VietQR. Hóa đơn đã gửi giữ nguyên nội dung khách đã nhận.', style: tS),
      ];
    },
    footer: (ctx, _) => [
      Btn('Hủy', () => Navigator.pop(ctx)),
      Btn.pri('Lưu cài đặt', () {
        b['syntax'] = {'room': fm.f['room'], 'sleep': fm.f['sleep']};
        Navigator.pop(ctx);
        commit();
        toast('Đã lưu cú pháp chuyển khoản');
      }),
    ],
  );
  fm.dispose();
}
