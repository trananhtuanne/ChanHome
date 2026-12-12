// Chủ nhà · Bảo trì & Tồn kho – chuyển từ 09_owner_exp_maint.js (và maintRow ở 06).
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../ui/images.dart';
import '../ui/widgets.dart';
import 'owner_expenses.dart';
import 'owner_tenants.dart';
import 'pm.dart';
import 'storage.dart';

const prioOrder = {'Khẩn cấp': 0, 'Cao': 1, 'Bình thường': 2, 'Thấp': 3};
List<J> sortMaint(List<J> a) => [...a]..sort((x, y) {
    final c = (prioOrder[x['priority']] ?? 9) - (prioOrder[y['priority']] ?? 9);
    return c != 0 ? c : (y['date'] as String).compareTo(x['date']);
  });

Color prioColor(String? p) => switch (p) { 'Khẩn cấp' => C.red, 'Cao' => C.amber, 'Bình thường' => C.blue, _ => C.ink3 };

Widget pdot(String? p) => Container(width: 9, height: 9, margin: const EdgeInsets.only(top: 4), decoration: BoxDecoration(color: prioColor(p), shape: BoxShape.circle));

/// Cú pháp: tên căn + mã phòng + công việc (VD: Sleepbox Gò Vấp P102 máy lạnh chảy nước).
String maintTitle(J m) {
  final c = (m['content'] ?? '').toString();
  final lc = c.isEmpty ? c : c[0].toLowerCase() + c.substring(1);
  return '${propName(m['propId'])} ${room(m['roomId'])?['code'] ?? ''}${m['box'] != null ? ' (box ${m['box']})' : ''} $lc';
}

Widget maintRow(BuildContext context, J m, {bool noStatus = false}) {
  final res = m['resolution'];
  return RowItem(
    leading: pdot(m['priority']),
    title: maintTitle(m),
    wrap: true,
    sub: '${m['reporter']} · ${fmtDate(m['date'])}${m['status'] == 'done' && res != null ? ' · xong ${fmtDate(res['date'])}' : ''}',
    trailing: RCol(prioBadge(m['priority']), noStatus ? null : mStatusBadge(m)),
    onTap: () => nav(context, MaintDetailScreen(m['id'])),
  );
}

class MaintScreen extends StatefulWidget {
  const MaintScreen({super.key});
  static final req = ValueNotifier<String?>(null);
  @override
  State<MaintScreen> createState() => _MaintState();
}

class _MaintState extends State<MaintScreen> with Watch {
  String tab = 'pending', fprop = 'all', froom = 'all', prio = 'all', q = '', cond = 'all', sq = '';

  @override
  void initState() {
    super.initState();
    MaintScreen.req.addListener(_r);
    _r();
  }

  void _r() {
    if (MaintScreen.req.value == null) return;
    setState(() => tab = MaintScreen.req.value!);
    MaintScreen.req.value = null;
  }

  @override
  void dispose() {
    MaintScreen.req.removeListener(_r);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tabs = TabsBar(tab, [('pending', 'Chưa xử lý', unresolvedMaint().length), ('done', 'Đã xử lý', null), ('pm', 'Định kỳ', pmDue().length), ('stock', 'Tồn kho', null)], (v) => setState(() => tab = v));
    final body = tab == 'stock' ? _stock() : tab == 'pm' ? [const PmListPane()] : _list();
    final fab = tab == 'done'
        ? null
        : FloatingActionButton.extended(
            heroTag: 'maintfab',
            backgroundColor: C.pri,
            foregroundColor: Colors.white,
            onPressed: () => tab == 'stock' ? stockSheet(context) : tab == 'pm' ? nav(context, const PmFormScreen()) : nav(context, const MaintFormScreen()),
            icon: const Icon(Icons.add),
            label: Text(tab == 'stock' ? 'Thêm vật tư' : tab == 'pm' ? 'Thêm lịch' : 'Thêm', style: const TextStyle(fontWeight: FontWeight.w600)),
          );
    return Stack(children: [
      Scr(title: 'Bảo trì', logo: true, tabs: tabs, body: [...body, const SizedBox(height: 70)]),
      if (fab != null) Positioned(right: 14, bottom: 14, child: fab),
    ]);
  }

  List<Widget> _list() {
    var list = sortMaint(L('maint').where((m) => (tab == 'done' ? m['status'] == 'done' : m['status'] != 'done') && pidMatch(fprop, m['propId']) && (froom == 'all' || m['roomId'] == froom) && (prio == 'all' || m['priority'] == prio) && matchQ(q, [m['content'], m['reporter'], m['detail']])).toList());
    if (tab == 'done') list.sort((a, b) => (b['resolution']?['date'] ?? '').toString().compareTo((a['resolution']?['date'] ?? '').toString()));
    final out = <Widget>[
      Row(children: [
        Expanded(child: MiniSelect(fprop, propOpts(true), (v) => setState(() {
              fprop = v;
              froom = 'all';
            }))),
        const SizedBox(width: 8),
        Expanded(child: MiniSelect(froom, roomOpts(fprop, true), (v) => setState(() => froom = v))),
      ]),
      const Gap(10),
      ChipsBar(prio, [('all', 'Mọi mức ưu tiên'), for (final p in priorities) (p, prioLabel(p))], (v) => setState(() => prio = v)),
      SearchBox(q, (v) => setState(() => q = v), ph: 'Tìm nội dung, người báo'),
    ];
    if (list.isEmpty) {
      out.add(tab == 'pending' ? const Empty('check', 'Không có việc nào cần xử lý.', 'Không có yêu cầu bảo trì phù hợp bộ lọc.') : const Empty('wrench', 'Chưa có lịch sử'));
      return out;
    }
    if (tab == 'done') {
      out.add(ListBox([
        for (final m in list)
          RowItem(
            leading: const IconChip('check', 'green'),
            title: '${propName(m['propId'])} — ${room(m['roomId'])?['code']} — ${m['content']}',
            wrap: true,
            subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Báo: ${m['reporter']} · ${fmtDate(m['date'])} → xong ${fmtDate(m['resolution']?['date'])}', style: tS),
              Text(m['resolution']?['detail'] ?? '', style: tS),
              if (((m['resolution']?['images'] as List?) ?? const []).isNotEmpty) Text('${(m['resolution']['images'] as List).length} ảnh sau xử lý', style: const TextStyle(fontSize: 12.5, color: C.pri)),
            ]),
            trailing: RCol(prioBadge(m['priority']), toNum(m['resolution']?['expense']) > 0 ? Text(money(m['resolution']['expense']), style: tAmt.copyWith(fontSize: 12.5)) : null),
            onTap: () => nav(context, MaintDetailScreen(m['id'])),
          ),
      ]));
      return out;
    }
    out.add(ListBox([
      for (final m in list)
        RowItem(
          leading: pdot(m['priority']),
          title: '${room(m['roomId'])?['code']}${m['box'] != null ? ' · ${m['box']}' : ''} — ${m['content']}',
          wrap: true,
          subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(propName(m['propId']), style: tS), Text('${m['reporter']} · ${fmtDate(m['date'])}', style: tS)]),
          trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
            prioBadge(m['priority']),
            const SizedBox(height: 4),
            mStatusBadge(m),
            const SizedBox(height: 4),
            Btn.pri('Đã xử lý', () => resolveSheet(context, m), sm: true),
          ]),
          onTap: () => nav(context, MaintDetailScreen(m['id'])),
        ),
    ]));
    return out;
  }

  List<Widget> _stock() {
    final list = L('inventory').where((k) => matchQ(sq, [k['name'], k['location'], k['note']]) && (cond == 'all' || k['condition'] == cond)).toList();
    return [
      SearchBox(sq, (v) => setState(() => sq = v), ph: 'Tìm vật tư, vị trí kho'),
      ChipsBar(cond, [('all', 'Tất cả'), for (final c in conds) (c, c)], (v) => setState(() => cond = v)),
      Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('${list.length} mặt hàng · ${numStr(sumOf(list, (k) => toNum(k['qty'])))} đơn vị', style: tS)),
      if (list.isEmpty)
        const Empty('box', 'Kho trống', 'Thêm vật tư, thiết bị dự phòng để theo dõi.')
      else
        ListBox([
          for (final k in list)
            () {
              final bad = k['condition'] == 'Cần sửa' || k['condition'] == 'Hỏng';
              return RowItem(
                leading: IconChip('box', bad ? 'red' : k['condition'] == 'Mới' ? 'green' : 'blue'),
                title: k['name'],
                subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(k['location'] ?? '', style: tS), if ((k['note'] ?? '') != '') Text(k['note'], style: tS)]),
                trailing: RCol(Text('${k['qty']}', style: tAmt), Bdg(k['condition'], k['condition'] == 'Mới' ? 'green' : bad ? 'red' : 'gray')),
                onTap: () => stockSheet(context, k),
              );
            }(),
        ]),
    ];
  }
}

const conds = ['Mới', 'Tốt', 'Đã qua sử dụng', 'Cần sửa', 'Hỏng'];

Future<void> stockSheet(BuildContext context, [J? k]) async {
  final fm = FormCtl(k != null ? {'name': k['name'], 'qty': '${k['qty']}', 'condition': k['condition'], 'location': k['location'], 'note': k['note']} : {'name': '', 'qty': '1', 'condition': 'Mới', 'location': '', 'note': ''});
  await openSheet(
    context,
    title: k != null ? 'Vật tư trong kho' : 'Thêm vật tư',
    body: (ctx, setS) => [
      FText(fm, 'name', 'Tên sản phẩm', req: true, ph: 'VD: Router TP-Link Archer C6'),
      ListenableBuilder(
        listenable: fm,
        builder: (_, _) => Field(
          label: 'Số lượng',
          req: true,
          err: fm.err['qty'],
          child: Row(children: [
            Btn('−', () => fm.set('qty', '${((int.tryParse(fm.s('qty')) ?? 0) - 1).clamp(0, 1 << 30)}')),
            const SizedBox(width: 6),
            Expanded(child: TextField(controller: fm.ctl('qty'), textAlign: TextAlign.center, keyboardType: TextInputType.number)),
            const SizedBox(width: 6),
            Btn('+', () => fm.set('qty', '${(int.tryParse(fm.s('qty')) ?? 0) + 1}')),
          ]),
        ),
      ),
      FChips(fm, 'condition', 'Tình trạng', [for (final c in conds) (c, c)], req: true),
      FText(fm, 'location', 'Vị trí lưu kho', req: true, ph: 'VD: Kho tầng trệt — Sleepbox Gò Vấp'),
      FText(fm, 'note', 'Ghi chú', lines: 2),
      if (k != null)
        Btn('Xóa khỏi kho', () async {
          if (!await confirmBox(ctx, title: 'Xóa vật tư?', msg: 'Xóa "${k['name']}" (${k['qty']}) khỏi danh sách tồn kho?', ok: 'Xác nhận xóa', danger: true)) return;
          (db['inventory'] as List).remove(k);
          if (ctx.mounted) Navigator.pop(ctx);
          commit();
          toast('Đã xóa khỏi kho');
        }, kind: BtnKind.danger, icon: 'trash', block: true),
    ],
    footer: (ctx, _) => [
      Btn('Hủy', () => Navigator.pop(ctx)),
      Btn.pri('Lưu', () {
        if (!fm.validate([('name', 'Nhập tên sản phẩm', null), ('qty', 'Số lượng là số nguyên ≥ 0', (v) => RegExp(r'^\d+$').hasMatch((v ?? '').toString().trim())), ('location', 'Nhập vị trí lưu kho', null)])) return;
        var x = k;
        final isNew = x == null;
        if (x == null) {
          x = {'id': uid('k')};
          (db['inventory'] as List).insert(0, x);
        }
        x.addAll({'name': fm.s('name'), 'qty': int.parse(fm.s('qty')), 'condition': fm.s('condition'), 'location': fm.s('location'), 'note': fm.s('note')});
        Navigator.pop(ctx);
        commit();
        toast(isNew ? 'Đã thêm vào kho' : 'Đã cập nhật');
      }),
    ],
  );
  fm.dispose();
}

/* ---------- chi tiết bảo trì ---------- */
class MaintDetailScreen extends StatefulWidget {
  const MaintDetailScreen(this.id, {super.key});
  final String id;
  @override
  State<MaintDetailScreen> createState() => _MaintDetailState();
}

class _MaintDetailState extends State<MaintDetailScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final m = maintById(widget.id);
    if (m == null) return const Scr(title: 'Chi tiết bảo trì', body: [Empty('wrench', 'Không tìm thấy')]);
    final t = m['tenantId'] != null ? tenant(m['tenantId']) : null;
    final ve = L('varExp').cast<J?>().firstWhere((e) => e!['maintId'] == m['id'], orElse: () => null);
    final hist = L('maint').where((x) => x['roomId'] == m['roomId'] && x['id'] != m['id']).toList()..sort((a, b) => (b['date'] as String).compareTo(a['date']));
    final eq = equipOf[m['category']] ?? 'Khác';
    final eqHist = L('maint').where((x) => x['propId'] == m['propId'] && x['category'] == m['category'] && x['id'] != m['id']).toList()..sort((a, b) => (b['date'] as String).compareTo(a['date']));
    final eqExp = L('varExp').where((e) => e['propId'] == m['propId'] && e['equip'] == eq && (e['roomId'] == null || e['roomId'] == m['roomId'])).toList()..sort((a, b) => (b['date'] as String).compareTo(a['date']));
    final imgs = (m['images'] as List?) ?? [];
    final res = m['resolution'];
    final code = room(m['roomId'])?['code'] ?? '';
    return Scr(
      title: 'Chi tiết bảo trì',
      sub: '${propName(m['propId'])} · $code',
      body: [
        CardBox(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Text(m['content'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))), mStatusBadge(m)]),
            const Gap(2),
            Text('${m['category'] ?? 'Khác'} · ${m['source'] == 'tenant' ? 'Khách gửi từ ứng dụng' : m['source'] == 'report' ? 'Từ báo cáo của khách' : 'Chủ nhà tạo'}', style: tS),
            if ((m['detail'] ?? '') != '') Padding(padding: const EdgeInsets.only(top: 10), child: Text(m['detail'], style: const TextStyle(fontSize: 13.5))),
            if (imgs.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: ThumbRow(imgs)),
            videoChip(context, m, owner: true),
          ]),
        ),
        const Gap(10),
        KVList([
          KVRow('Nhà', propName(m['propId'])),
          KVRow('Phòng', unitFull(m['roomId'], m['box'])),
          KVRow('Người báo', null, vw: t != null ? Lnk('${m['reporter']} ›', () => nav(context, TenantDetailScreen(t['id']))) : Text(m['reporter'] ?? '', style: const TextStyle(fontSize: 13.5))),
          KVRow('Ngày báo', fmtDate(m['date'])),
          KVRow('Ưu tiên', null,
              vw: m['status'] == 'done'
                  ? prioBadge(m['priority'])
                  : SizedBox(
                      width: 150,
                      child: MiniSelect(m['priority'], [for (final p in priorities) (p, prioLabel(p))], (v) {
                        m['priority'] = v;
                        (m['history'] as List).add({'time': nowStr(), 'text': 'Đổi mức ưu tiên: ${prioLabel(v)}'});
                        commit();
                        toast('Đã cập nhật ưu tiên');
                      }),
                    )),
          if ((m['note'] ?? '') != '') KVRow('Ghi chú', m['note']),
        ]),
        if (m['status'] == 'done' && res != null) ...[
          const Sec('Kết quả xử lý'),
          CardBox(
            pad: false,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              KVRow('Hoàn thành', fmtDate(res['date'])),
              KVRow('Cách xử lý', res['detail']),
              KVRow('Chi phí', toNum(res['expense']) > 0 ? money(res['expense']) : 'Không phát sinh'),
              if ((res['note'] ?? '') != '') KVRow('Ghi chú', res['note']),
              if (((res['images'] as List?) ?? const []).isNotEmpty) ...[
                Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 6), child: Text('Ảnh sau khi xử lý (${(res['images'] as List).length})', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: C.ink3))),
                Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 10), child: ThumbRow(res['images'])),
              ],
              if (ve != null) Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 12), child: Btn('Xem khoản chi lưu động', () => nav(context, VarEditScreen(id: ve['id'])), icon: 'wallet', sm: true)),
            ]),
          ),
        ],
        const Sec('Diễn biến'),
        Timeline([for (final h in (m['history'] as List).reversed) (h['time'] as String, h['text'] as String)]),
        Sec('Lịch sử ${m['category'] ?? 'thiết bị'} · ${propName(m['propId'])}'),
        if (eqHist.isEmpty) const CardBox(child: Text('Chưa có lần báo hỏng nào khác cho hạng mục này.', style: tS)) else ListBox([for (final x in eqHist) maintRow(context, x)]),
        if (eqExp.isNotEmpty) ...[
          Sec('Chi phí $eq đã chi (${eqExp.length})'),
          ListBox([for (final e in eqExp.take(10)) varRow(context, e)]),
        ],
        Sec('Lịch sử bảo trì $code'),
        if (hist.isEmpty) const CardBox(child: Text('Chưa có lần bảo trì nào khác cho phòng này.', style: tS)) else ListBox([for (final x in hist) maintRow(context, x)]),
      ],
      footer: m['status'] == 'done'
          ? null
          : ActionBar(children: [
              if (m['status'] == 'new') Btn('Bắt đầu xử lý', () => maintDoing(context, m)),
              Btn.pri('Đã xử lý', () => resolveSheet(context, m), icon: 'check'),
            ]),
    );
  }
}

Future<void> maintDoing(BuildContext context, J m) async {
  final fm = FormCtl({'note': ''});
  await openSheet(
    context,
    title: 'Bắt đầu xử lý',
    body: (ctx, _) => [
      Note('${m['content']} · ${placeLabel(m['roomId'], m['box'])}'),
      FText(fm, 'note', 'Phản hồi cho khách (không bắt buộc)', lines: 3, ph: 'VD: Thợ sẽ qua lúc 9h sáng mai'),
      if (m['tenantId'] != null) const Text('Khách sẽ thấy trạng thái “Đang xử lý” và nội dung phản hồi.', style: tS),
    ],
    footer: (ctx, _) => [
      Btn('Hủy', () => Navigator.pop(ctx)),
      Btn.pri('Xác nhận', () {
        setMaintDoing(m, fm.s('note'));
        Navigator.pop(ctx);
        commit();
        toast('Đã chuyển sang Đang xử lý');
      }),
    ],
  );
  fm.dispose();
}

Future<void> resolveSheet(BuildContext context, J m) async {
  final fm = FormCtl({'detail': '', 'date': today(), 'expense': '', 'type': 'Bảo trì', 'equip': equipOf[m['category']] ?? 'Khác', 'note': '', 'resImgs': <dynamic>[]});
  await openSheet(
    context,
    title: 'Hoàn tất bảo trì',
    body: (ctx, setS) => [
      Note('', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(m['content'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
        Text('${placeLabel(m['roomId'], m['box'])} · báo ${fmtDate(m['date'])}', style: const TextStyle(fontSize: 12.5, color: C.ink2)),
      ])),
      FText(fm, 'detail', 'Nội dung xử lý', req: true, lines: 3, ph: 'VD: Vệ sinh máy lạnh, thông ống thoát nước'),
      FDate(fm, 'date', 'Ngày hoàn thành', req: true),
      FText(fm, 'expense', 'Chi phí (nếu có)', money: true, hint: 'Nếu nhập, hệ thống tự tạo khoản chi phí lưu động và cập nhật báo cáo.', onChanged: (_) => setS(() {})),
      if (fm.m('expense') > 0)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: FSelect(fm, 'type', 'Loại chi phí', [for (final t in varTypes) (t, t)])),
          const SizedBox(width: 8),
          Expanded(child: FSelect(fm, 'equip', 'Thiết bị', [for (final t in equips) (t, t)])),
        ]),
      FText(fm, 'note', 'Ghi chú', lines: 2, ph: 'VD: Thợ Minh Phát, bảo hành 3 tháng'),
      Field(
        label: 'Ảnh sau khi xử lý (không bắt buộc)',
        hint: (fm.f['resImgs'] as List).isNotEmpty ? '${(fm.f['resImgs'] as List).length} ảnh đã chọn · chạm ảnh để xem, nút × để xóa' : 'Có thể chọn nhiều ảnh cùng lúc',
        child: ThumbRow(
          fm.f['resImgs'],
          onAdd: () async {
            final got = await pickImages(ctx);
            if (got.isNotEmpty) setS(() => (fm.f['resImgs'] as List).addAll(got));
          },
          onRemove: (i) => setS(() => (fm.f['resImgs'] as List).removeAt(i)),
        ),
      ),
    ],
    footer: (ctx, _) => [
      Btn('Hủy', () => Navigator.pop(ctx)),
      Btn.pri('Xác nhận đã xử lý', () {
        if (!fm.validate([('detail', 'Nhập nội dung xử lý', null), ('date', 'Chọn ngày hoàn thành (không sau hôm nay)', (v) => v != null && v.toString().isNotEmpty && sLe(v, today()))])) return;
        final ex = fm.m('expense');
        resolveMaint(m, {'detail': fm.s('detail'), 'date': fm.s('date'), 'expense': ex, 'note': fm.s('note'), 'type': fm.s('type'), 'equip': fm.s('equip'), 'images': List.of(fm.f['resImgs'])});
        Navigator.pop(ctx);
        commit();
        toast(ex > 0 ? 'Đã xử lý · ghi chi phí ${money(ex)}' : 'Đã chuyển sang Đã xử lý');
      }),
    ],
  );
  fm.dispose();
}

class MaintFormScreen extends StatefulWidget {
  const MaintFormScreen({super.key});
  @override
  State<MaintFormScreen> createState() => _MaintFormState();
}

class _MaintFormState extends State<MaintFormScreen> with Watch {
  final fm = FormCtl({'propId': firstPropId(), 'roomId': '', 'category': 'Khác', 'content': '', 'reporter': '${db['owner']['name']} (chủ nhà)', 'priority': 'Bình thường', 'date': today(), 'note': '', 'images': <dynamic>[]});

  @override
  void dispose() {
    fm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: fm,
        builder: (_, _) => Scr(
          title: 'Thêm yêu cầu bảo trì',
          body: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: FSelect(fm, 'propId', 'Nhà', propOpts(), req: true, onChanged: (_) => fm.f['roomId'] = '')),
              const SizedBox(width: 8),
              Expanded(child: FSelect(fm, 'roomId', 'Phòng', roomOpts(fm.f['propId']), req: true, ph: 'Chọn phòng')),
            ]),
            FSelect(fm, 'category', 'Hạng mục', [for (final c in reqCats) (c, c)]),
            FText(fm, 'content', 'Nội dung', req: true, ph: 'VD: Bóng đèn hành lang bị cháy'),
            FText(fm, 'reporter', 'Người báo', req: true),
            FChips(fm, 'priority', 'Mức ưu tiên', [for (final p in priorities) (p, prioLabel(p))], req: true),
            FDate(fm, 'date', 'Ngày báo', req: true),
            FText(fm, 'note', 'Ghi chú / mô tả', lines: 3, ph: 'Mô tả chi tiết tình trạng'),
            Field(
              label: 'Hình ảnh',
              child: ThumbRow(
                fm.f['images'],
                onAdd: () async {
                  final got = await pickImages(context);
                  if (got.isNotEmpty) fm.set('images', [...fm.f['images'], ...got]);
                },
                onRemove: (i) => fm.set('images', [...fm.f['images']]..removeAt(i)),
              ),
            ),
          ],
          footer: ActionBar(children: [
            Btn('Hủy', () => Navigator.pop(context)),
            Btn.pri('Tạo yêu cầu', () {
              if (!fm.validate([('roomId', 'Chọn phòng', null), ('content', 'Nhập nội dung', null), ('reporter', 'Nhập tên người báo', null), ('date', 'Chọn ngày báo', null)])) return;
              addMaint({'propId': fm.s('propId'), 'roomId': fm.s('roomId'), 'category': fm.s('category'), 'content': fm.s('content'), 'detail': fm.s('note'), 'reporter': fm.s('reporter'), 'priority': fm.s('priority'), 'date': fm.s('date'), 'source': 'owner', 'images': fm.f['images'], 'tenantId': null});
              Navigator.pop(context);
              commit();
              toast('Đã thêm vào danh sách chưa xử lý');
            }),
          ]),
        ),
      );
}
