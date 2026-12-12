// Chủ nhà · Bảo trì định kỳ – chuyển từ 14_pm.js (ChanHome v7).
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../ui/widgets.dart';
import 'owner_expenses.dart';

const pmRemindDays = 30;

String dAddDays(String d, int n) => dstr(parseD(d).add(Duration(days: n)));
String pmNextFrom(Map pm, String base) => pm['unit'] == 'day' ? dAddDays(base, toNum(pm['cycle']).toInt()) : addMonths(base, toNum(pm['cycle']).toInt());
String pmCycleLabel(Map pm) => pm['mode'] == 'cycle' ? 'Mỗi ${pm['cycle']}${pm['unit'] == 'day' ? ' ngày' : ' tháng'}' : 'Theo ngày cụ thể';
String pmRoomCode(Map pm) => pm['roomId'] != null ? (room(pm['roomId'])?['code'] ?? '') : 'Khu vực chung';
String pmPlace(Map pm) => '${propName(pm['propId'])} · ${pmRoomCode(pm)}';
int? pmDaysLeft(Map pm) => (pm['nextDate'] ?? '') != '' ? daysBetween(today(), pm['nextDate']) : null;

List<J> pmList0() => ((db['pm'] as List?) ?? const []).cast<J>();
J? pmById(dynamic id) => pmList0().cast<J?>().firstWhere((x) => x!['id'] == id, orElse: () => null);

Widget pmStatus(Map pm) {
  final d = pmDaysLeft(pm);
  if (d == null) return const Bdg('Chưa đặt lịch');
  if (d < 0) return Bdg('Quá hạn ${-d} ngày', 'red');
  if (d == 0) return const Bdg('Đến hạn hôm nay', 'red');
  if (d <= pmRemindDays) return Bdg('Còn $d ngày', 'amber');
  return Bdg('Còn $d ngày');
}

List<J> pmDue() => pmList0().where((pm) => pm['active'] != false && (pm['nextDate'] ?? '') != '' && pmDaysLeft(pm)! <= pmRemindDays && (pm['roomId'] == null || room(pm['roomId']) != null)).toList()
  ..sort((a, b) => (a['nextDate'] as String).compareTo(b['nextDate']));

List<J> pmHistory(J pm) {
  final own = [for (final h in (pm['history'] as List?) ?? const []) <String, dynamic>{'src': 'pm', ...h}];
  final linked = {for (final h in own) if (h['expId'] != null) h['expId']};
  final ex = L('varExp')
      .where((e) => e['propId'] == pm['propId'] && e['roomId'] == pm['roomId'] && e['equip'] == pm['equip'] && !linked.contains(e['id']))
      .map((e) => <String, dynamic>{'src': 'exp', 'date': e['date'], 'note': '${e['type']}${(e['note'] ?? '') != '' ? ' — ${e['note']}' : ''}', 'cost': e['amount'], 'expId': e['id']});
  return [...own, ...ex]..sort((a, b) => '${b['date']}'.compareTo('${a['date']}'));
}

Widget pmRow(BuildContext context, J pm) => RowItem(
      title: '${pm['equip']} — ${pmRoomCode(pm)}',
      subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${propName(pm['propId'])} · ${pmCycleLabel(pm)}${(pm['nextDate'] ?? '') != '' ? ' · hạn ${fmtDate(pm['nextDate'])}' : ''}', style: tS),
        if ((pm['note'] ?? '') != '') Text(pm['note'], style: tS, maxLines: 1, overflow: TextOverflow.ellipsis),
      ]),
      trailing: pmStatus(pm),
      onTap: () => nav(context, PmScreen(pm['id'])),
    );

/// Nhắc một lần cho mỗi hạn.
bool pmTick() {
  var ch = false;
  for (final pm in pmDue()) {
    if (pm['remindedFor'] != pm['nextDate']) {
      pm['remindedFor'] = pm['nextDate'];
      ch = true;
      final dl = pmDaysLeft(pm)!;
      notify('reminder', 'Sắp đến hạn bảo trì', '${pm['equip']} — ${pmPlace(pm)}${dl < 0 ? ' đã quá hạn ${-dl} ngày.' : ' đến hạn ${fmtDate(pm['nextDate'])} (còn $dl ngày).'}', {'kind': 'pm'}, pm['propId']);
    }
  }
  return ch;
}

void seedPM() {
  if (db['pm'] != null) return;
  final list = <dynamic>[];
  db['pm'] = list;
  final t0 = today();
  void add(Map<String, dynamic> o, int lastAgo) {
    final pm = <String, dynamic>{'id': uid('pm'), 'mode': 'cycle', 'unit': 'month', 'note': '', 'active': true, 'history': <dynamic>[], 'createdAt': '${t0}T08:00', ...o};
    if (pm['mode'] == 'cycle') {
      final last = dAddDays(t0, -lastAgo);
      pm['lastDate'] = last;
      (pm['history'] as List).addAll([
        {'date': addMonths(last, -toNum(pm['cycle']).toInt()), 'note': 'Bảo trì định kỳ', 'cost': 0},
        {'date': last, 'note': 'Bảo trì định kỳ', 'cost': 0},
      ]);
      pm['nextDate'] = pmNextFrom(pm, last);
    }
    list.add(pm);
  }

  final r1 = roomsOf('p1'), r2 = roomsOf('p2'), r3 = roomsOf('p3');
  const a1 = [70, 80, 40, 20];
  for (var i = 0; i < r1.length && i < 4; i++) {
    add({'propId': 'p1', 'roomId': r1[i]['id'], 'equip': 'Máy lạnh', 'cycle': 3, 'note': 'Vệ sinh lưới lọc, dàn lạnh, kiểm tra gas'}, a1[i]);
  }
  add({'propId': 'p1', 'roomId': null, 'equip': 'Máy lọc nước', 'cycle': 6, 'note': 'Thay lõi lọc 1-2-3'}, 170);
  add({'propId': 'p2', 'roomId': null, 'equip': 'Máy bơm nước', 'cycle': 12, 'note': 'Kiểm tra phớt, rơ-le áp'}, 350);
  const a2 = [100, 30];
  for (var i = 0; i < r2.length && i < 2; i++) {
    add({'propId': 'p2', 'roomId': r2[i]['id'], 'equip': 'Máy lạnh', 'cycle': 4, 'note': ''}, a2[i]);
  }
  add({'propId': 'p3', 'roomId': null, 'equip': 'Router Wi-Fi', 'cycle': 6, 'note': 'Cập nhật firmware, đổi mật khẩu'}, 60);
  add({'propId': 'p3', 'roomId': null, 'equip': 'Xác nhận tạm trú', 'mode': 'date', 'cycle': null, 'nextDate': dAddDays(t0, 12), 'note': 'Gia hạn tạm trú tại công an phường'}, 0);
  if (r3.isNotEmpty) add({'propId': 'p3', 'roomId': r3[0]['id'], 'equip': 'Máy lạnh', 'cycle': 3, 'note': ''}, 95);
}

/// Danh sách lịch (tab Bảo trì › Định kỳ).
class PmListPane extends StatefulWidget {
  const PmListPane({super.key});
  @override
  State<PmListPane> createState() => _PmListPaneState();
}

class _PmListPaneState extends State<PmListPane> with Watch {
  String pprop = 'all', proom = 'all', pequip = 'all', q = '';
  @override
  Widget build(BuildContext context) {
    final roomChoices = <Opt>[('all', 'Tất cả phòng'), ('common', 'Khu vực chung'), ...roomOpts(pprop)];
    final list = pmList0().where((pm) {
      return pm['active'] != false &&
          pidMatch(pprop, pm['propId']) &&
          (proom == 'all' || (proom == 'common' ? pm['roomId'] == null : pm['roomId'] == proom)) &&
          (pequip == 'all' || pm['equip'] == pequip) &&
          matchQ(q, [pm['equip'], pm['note'], pmRoomCode(pm)]);
    }).toList()
      ..sort((a, b) => '${a['nextDate'] ?? '9999'}'.compareTo('${b['nextDate'] ?? '9999'}'));
    final due = list.where((pm) => (pm['nextDate'] ?? '') != '' && pmDaysLeft(pm)! <= pmRemindDays).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: MiniSelect(pprop, propOpts(true), (v) => setState(() {
              pprop = v;
              proom = 'all';
            }))),
        const SizedBox(width: 8),
        Expanded(child: MiniSelect(proom, roomChoices, (v) => setState(() => proom = v))),
      ]),
      const Gap(8),
      MiniSelect(pequip, [('all', 'Tất cả hạng mục'), for (final e in equips) (e, e)], (v) => setState(() => pequip = v)),
      const Gap(10),
      SearchBox(q, (v) => setState(() => q = v), ph: 'Tìm hạng mục, ghi chú'),
      PillSum([('${list.length} hạng mục định kỳ', due > 0 ? '$due sắp đến hạn' : 'Chưa có mục sắp đến hạn', due > 0 ? C.amber : null)]),
      if (list.isEmpty) const Empty('calendar', 'Chưa có hạng mục bảo trì định kỳ', 'Bấm "Thêm lịch" để cài đặt.') else ListBox([for (final pm in list) pmRow(context, pm)]),
      const Gap(8),
      const Text('Khi còn $pmRemindDays ngày đến hạn, hạng mục tự động xuất hiện trong Tổng quan › Việc cần xử lý › Bảo trì.', style: tS),
    ]);
  }
}

class PmScreen extends StatefulWidget {
  const PmScreen(this.id, {super.key});
  final String id;
  @override
  State<PmScreen> createState() => _PmScreenState();
}

class _PmScreenState extends State<PmScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final pm = pmById(widget.id);
    if (pm == null) return const Scr(title: 'Bảo trì định kỳ', body: [Empty('wrench', 'Hạng mục không còn tồn tại')]);
    final hist = pmHistory(pm);
    return Scr(
      title: pm['equip'],
      sub: pmPlace(pm),
      body: [
        CardBox(
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Lần bảo trì tới', style: tS),
                Text((pm['nextDate'] ?? '') != '' ? fmtDate(pm['nextDate']) : 'Chưa đặt', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ]),
            ),
            pmStatus(pm),
          ]),
        ),
        const Gap(10),
        KVList([
          KVRow('Hạng mục', pm['equip']),
          KVRow('Vị trí', pmPlace(pm)),
          KVRow('Lịch', pmCycleLabel(pm)),
          KVRow('Lần gần nhất', (pm['lastDate'] ?? '') != '' ? fmtDate(pm['lastDate']) : '—'),
          if ((pm['note'] ?? '') != '') KVRow('Chú thích', pm['note']),
        ]),
        if (pm['mode'] == 'cycle')
          Padding(padding: const EdgeInsets.only(top: 8), child: Text('Lịch tự tính lại theo ngày bảo trì thực tế: xử lý sớm hay trễ thì lần tới vẫn cách đúng ${pmCycleLabel(pm).toLowerCase()}.', style: tS)),
        Sec('Lịch sử bảo trì thiết bị · ${hist.length}'),
        if (hist.isEmpty)
          const Empty('wrench', 'Chưa có lịch sử', 'Khi đánh dấu đã bảo trì, lịch sử sẽ hiện ở đây.')
        else
          ListBox([
            for (final h in hist)
              RowItem(
                title: fmtDate(h['date']),
                sub: '${(h['note'] ?? '') != '' ? h['note'] : 'Đã bảo trì'}${h['src'] == 'exp' ? ' · từ chi phí lưu động' : ''}',
                wrap: true,
                trailing: toNum(h['cost']) > 0 ? Amt(toNum(h['cost'])) : null,
                onTap: h['expId'] != null ? () => nav(context, VarEditScreen(id: h['expId'])) : null,
              ),
          ]),
        const Gap(12),
        BtnRow([
          Btn('Sửa lịch', () => nav(context, PmFormScreen(id: pm['id']))),
          Btn('Xóa', () async {
            if (!await confirmBox(context, title: 'Xóa lịch bảo trì?', msg: 'Hạng mục sẽ không còn được nhắc. Lịch sử chi phí đã ghi vẫn giữ nguyên.', ok: 'Xóa', danger: true)) return;
            (db['pm'] as List).remove(pm);
            if (context.mounted) Navigator.pop(context);
            commit();
            toast('Đã xóa lịch bảo trì');
          }, kind: BtnKind.danger),
        ]),
      ],
      footer: ActionBar(children: [Btn.pri('Đánh dấu đã bảo trì', () => pmDoneSheet(context, pm), block: true)]),
    );
  }
}

class PmFormScreen extends StatefulWidget {
  const PmFormScreen({super.key, this.id, this.propId});
  final String? id, propId;
  @override
  State<PmFormScreen> createState() => _PmFormState();
}

class _PmFormState extends State<PmFormScreen> {
  late final J? pm = widget.id != null ? pmById(widget.id) : null;
  late final FormCtl fm = FormCtl(pm != null
      ? {'propId': pm!['propId'], 'roomId': pm!['roomId'] ?? '', 'equip': pm!['equip'], 'mode': pm!['mode'], 'cycle': '${pm!['cycle'] ?? 3}', 'unit': pm!['unit'] ?? 'month', 'lastDate': pm!['lastDate'] ?? '', 'nextDate': pm!['nextDate'] ?? '', 'note': pm!['note'] ?? ''}
      : {'propId': widget.propId != null && widget.propId != 'all' ? widget.propId : firstPropId(), 'roomId': '', 'equip': 'Máy lạnh', 'mode': 'cycle', 'cycle': '3', 'unit': 'month', 'lastDate': today(), 'nextDate': '', 'note': ''});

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
          final roomChoices = <Opt>[('', 'Khu vực chung'), if (pm == null) ('*', 'Tất cả phòng của nhà này'), ...roomOpts(f['propId'])];
          final cyc = int.tryParse(fm.s('cycle')) ?? 0;
          return Scr(
            title: pm != null ? 'Sửa lịch bảo trì' : 'Thêm lịch bảo trì định kỳ',
            body: [
              FSelect(fm, 'equip', 'Thiết bị / hạng mục', [for (final e in equips) (e, e)], req: true),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: FSelect(fm, 'propId', 'Nhà', propOpts(), req: true, onChanged: (_) => fm.f['roomId'] = '')),
                const SizedBox(width: 8),
                Expanded(child: FSelect(fm, 'roomId', 'Phòng', roomChoices)),
              ]),
              FChips(fm, 'mode', 'Kiểu lịch bảo trì', const [('cycle', 'Chu kỳ cố định'), ('date', 'Ngày cụ thể')], req: true),
              if (f['mode'] == 'cycle') ...[
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: FText(fm, 'cycle', 'Chu kỳ', number: true, req: true, ph: 'VD: 3', onChanged: (_) => fm.refresh())),
                  const SizedBox(width: 8),
                  Expanded(child: FSelect(fm, 'unit', 'Đơn vị', const [('month', 'Tháng'), ('day', 'Ngày')])),
                ]),
                Wrap(spacing: 6, children: [
                  for (final c in const ['1', '3', '6', '12'])
                    ChipX('$c tháng', fm.s('cycle') == c && f['unit'] == 'month', () {
                      fm.set('cycle', c);
                      fm.set('unit', 'month');
                    }),
                ]),
                const Gap(10),
                FDate(fm, 'lastDate', 'Lần bảo trì gần nhất', req: true),
                if (cyc > 0 && fm.s('lastDate').isNotEmpty)
                  Note('Lần bảo trì tới: ${fmtDate(pmNextFrom({'cycle': cyc, 'unit': f['unit']}, fm.s('lastDate')))}. Nhắc trong Việc cần xử lý từ $pmRemindDays ngày trước hạn.'),
              ] else
                FDate(fm, 'nextDate', 'Ngày bảo trì', req: true),
              FText(fm, 'note', 'Chú thích', lines: 3, ph: 'VD: Vệ sinh lưới lọc, kiểm tra gas; gọi thợ Hùng 0903…'),
            ],
            footer: ActionBar(children: [Btn('Hủy', () => Navigator.pop(context)), Btn.pri('Lưu lịch', _save)]),
          );
        },
      );

  void _save() {
    final f = fm.f;
    final rules = <(String, String, bool Function(dynamic)?)>[('equip', 'Chọn hạng mục', null), ('propId', 'Chọn nhà', null)];
    if (f['mode'] == 'cycle') {
      rules.add(('cycle', 'Chu kỳ phải là số lớn hơn 0', (v) => (int.tryParse('$v'.trim()) ?? 0) > 0));
      rules.add(('lastDate', 'Chọn ngày (không sau hôm nay)', (v) => '$v'.isNotEmpty && v != null && sLe(v, today())));
    } else {
      rules.add(('nextDate', 'Chọn ngày bảo trì', null));
    }
    if (!fm.validate(rules)) return;
    final base = <String, dynamic>{
      'propId': f['propId'], 'equip': f['equip'], 'mode': f['mode'], 'cycle': f['mode'] == 'cycle' ? int.parse(fm.s('cycle')) : null,
      'unit': f['unit'] ?? 'month', 'note': fm.s('note'), 'active': true,
    };
    if (f['mode'] == 'cycle') {
      base['lastDate'] = fm.s('lastDate');
      base['nextDate'] = pmNextFrom(base, fm.s('lastDate'));
    } else {
      base['nextDate'] = fm.s('nextDate');
    }
    if (pm != null) {
      final reminded = pm!['nextDate'] == base['nextDate'] ? pm!['remindedFor'] : null;
      pm!.addAll({...base, 'roomId': fm.s('roomId').isEmpty ? null : fm.s('roomId'), 'remindedFor': reminded});
      Navigator.pop(context);
      commit();
      toast('Đã lưu lịch bảo trì');
      return;
    }
    db['pm'] ??= <dynamic>[];
    final rooms = fm.s('roomId') == '*' ? [for (final r in roomsOf(f['propId'])) r['id']] : [fm.s('roomId').isEmpty ? null : fm.s('roomId')];
    for (final rid in rooms) {
      (db['pm'] as List).add({
        'id': uid('pm'), 'roomId': rid, 'createdAt': nowStr(), ...base,
        'history': f['mode'] == 'cycle' ? [{'date': fm.s('lastDate'), 'note': 'Lần bảo trì gần nhất (khi cài đặt lịch)'}] : <dynamic>[],
      });
    }
    notify('maint', 'Bảo trì định kỳ', 'Đã cài lịch ${fm.s('equip').toLowerCase()} — ${propName(f['propId'])}${rooms.length > 1 ? ' (${rooms.length} phòng)' : rooms.first != null ? ' ${room(rooms.first)!['code']}' : ' khu vực chung'}, ${pmCycleLabel(base).toLowerCase()}.', {'kind': 'pm'}, f['propId']);
    Navigator.pop(context);
    commit();
    toast(rooms.length > 1 ? 'Đã tạo lịch cho ${rooms.length} phòng' : 'Đã thêm lịch bảo trì');
  }
}

Future<void> pmDoneSheet(BuildContext context, J pm) async {
  final fm = FormCtl({'date': today(), 'note': '', 'cost': '', 'next': ''});
  await openSheet(
    context,
    title: 'Đã bảo trì · ${pm['equip']}',
    body: (ctx, setS) {
      final d = fm.s('date');
      final nx = pm['mode'] == 'cycle' && d.isNotEmpty ? pmNextFrom(pm, d) : null;
      final early = pm['mode'] == 'cycle' && (pm['nextDate'] ?? '') != '' && d.isNotEmpty && sLt(d, pm['nextDate']);
      return [
        FDate(fm, 'date', 'Ngày bảo trì thực tế', req: true, onChanged: (_) => setS(() {})),
        FText(fm, 'note', 'Nội dung đã làm', lines: 2, ph: 'VD: Vệ sinh, bơm thêm gas'),
        FText(fm, 'cost', 'Chi phí (không bắt buộc — tự ghi vào chi phí lưu động)', money: true),
        if (pm['mode'] == 'cycle')
          Note('Lần tới tự tính lại: ${nx != null ? fmtDate(nx) : '—'}${early ? ' (bảo trì sớm hơn hạn ${fmtDate(pm['nextDate'])}, chu kỳ được tính lại từ ngày thực tế)' : ''}.')
        else
          FDate(fm, 'next', 'Ngày bảo trì lần tới (để trống nếu chưa có)'),
      ];
    },
    footer: (ctx, _) => [
      Btn('Hủy', () => Navigator.pop(ctx)),
      Btn.pri('Lưu', () {
        if (!fm.validate([('date', 'Chọn ngày (không sau hôm nay)', (v) => v != null && '$v'.isNotEmpty && sLe(v, today()))])) return;
        final cost = fm.m('cost');
        String? expId;
        if (cost > 0) {
          final e = {'id': uid('v'), 'propId': pm['propId'], 'roomId': pm['roomId'], 'date': fm.s('date'), 'type': 'Bảo trì', 'equip': pm['equip'], 'amount': cost, 'note': 'Bảo trì định kỳ${fm.s('note').isNotEmpty ? ' — ${fm.s('note')}' : ''}', 'receipt': null, 'maintId': null, 'pmId': pm['id']};
          (db['varExp'] as List).insert(0, e);
          expId = e['id'] as String;
        }
        ((pm['history'] ??= <dynamic>[]) as List).add({'date': fm.s('date'), 'note': fm.s('note').isEmpty ? 'Đã bảo trì định kỳ' : fm.s('note'), 'cost': cost, 'expId': expId});
        final prevDue = pm['nextDate'];
        pm['lastDate'] = fm.s('date');
        pm['nextDate'] = pm['mode'] == 'cycle' ? pmNextFrom(pm, fm.s('date')) : (fm.s('next').isEmpty ? null : fm.s('next'));
        pm['remindedFor'] = null;
        notify('maint', 'Bảo trì định kỳ', 'Đã bảo trì ${(pm['equip'] as String).toLowerCase()} — ${pmPlace(pm)}${pm['nextDate'] != null ? '. Lần tới: ${fmtDate(pm['nextDate'])}' : ''}.', {'kind': 'pm'}, pm['propId']);
        Navigator.pop(ctx);
        commit();
        toast(pm['mode'] == 'cycle' && prevDue != null && sLt(fm.s('date'), prevDue) ? 'Đã tính lại chu kỳ: lần tới ${fmtDate(pm['nextDate'])}' : 'Đã ghi nhận bảo trì');
      }),
    ],
  );
  fm.dispose();
}
