// Chủ nhà · Quản lý nhà & phòng – chuyển từ 12_properties.js (ChanHome v7).
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/util.dart';
import '../data/fees.dart';
import '../data/store.dart';
import '../ui/widgets.dart';

/// Hàng bật/tắt (swRow).
Widget swRow(String title, String? sub, bool on, ValueChanged<bool> onChanged) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: tT), if (sub != null) Text(sub, style: tS)])),
        Toggle(on, onChanged),
      ]),
    );

int _i(dynamic v) => int.tryParse('${v ?? ''}'.trim()) ?? 0;

class PropFormScreen extends StatefulWidget {
  const PropFormScreen({super.key, this.id});
  final String? id;
  @override
  State<PropFormScreen> createState() => _PropFormState();
}

class _PropFormState extends State<PropFormScreen> {
  late final J? pr = widget.id != null ? prop(widget.id) : null;
  late final FormCtl fm = FormCtl(pr != null
      ? {'name': pr!['name'], 'short': pr!['short'], 'address': pr!['address'] ?? ''}
      : {'name': '', 'short': '', 'address': '', 'floors': '3', 'perFloor': '5', 'startFloor': '1', 'boxes': '6', 'gen': true, 'boxOn': false, 'anon': false});

  @override
  void dispose() {
    fm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: fm,
        builder: (_, _) {
          final f = fm.f;
          final preview = pr == null && f['gen'] == true ? genRooms(floors: _i(f['floors']), perFloor: _i(f['perFloor']), startFloor: _i(f['startFloor']), boxes: f['boxOn'] == true ? _i(f['boxes']) : 0) : <J>[];
          void upd(_) => fm.refresh();
          return Scr(
            title: pr != null ? 'Sửa thông tin nhà' : 'Thêm nhà mới',
            body: [
              const Sec('Thông tin nhà', first: true),
              FText(fm, 'name', 'Tên nhà', req: true, ph: 'VD: Trọ Tân Bình'),
              FText(fm, 'short', 'Mã viết tắt', req: true, ph: 'VD: TB', hint: '2–4 ký tự, dùng trong danh sách và nội dung chuyển khoản'),
              FText(fm, 'address', 'Địa chỉ', lines: 2, ph: 'Số nhà, đường, phường, quận'),
              if (pr == null) ...[
                const Sec('Tạo phòng ban đầu'),
                swRow('Tạo nhanh danh sách phòng', 'Sinh mã phòng theo tầng (P101, P102…). Thêm, sửa, xóa từng phòng sau.', f['gen'] == true, (v) => fm.set('gen', v)),
                if (f['gen'] == true) ...[
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: FText(fm, 'floors', 'Số tầng', number: true, onChanged: upd)),
                    const SizedBox(width: 6),
                    Expanded(child: FText(fm, 'perFloor', 'Phòng mỗi tầng', number: true, onChanged: upd)),
                    const SizedBox(width: 6),
                    Expanded(child: FText(fm, 'startFloor', 'Tầng bắt đầu', number: true, onChanged: upd)),
                  ]),
                  swRow('Tạo mã box cho mỗi phòng', 'Bật cho phòng ở ghép / sleepbox. Tắt thì là phòng trọ.', f['boxOn'] == true, (v) => fm.set('boxOn', v)),
                  if (f['boxOn'] == true) FText(fm, 'boxes', 'Số box mỗi phòng', number: true, onChanged: upd),
                  swRow('Nhắc nhở ẩn danh', 'Cho người ở chung phòng gửi nhắc nhở ẩn danh cho nhau', f['anon'] == true, (v) => fm.set('anon', v)),
                  Note('', child: Text.rich(TextSpan(style: const TextStyle(fontSize: 12.5, color: C.ink2), children: [
                    const TextSpan(text: 'Sẽ tạo '),
                    TextSpan(text: '${preview.length} phòng', style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (f['boxOn'] == true) TextSpan(text: ' · ${sumOf(preview, (r) => (r['boxes'] as List? ?? []).length)} box', style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (preview.isNotEmpty) TextSpan(text: ': ${preview.take(6).map((r) => r['code']).join(', ')}${preview.length > 6 ? ' …' : ''}'),
                  ]))),
                ],
              ],
            ],
            footer: ActionBar(children: [Btn('Hủy', () => Navigator.pop(context)), Btn.pri(pr != null ? 'Lưu thay đổi' : 'Tạo nhà', _save)]),
          );
        },
      );

  void _save() {
    final f = fm.f;
    fm.set('short', fm.s('short').toUpperCase());
    final rules = <(String, String, bool Function(dynamic)?)>[
      ('name', 'Nhập tên nhà', (v) => (v ?? '').toString().trim().length >= 2),
      ('name', 'Tên nhà đã tồn tại', (v) => !L('properties').any((x) => x != pr && normStr(x['name']) == normStr(v))),
      ('short', 'Mã gồm 2–4 ký tự', (v) => RegExp(r'^[A-Z0-9À-ỸĐ]{2,4}$', caseSensitive: false).hasMatch('$v')),
      ('short', 'Mã viết tắt đã dùng', (v) => !L('properties').any((x) => x != pr && x['short'] == v)),
    ];
    if (pr == null && f['gen'] == true) {
      rules.addAll([
        ('floors', 'Từ 1 đến 30 tầng', (v) => _i(v) >= 1 && _i(v) <= 30),
        ('perFloor', 'Từ 1 đến 50 phòng', (v) => _i(v) >= 1 && _i(v) <= 50),
        ('startFloor', 'Tầng bắt đầu từ 0', (v) => RegExp(r'^\d+$').hasMatch('$v'.trim())),
      ]);
      if (f['boxOn'] == true) rules.add(('boxes', 'Từ 1 đến 26 box', (v) => _i(v) >= 1 && _i(v) <= 26));
    }
    if (!fm.validate(rules)) return;
    if (pr != null) {
      pr!.addAll({'name': fm.s('name'), 'short': fm.s('short'), 'address': fm.s('address')});
      Navigator.pop(context);
      commit();
      toast('Đã lưu thông tin nhà');
      return;
    }
    final np = <String, dynamic>{'id': uid('p'), 'name': fm.s('name'), 'short': fm.s('short'), 'type': 'tro', 'address': fm.s('address'), 'anonEnabled': false, 'createdAt': nowStr()};
    (db['properties'] as List).add(np);
    var n = 0;
    if (f['gen'] == true) {
      for (final r in genRooms(floors: _i(f['floors']), perFloor: _i(f['perFloor']), startFloor: _i(f['startFloor']), boxes: f['boxOn'] == true ? _i(f['boxes']) : 0)) {
        (db['rooms'] as List).add({'id': '${np['id']}-${r['code']}', 'propId': np['id'], 'code': r['code'], 'price': 0, 'boxes': r['boxes'], 'floor': r['floor'], 'anon': f['anon'] == true});
        n++;
      }
    }
    propRecalcType(np);
    notify('tenant', 'Thêm nhà mới', 'Đã thêm ${np['name']}${n > 0 ? ' với $n phòng${f['boxOn'] == true ? ', ${propUnits(np['id'])} box' : ''}' : ''}.', {'kind': 'prop', 'id': np['id']}, np['id']);
    commit();
    toast('Đã thêm ${np['name']}');
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => PropDetailScreen(np['id'])));
  }
}

class PropDetailScreen extends StatefulWidget {
  const PropDetailScreen(this.id, {super.key});
  final String id;
  @override
  State<PropDetailScreen> createState() => _PropDetailState();
}

class _PropDetailState extends State<PropDetailScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final pr = prop(widget.id);
    if (pr == null) return const Scr(title: 'Nhà', body: [Empty('building', 'Nhà không còn tồn tại')]);
    final rs = roomsOf(pr['id']).toList()
      ..sort((a, b) {
        final c = toNum(a['floor']).compareTo(toNum(b['floor']));
        return c != 0 ? c : (a['code'] as String).compareTo(b['code']);
      });
    final u = propUnits(pr['id']), o = activeTenants().where((t) => t['propId'] == pr['id']).length;
    final sleep = pr['type'] == 'sleepbox';
    final byFloor = groupBy(rs, (r) => toNum(r['floor']).toInt());
    final floors = byFloor.keys.toList()..sort();
    return Scr(
      title: pr['name'],
      sub: propTypeLabel(pr['type']),
      actions: [TopBtn('edit', () => nav(context, PropFormScreen(id: pr['id'])), tip: 'Sửa thông tin nhà')],
      body: [
        Row(children: [
          Expanded(child: Stat(sleep ? 'Box' : 'Phòng', '$u')),
          const SizedBox(width: 8),
          Expanded(child: Stat('Đang thuê', '$o', color: C.green)),
          const SizedBox(width: 8),
          Expanded(child: Stat('Còn trống', '${u - o}')),
        ]),
        const Gap(10),
        CardBox(
          pad: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            KVRow('Địa chỉ', (pr['address'] ?? '') == '' ? '—' : pr['address']),
            KVRow('Mã viết tắt', pr['short']),
            KVRow('Phòng có box', '${rs.where((r) => (r['boxes'] as List?)?.isNotEmpty ?? false).length} / ${rs.length}'),
            KVRow('Nhắc nhở ẩn danh', '${rs.where(roomAnon).length} phòng bật'),
            const Padding(padding: EdgeInsets.fromLTRB(12, 0, 12, 10), child: Text('Phí điện, nước, Wi‑Fi… nhập riêng cho từng khách khi thêm khách.', style: tS)),
          ]),
        ),
        const Gap(10),
        BtnRow([
          Btn('Thêm phòng', () => roomSheet(context, pr), icon: 'plus'),
          Btn('Tạo nhiều phòng', () => bulkRoomSheet(context, pr), icon: 'plus'),
        ]),
        if (rs.isEmpty) const Empty('door', 'Chưa có phòng', 'Thêm phòng để bắt đầu nhận khách cho nhà này.'),
        for (final fl in floors) ...[
          Sec('Tầng $fl · ${byFloor[fl]!.length} phòng'),
          ListBox([
            for (final r in byFloor[fl]!)
              () {
                final ts = tenantsInRoom(r['id']);
                final boxes = (r['boxes'] as List?) ?? const [];
                final cap = boxes.isNotEmpty ? boxes.length : toNum(r['maxTenants'] ?? 1).toInt();
                return RowItem(
                  leading: CodeChip(r['code']),
                  title: ts.isNotEmpty ? ts.map((t) => '${(t['box'] ?? '') != '' ? '${t['box']} ' : ''}${t['name']}').join(', ') : 'Phòng trống',
                  sub: '${money(r['price'])}/${boxes.isNotEmpty ? 'box' : 'tháng'}${boxes.isNotEmpty ? ' · ${boxes.length} box: ${boxes.join(', ')}' : ''}',
                  trailing: ts.length >= cap ? const Bdg('Đủ người', 'green') : ts.isNotEmpty ? Bdg('${ts.length}/$cap', 'blue') : const Bdg('Trống'),
                  onTap: () => roomSheet(context, pr, r),
                );
              }(),
          ]),
        ],
        const Sec('Khác'),
        if (!propHasData(pr['id']))
          Btn('Xóa nhà', () async {
            if (!await confirmBox(context, title: 'Xóa nhà?', msg: 'Xóa ${pr['name']} cùng ${rs.length} phòng khỏi hệ thống? Thao tác này không thể hoàn tác.', ok: 'Xác nhận xóa', danger: true)) return;
            (db['rooms'] as List).removeWhere((r) => r['propId'] == pr['id']);
            (db['banks'] as List).removeWhere((b) => b['scope'] != 'all' && b['propId'] == pr['id']);
            (db['properties'] as List).remove(pr);
            if (context.mounted) Navigator.pop(context);
            commit();
            toast('Đã xóa nhà');
          }, kind: BtnKind.danger, icon: 'trash', block: true)
        else
          const Text('Nhà đã có khách, hóa đơn hoặc chi phí nên không thể xóa để giữ lịch sử dữ liệu.', style: tS),
      ],
    );
  }
}

List<String> _boxList(Map f) {
  if (f['boxOn'] != true) return [];
  if (f['boxMode'] == 'list') {
    return {for (final x in '${f['boxes'] ?? ''}'.split(RegExp(r'[,;\s]+'))) if (x.trim().isNotEmpty) x.trim().toUpperCase()}.toList();
  }
  return boxRange('${f['boxFrom'] ?? ''}', '${f['boxTo'] ?? ''}') ?? [];
}

Future<void> roomSheet(BuildContext context, J pr, [J? r]) async {
  final rs = roomsOf(pr['id']);
  final last = rs.isEmpty ? null : rs.last;
  final hasBox = r != null ? ((r['boxes'] as List?)?.isNotEmpty ?? false) : ((last?['boxes'] as List?)?.isNotEmpty ?? false);
  final fm = FormCtl(r != null
      ? {'code': r['code'], 'floor': '${r['floor'] ?? ''}', 'boxOn': hasBox, 'boxMode': hasBox ? 'list' : 'range', 'boxes': ((r['boxes'] as List?) ?? []).join(', '), 'boxFrom': '', 'boxTo': '', 'anon': roomAnon(r)}
      : {'code': '', 'floor': '${last?['floor'] ?? 1}', 'boxOn': hasBox, 'boxMode': 'range', 'boxes': '', 'boxFrom': '', 'boxTo': '', 'anon': hasBox});
  final occ = r != null ? tenantsInRoom(r['id']) : <J>[];
  await openSheet(
    context,
    title: r != null ? 'Phòng ${r['code']}' : 'Thêm phòng — ${pr['name']}',
    body: (ctx, setS) {
      final f = fm.f;
      if (f['boxOn'] == true && f['boxMode'] == 'range' && fm.s('boxFrom').isEmpty && fm.s('code').isNotEmpty) {
        final num = fm.s('code').replaceFirst(RegExp(r'^\D+'), '');
        if (num.isNotEmpty) {
          fm.f['boxFrom'] = '${num}A';
          fm.f['boxTo'] = '${num}F';
          fm.ctl('boxFrom').text = '${num}A';
          fm.ctl('boxTo').text = '${num}F';
        }
      }
      final list = _boxList(f);
      void upd(_) => setS(() {});
      return [
        if (occ.isNotEmpty) Note('Đang thuê: ${occ.map((t) => '${(t['box'] ?? '') != '' ? '${t['box']} · ' : ''}${t['name']}').join(', ')}'),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: FText(fm, 'code', 'Mã phòng', req: true, ph: 'VD: P301', onChanged: upd)),
          const SizedBox(width: 8),
          Expanded(child: FText(fm, 'floor', 'Tầng', number: true)),
        ]),
        swRow('Nhắc nhở ẩn danh', 'Người ở chung phòng gửi nhắc nhở ẩn danh cho nhau', f['anon'] == true, (v) => setS(() => f['anon'] = v)),
        ListenableBuilder(
          listenable: fm,
          builder: (_, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            swRow('Tạo mã box', f['boxOn'] == true ? 'Phòng ở ghép / sleepbox — mỗi box một khách' : 'Đang tắt: phòng trọ, một hợp đồng cho cả phòng', f['boxOn'] == true, (v) => setS(() => fm.set('boxOn', v))),
            if (fm.err['boxOn'] != null) Text(fm.err['boxOn']!, style: const TextStyle(fontSize: 12, color: C.red)),
          ]),
        ),
        if (f['boxOn'] == true) ...[
          Seg('${f['boxMode']}', const [('range', 'Tự tạo dãy'), ('list', 'Nhập mã box')], (v) => setS(() => f['boxMode'] = v)),
          if (f['boxMode'] == 'list')
            FText(fm, 'boxes', 'Danh sách box', req: true, ph: 'VD: 301A, 301B, 301C', hint: 'Phân cách bằng dấu phẩy.', onChanged: upd)
          else
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: FText(fm, 'boxFrom', 'Từ mã', req: true, ph: 'VD: 101A', onChanged: upd)),
              const SizedBox(width: 8),
              Expanded(child: FText(fm, 'boxTo', 'Đến mã', req: true, ph: 'VD: 101F', onChanged: upd)),
            ]),
          Note(list.isNotEmpty ? 'Sẽ có ${list.length} box: ${list.join(', ')}' : 'Nhập dãy hợp lệ, ví dụ 101A → 101F (6 box) hoặc B01 → B08.'),
        ],
        if (r != null)
          roomHasData(r['id'])
              ? const Text('Phòng đã có khách hoặc lịch sử nên không thể xóa.', style: tS)
              : Btn('Xóa phòng', () async {
                  if (!await confirmBox(ctx, title: 'Xóa phòng ${r['code']}?', msg: 'Phòng sẽ bị xóa khỏi nhà và không còn trong danh sách phòng trống.', ok: 'Xác nhận xóa', danger: true)) return;
                  (db['rooms'] as List).remove(r);
                  if (ctx.mounted) Navigator.pop(ctx);
                  commit();
                  toast('Đã xóa phòng');
                }, kind: BtnKind.danger, icon: 'trash', block: true),
      ];
    },
    footer: (ctx, _) => [
      Btn('Hủy', () => Navigator.pop(ctx)),
      Btn.pri(r != null ? 'Lưu' : 'Thêm phòng', () {
        final f = fm.f;
        fm.set('code', fm.s('code').toUpperCase());
        final boxes = _boxList(f);
        final rules = <(String, String, bool Function(dynamic)?)>[
          ('code', 'Mã phòng 1–10 ký tự', (v) => RegExp(r'^[A-Z0-9.\-]{1,10}$').hasMatch('$v')),
          ('code', 'Mã phòng đã có trong nhà này', (v) => !roomsOf(pr['id']).any((x) => x != r && x['code'] == v)),
          ('floor', 'Tầng là số', (v) => '$v'.trim().isEmpty || RegExp(r'^\d+$').hasMatch('$v'.trim())),
        ];
        if (f['boxOn'] == true) {
          final k = f['boxMode'] == 'list' ? 'boxes' : 'boxTo';
          rules.add((k, f['boxMode'] == 'list' ? 'Nhập ít nhất 1 box' : 'Dãy box không hợp lệ (VD: 101A → 101F)', (_) => boxes.isNotEmpty));
          rules.add((k, 'Mã box đã dùng ở phòng khác', (_) => !roomsOf(pr['id']).any((x) => x != r && ((x['boxes'] as List?) ?? []).any(boxes.contains))));
          if (occ.any((t) => (t['box'] ?? '') == '')) {
            rules.add(('boxOn', 'Phòng đang có khách thuê cả phòng, không thể chuyển sang box', (_) => false));
          } else if (r != null) {
            rules.add((k, 'Không thể bỏ box đang có khách: ${occ.where((t) => !boxes.contains(t['box'])).map((t) => t['box']).join(', ')}', (_) => occ.every((t) => boxes.contains(t['box']))));
          }
        } else if (occ.any((t) => (t['box'] ?? '') != '')) {
          rules.add(('boxOn', 'Phòng đang có khách theo box, không thể tắt box', (_) => false));
        }
        if (!fm.validate(rules)) return;
        final data = {'code': fm.s('code'), 'floor': fm.s('floor').isEmpty ? null : int.parse(fm.s('floor')), 'boxes': f['boxOn'] == true ? boxes : null, 'anon': f['anon'] == true};
        if (r != null) {
          r.addAll(data);
        } else {
          (db['rooms'] as List).add({'id': uid('${pr['id']}-r'), 'propId': pr['id'], 'price': 0, ...data});
        }
        propRecalcType(pr);
        Navigator.pop(ctx);
        commit();
        toast('${r != null ? 'Đã lưu phòng ' : 'Đã thêm phòng '}${data['code']}${f['boxOn'] == true ? ' · ${boxes.length} box' : ''}');
      }),
    ],
  );
  fm.dispose();
}

Future<void> bulkRoomSheet(BuildContext context, J pr) async {
  var maxFloor = 0;
  for (final r in roomsOf(pr['id'])) {
    if (toNum(r['floor']) > maxFloor) maxFloor = toNum(r['floor']).toInt();
  }
  final sleep = pr['type'] == 'sleepbox';
  final fm = FormCtl({'floors': '1', 'perFloor': '5', 'startFloor': '${maxFloor + 1}', 'boxes': '6', 'boxOn': sleep, 'anon': sleep});
  await openSheet(
    context,
    title: 'Tạo nhiều phòng — ${pr['name']}',
    body: (ctx, setS) {
      final f = fm.f;
      final list = genRooms(floors: _i(f['floors']), perFloor: _i(f['perFloor']), startFloor: _i(f['startFloor']), boxes: f['boxOn'] == true ? _i(f['boxes']) : 0);
      final dup = list.where((x) => roomsOf(pr['id']).any((r) => r['code'] == x['code'])).toList();
      final fresh = list.where((x) => !dup.contains(x)).toList();
      void upd(_) => setS(() {});
      return [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: FText(fm, 'floors', 'Số tầng', number: true, onChanged: upd)),
          const SizedBox(width: 6),
          Expanded(child: FText(fm, 'perFloor', 'Phòng mỗi tầng', number: true, onChanged: upd)),
          const SizedBox(width: 6),
          Expanded(child: FText(fm, 'startFloor', 'Tầng bắt đầu', number: true, onChanged: upd)),
        ]),
        swRow('Tạo mã box cho mỗi phòng', 'Tắt thì là phòng trọ', f['boxOn'] == true, (v) => setS(() => f['boxOn'] = v)),
        if (f['boxOn'] == true) FText(fm, 'boxes', 'Số box mỗi phòng', number: true, onChanged: upd),
        swRow('Nhắc nhở ẩn danh', 'Cho người ở chung phòng', f['anon'] == true, (v) => setS(() => f['anon'] = v)),
        Note('Sẽ tạo ${fresh.length} phòng${f['boxOn'] == true ? ' · ${sumOf(fresh, (r) => (r['boxes'] as List? ?? []).length)} box' : ''}${list.isNotEmpty ? ': ${list.take(6).map((r) => r['code']).join(', ')}${list.length > 6 ? ' …' : ''}' : ''}${dup.isNotEmpty ? '\nBỏ qua ${dup.length} mã đã tồn tại' : ''}'),
      ];
    },
    footer: (ctx, _) => [
      Btn('Hủy', () => Navigator.pop(ctx)),
      Btn.pri('Tạo phòng', () {
        final f = fm.f;
        final rules = <(String, String, bool Function(dynamic)?)>[
          ('floors', 'Từ 1 đến 30 tầng', (v) => _i(v) >= 1 && _i(v) <= 30),
          ('perFloor', 'Từ 1 đến 50 phòng', (v) => _i(v) >= 1 && _i(v) <= 50),
          ('startFloor', 'Tầng là số', (v) => RegExp(r'^\d+$').hasMatch('$v'.trim())),
        ];
        if (f['boxOn'] == true) rules.add(('boxes', 'Từ 1 đến 26 box', (v) => _i(v) >= 1 && _i(v) <= 26));
        if (!fm.validate(rules)) return;
        var n = 0;
        for (final x in genRooms(floors: _i(f['floors']), perFloor: _i(f['perFloor']), startFloor: _i(f['startFloor']), boxes: f['boxOn'] == true ? _i(f['boxes']) : 0)) {
          if (roomsOf(pr['id']).any((r) => r['code'] == x['code'])) continue;
          (db['rooms'] as List).add({'id': uid('${pr['id']}-r'), 'propId': pr['id'], 'code': x['code'], 'price': 0, 'boxes': x['boxes'], 'floor': x['floor'], 'anon': f['anon'] == true});
          n++;
        }
        propRecalcType(pr);
        Navigator.pop(ctx);
        commit();
        toast(n > 0 ? 'Đã tạo $n phòng' : 'Không có phòng mới (mã đã tồn tại)', n > 0 ? 'check' : 'info');
      }),
    ],
  );
  fm.dispose();
}
