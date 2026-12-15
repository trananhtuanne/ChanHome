// Chủ nhà · Khách thuê – chuyển từ 07_owner_tenants.js.
import 'dart:math' as math;

import 'package:excel/excel.dart' show Excel, TextCellValue, IntCellValue, DoubleCellValue;
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../ui/images.dart';
import '../ui/widgets.dart';
import 'auth.dart' show normPhone;
import 'chat.dart';
import 'owner_invoices.dart';
import 'owner_maint.dart';
import 'owner_overview.dart' show reissueCode;
import 'search.dart';
import 'storage.dart' show purgeTenantMedia;
import 'cccd_zip.dart';
import '../data/fees.dart';

bool isForeign(J? t) => t?['nationality'] == 'foreign';
String natLabel(J t) => isForeign(t) ? 'Nước ngoài${(t['country'] ?? '') != '' ? ' · ${t['country']}' : ''}' : 'Việt Nam';

List<Widget> tenantFlags(J t) {
  final out = <Widget>[];
  if (isForeign(t)) out.add(Bdg((t['country'] ?? '') != '' ? t['country'] : 'Nước ngoài'));
  if (t['status'] == 'draft') out.add(const Bdg('Bản nháp'));
  if (t['status'] == 'active') {
    if (L('invoices').any((x) => x['tenantId'] == t['id'] && isOverdue(x))) out.add(const Bdg('Nợ quá hạn', 'red'));
    final d = daysBetween(today(), contractEnd(t));
    if (d < 0) {
      out.add(const Bdg('Hết hạn HĐ', 'red'));
    } else if (d <= 30) {
      out.add(Bdg('HĐ còn $d ngày', 'amber'));
    }
    if ((t['moveOutDate'] ?? '') != '') {
      out.add(Bdg('Trả phòng ${fmtDate(t['moveOutDate']).substring(0, 5)}', 'red'));
    } else if (t['renewal']?['status'] == 'pending') {
      out.add(const Bdg('Chờ khách gia hạn', 'amber'));
    }
    if (t['account']?['resetReq'] != null) out.add(const Bdg('Xin cấp lại mã', 'red'));
  }
  return out;
}

String fmtPhone(String p) => p.replaceFirstMapped(RegExp(r'^(\d{4})(\d{3})(\d{3})$'), (m) => '${m[1]} ${m[2]} ${m[3]}');
String newInviteCode() => '${100000 + math.Random().nextInt(899999)}';

void copyText(String s, [String msg = 'Đã sao chép']) {
  Clipboard.setData(ClipboardData(text: s));
  toast(msg);
}

class TenantsScreen extends StatefulWidget {
  const TenantsScreen({super.key});
  @override
  State<TenantsScreen> createState() => _TenantsState();
}

class _TenantsState extends State<TenantsScreen> with Watch {
  String fprop = 'all', froom = 'all', st = 'active', sort = 'room', q = '', nat = 'all';

  List<J> filtered() {
    var list = L('tenants').where((t) => t['status'] != 'deleted' && pidMatch(fprop, t['propId']) && (froom == 'all' || t['roomId'] == froom) && (nat == 'all' || (t['nationality'] ?? 'vn') == nat)).toList();
    list = list.where((t) {
      switch (st) {
        case 'active':
          return t['status'] == 'active';
        case 'draft':
          return t['status'] == 'draft';
        case 'expiring':
          return t['status'] == 'active' && daysBetween(today(), contractEnd(t)) <= 30;
        case 'overdue':
          return t['status'] == 'active' && L('invoices').any((x) => x['tenantId'] == t['id'] && isOverdue(x));
      }
      return true;
    }).where((t) => matchQ(q, [t['name'], t['phone'], t['plate'], unitFull(t['roomId'], t['box']), t['cccd'], t['country'], t['email']])).toList();
    int cmp(J a, J b) {
      switch (sort) {
        case 'name':
          return ((a['name'] as String).split(' ').last + a['name']).compareTo((b['name'] as String).split(' ').last + b['name']);
        case 'priceA':
          return toNum(a['price']).compareTo(toNum(b['price']));
        case 'priceD':
          return toNum(b['price']).compareTo(toNum(a['price']));
        case 'moveIn':
          return (a['moveIn'] as String).compareTo(b['moveIn']);
      }
      return '${a['propId']}${unitFull(a['roomId'], a['box'])}'.compareTo('${b['propId']}${unitFull(b['roomId'], b['box'])}');
    }

    list.sort(cmp);
    return list;
  }

  Widget row(J t) {
    final flags = tenantFlags(t);
    return RowItem(
      leading: CodeBadge(t['roomId'], t['box']),
      title: t['name'],
      subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${fmtPhone(t['phone'])}${(t['plate'] ?? '') != '' ? ' · ${t['plate']}' : ''}${t['box'] != null ? ' · ${room(t['roomId'])?['code'] ?? ''}' : ''}', style: tS, maxLines: 1, overflow: TextOverflow.ellipsis),
        if (flags.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Wrap(spacing: 4, runSpacing: 4, children: flags)),
      ]),
      trailing: RCol(Text(moneyShort(t['price']), style: tAmt), const Text('/tháng', style: tS)),
      onTap: () => nav(context, t['status'] == 'draft' ? TenantFormScreen(id: t['id']) : TenantDetailScreen(t['id'])),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = filtered();
    final act = activeTenants().length;
    final body = <Widget>[
      Row(children: [
        Expanded(child: MiniSelect(fprop, propOpts(true), (v) => setState(() {
              fprop = v;
              froom = 'all';
            }))),
        const SizedBox(width: 8),
        Expanded(child: MiniSelect(froom, roomOpts(fprop, true), (v) => setState(() => froom = v))),
      ]),
      const Gap(8),
      MiniSelect(nat, const [('all', 'Quốc tịch: Tất cả'), ('vn', 'Quốc tịch: Việt Nam'), ('foreign', 'Quốc tịch: Nước ngoài')], (v) => setState(() => nat = v)),
      const Gap(10),
      SearchBox(q, (v) => setState(() => q = v), ph: 'Tìm tên, số điện thoại, biển số, phòng…'),
      ChipsBar(st, const [('active', 'Đang ở'), ('expiring', 'Sắp hết hạn'), ('overdue', 'Nợ quá hạn'), ('draft', 'Bản nháp'), ('all', 'Tất cả')], (v) => setState(() => st = v)),
      Row(children: [
        Expanded(child: Text('${list.length} khách', style: tS)),
        SizedBox(width: 180, child: MiniSelect(sort, const [('room', 'Sắp xếp: Phòng'), ('name', 'Sắp xếp: Tên'), ('priceD', 'Giá thuê cao → thấp'), ('priceA', 'Giá thuê thấp → cao'), ('moveIn', 'Ngày vào ở')], (v) => setState(() => sort = v))),
      ]),
      const Gap(8),
    ];
    if (list.isEmpty) {
      body.add(const Empty('users', 'Không có khách phù hợp', 'Thử đổi bộ lọc hoặc từ khóa tìm kiếm.'));
    } else if (sort == 'room' && fprop == 'all') {
      final g = groupBy(list, (t) => t['propId'] as String);
      for (final k in g.keys) {
        body.add(Sec('${propName(k)} · ${g[k]!.length}'));
        body.add(ListBox([for (final t in g[k]!) row(t)]));
      }
    } else {
      body.add(ListBox([for (final t in list) row(t)]));
    }
    body.add(const SizedBox(height: 70));
    return Stack(children: [
      Scr(
        title: 'Khách thuê',
        sub: '$act khách · ${propUnits('all') - act} trống',
        logo: true,
        gbar: const GlobalSearchBar(),
        actions: [
          TopBtn('download', () => exportTenants(context, list), tip: 'Xuất Excel'),
          Padding(padding: const EdgeInsets.only(left: 2), child: Btn('Tải CCCD (.zip)', () => cccdZipSheet(context), icon: 'qr', sm: true)),
        ],
        body: body,
      ),
      Positioned(
        right: 14,
        bottom: 14,
        child: FloatingActionButton.extended(
          backgroundColor: C.pri,
          foregroundColor: Colors.white,
          onPressed: () => nav(context, const TenantFormScreen()),
          icon: const Icon(Icons.add),
          label: const Text('Thêm khách', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
      ),
    ]);
  }
}

/// Xuất danh sách: xem trước bảng + sao chép dạng TSV để dán vào Excel.
const _xHead = ['Nhà', 'Phòng', 'Box', 'Họ tên', 'Số điện thoại', 'Gmail', 'Quốc tịch', 'CCCD / Hộ chiếu', 'Biển số xe', 'Số người ở', 'Giá thuê (đ)', 'Tiền cọc (đ)', 'Ngày vào ở', 'Thời hạn (tháng)', 'Ngày hết hạn', 'Trạng thái', 'Tài khoản', 'Nợ quá hạn (đ)', 'Liên hệ khẩn cấp', 'Ghi chú'];

List<Object> _xRow(J t) => [
      propName(t['propId']), room(t['roomId'])?['code'] ?? '', t['box'] ?? '', t['name'], t['phone'], t['email'] ?? '', isForeign(t) ? ((t['country'] ?? '') != '' ? t['country'] : 'Nước ngoài') : 'Việt Nam', t['cccd'] ?? '', t['plate'] ?? '', toNum(t['people'] ?? 1),
      toNum(t['price']), toNum(t['deposit']), fmtDate(t['moveIn']), toNum(t['months']), fmtDate(contractEnd(t)),
      t['status'] == 'draft' ? 'Bản nháp' : 'Đang ở', t['account']?['lastLogin'] != null ? 'Đã đăng nhập' : 'Chưa đăng nhập',
      sumOf(L('invoices').where((x) => x['tenantId'] == t['id'] && isOverdue(x)), invTotal),
      (t['emergency']?['name'] ?? '') != '' ? '${t['emergency']['name']} (${t['emergency']['rel']}) ${t['emergency']['phone']}' : '',
      t['note'] ?? '',
    ];

/// Tạo file .xlsx danh sách khách.
List<int> buildTenantsXlsx(List<J> list) {
  final ex = Excel.createExcel();
  final sh = ex['Khách thuê'];
  ex.setDefaultSheet('Khách thuê');
  for (final n in ex.tables.keys.toList()) {
    if (n != 'Khách thuê') ex.delete(n);
  }
  sh.appendRow([for (final h in _xHead) TextCellValue(h)]);
  for (final t in list) {
    sh.appendRow([for (final c in _xRow(t)) c is num ? (c == c.roundToDouble() ? IntCellValue(c.round()) : DoubleCellValue(c.toDouble())) : TextCellValue(c.toString())]);
  }
  const widths = [22, 7, 7, 22, 13, 24, 12, 14, 13, 8, 12, 12, 11, 8, 11, 10, 13, 12, 28, 30];
  for (var i = 0; i < widths.length; i++) {
    sh.setColumnWidth(i, widths[i].toDouble());
  }
  return ex.encode()!;
}

/// Xuất danh sách khách ra file Excel (.xlsx) – chia sẻ / lưu về máy; kèm tùy chọn sao chép dạng bảng.
Future<void> exportTenants(BuildContext context, List<J> filtered) async {
  var scope = 'all';
  await openSheet(
    context,
    title: 'Xuất danh sách khách',
    body: (ctx, setS) {
      final all = L('tenants').where((t) => t['status'] != 'deleted').toList()
        ..sort((a, b) => '${a['propId']}${unitFull(a['roomId'], a['box'])}'.compareTo('${b['propId']}${unitFull(b['roomId'], b['box'])}'));
      final list = scope == 'all' ? all : filtered;
      return [
        Seg(scope, [('all', 'Tất cả khách (${all.length})'), ('filter', 'Theo bộ lọc (${filtered.length})')], (v) => setS(() => scope = v)),
        Text('File Excel gồm ${_xHead.length} cột: ${_xHead.join(', ')}.', style: tS),
        const Gap(12),
        Btn.pri('Tải file Excel (.xlsx)', () async {
          final bytes = buildTenantsXlsx(list);
          final name = 'ChanHome_DanhSachKhach_${today()}.xlsx';
          try {
            await SharePlus.instance.share(ShareParams(
              files: [XFile.fromData(Uint8List.fromList(bytes), mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', name: name)],
              fileNameOverrides: [name],
              subject: 'Danh sách khách thuê',
            ));
            toast('Đã xuất ${list.length} khách ra Excel');
          } catch (e) {
            toast('Không xuất được file: $e', 'alert');
          }
        }, icon: 'download', block: true),
        const Gap(8),
        Btn('Sao chép dạng bảng (dán vào Excel)', () {
          final tsv = [_xHead, for (final t in list) _xRow(t).map((c) => c.toString()).toList()].map((r) => r.map((c) => c.replaceAll(RegExp(r'[\t\n]'), ' ')).join('\t')).join('\n');
          copyText(tsv, 'Đã sao chép ${list.length} khách — dán vào Excel');
        }, icon: 'copy', block: true),
      ];
    },
  );
}

/* ---------- hồ sơ khách ---------- */
class TenantDetailScreen extends StatefulWidget {
  const TenantDetailScreen(this.id, {super.key, this.tab = 'profile'});
  final String id, tab;
  @override
  State<TenantDetailScreen> createState() => _TenantDetailState();
}

class _TenantDetailState extends State<TenantDetailScreen> with Watch {
  late String tab = widget.tab;
  bool showCode = false;

  @override
  Widget build(BuildContext context) {
    final t = tenant(widget.id);
    if (t == null || t['status'] == 'deleted') {
      return const Scr(title: 'Khách', body: [Empty('user', 'Hồ sơ đã bị xóa')]);
    }
    final nv = L('violations').where((v) => v['tenantId'] == t['id']).length;
    final nr = L('maint').where((m) => m['tenantId'] == t['id'] && m['status'] != 'done').length + L('complaints').where((c) => c['tenantId'] == t['id'] && c['status'] != 'done').length;
    final tabs = TabsBar(tab, [('profile', 'Hồ sơ', null), ('viol', 'Vi phạm nội quy', nv), ('reports', 'Báo cáo', nr), ('chat', 'Trò chuyện', null)], (v) => setState(() => tab = v));
    final title = t['name'] as String, sub = placeLabel(t['roomId'], t['box']);
    if (tab == 'chat') return Scr(title: title, sub: sub, tabs: tabs, child: ChatPane(tid: t['id'], viewer: 'owner'));
    return Scr(
      title: title,
      sub: sub,
      tabs: tabs,
      actions: tab == 'profile' ? [TopBtn('edit', () => nav(context, TenantFormScreen(id: t['id'])), tip: 'Sửa hồ sơ')] : const [],
      body: switch (tab) { 'viol' => _viol(t), 'reports' => _reports(t), _ => _profile(t) },
    );
  }

  List<Widget> _profile(J t) {
    final od = L('invoices').where((x) => x['tenantId'] == t['id'] && x['status'] == 'sent').toList();
    final acc = t['account'];
    final flags = tenantFlags(t);
    final em = t['emergency'] ?? {};
    final hist = (t['roomHistory'] as List?) ?? [];
    final cimgs = (t['contractImgs'] as List?) ?? [];
    return [
      CardBox(
        child: Row(children: [
          CodeBadge(t['roomId'], t['box']),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t['name'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              Text('${propName(t['propId'])} · ${unitFull(t['roomId'], t['box'])}', style: tS),
              const Gap(4),
              Wrap(spacing: 4, runSpacing: 4, children: flags.isEmpty ? [const Bdg('Đang ở', 'green')] : flags),
            ]),
          ),
        ]),
      ),
      const Gap(10),
      Grid2([
        Stat('Công nợ hiện tại', money(sumOf(od, invTotal)), sm: true, color: od.isNotEmpty ? C.red : C.pri, sub: '${od.isNotEmpty ? '${od.length} hóa đơn chưa thanh toán' : 'Không còn nợ'} ›', onTap: () => nav(context, PayHistoryScreen(t['id']))),
        Stat('Hợp đồng', fmtDate(contractEnd(t)), sm: true, sub: '${t['months']} tháng từ ${fmtDate(t['moveIn'])}'),
      ]),
      const Sec('Thông tin cá nhân'),
      KVList([
        KVRow('Họ tên', t['name']),
        KVRow('Số điện thoại', null, vw: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(t['phone'], style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13.5)),
          const SizedBox(width: 8),
          Lnk('Sao chép', () => copyText(t['phone'])),
        ])),
        KVRow('Phòng', room(t['roomId'])?['code']),
        if (t['box'] != null) KVRow('Mã box', t['box']),
        KVRow('Biển số xe', (t['plate'] ?? '') == '' ? 'Không có xe' : t['plate']),
        KVRow('Quốc tịch', natLabel(t)),
        KVRow(isForeign(t) ? 'Số hộ chiếu' : 'Số CCCD', t['cccd']),
        KVRow('Số người ở', '${t['people'] ?? 1}'),
      ]),
      const Sec('Hợp đồng & tài chính'),
      KVList([
        KVRow('Thời hạn hợp đồng', '${t['months']} tháng'),
        KVRow('Ngày vào ở', fmtDate(t['moveIn'])),
        KVRow('Ngày hết hạn', fmtDate(contractEnd(t))),
        KVRow('Giá thuê', '${money(t['price'])}/tháng'),
        KVRow('Tiền cọc', money(t['deposit'])),
        for (final l in feeLines(t['fees'])) KVRow(l.$1, l.$2),
      ]),
      Sec(isForeign(t) ? 'Ảnh hộ chiếu' : 'Ảnh CCCD'),
      CccdSlots(
        foreign: isForeign(t),
        imgs: (t['cccdImgs'] as Map?) ?? {},
        onChanged: (c) async {
          final old = (t['cccdImgs'] as Map?) ?? {};
          final removed = old.keys.where((k) => old[k] != null && c[k] == null).toList();
          if (removed.isNotEmpty) {
            if (!await confirmBox(context, title: 'Xóa ảnh CCCD?', msg: 'Xóa ảnh ${removed.first == 'front' ? 'mặt trước' : 'mặt sau'} khỏi hồ sơ ${t['name']}?', ok: 'Xác nhận xóa', danger: true)) return;
            t['cccdImgs'] = c;
            commit();
            toast('Đã xóa ảnh');
            return;
          }
          t['cccdImgs'] = c;
          commit();
          toast('Đã cập nhật ảnh CCCD');
        },
      ),
      Sec('Ảnh hợp đồng (${cimgs.length})'),
      ThumbRow(
        cimgs,
        addLabel: 'Thêm trang',
        onAdd: () async {
          final got = await pickImages(context);
          if (got.isEmpty) return;
          t['contractImgs'] = [...cimgs, ...got];
          commit();
          toast('Đã thêm ${got.length} ảnh hợp đồng');
        },
        onRemove: (i) async {
          if (!await confirmBox(context, title: 'Xóa ảnh hợp đồng?', msg: 'Ảnh sẽ bị xóa khỏi hồ sơ.', ok: 'Xác nhận xóa', danger: true)) return;
          cimgs.removeAt(i);
          commit();
        },
      ),
      const Sec('Ghi chú'),
      Note('', icon: 'edit', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if ((t['moveOutDate'] ?? '') != '') Text('Khách sẽ trả phòng ngày ${fmtDate(t['moveOutDate'])} (đã từ chối gia hạn hợp đồng).', style: const TextStyle(fontWeight: FontWeight.w700, color: C.red, fontSize: 12.5)),
        if ((t['note'] ?? '') != '') Text(t['note'], style: const TextStyle(fontSize: 12.5, color: C.ink2)) else if ((t['moveOutDate'] ?? '') == '') const Text('Chưa có ghi chú', style: TextStyle(fontSize: 12.5, color: C.ink3)),
      ])),
      const Sec('Liên hệ khẩn cấp'),
      Note((em['name'] ?? '') != '' ? '${em['name']} (${(em['rel'] ?? '') == '' ? '—' : em['rel']}) · ${em['phone']}' : 'Khách chưa cung cấp', icon: 'phone'),
      const Sec('Tài khoản ứng dụng'),
      if (acc['resetReq'] != null) AlertBox('Khách cần mã đăng nhập (yêu cầu lúc ${fmtDT(acc['resetReq'])}). Gửi mã bên dưới cho khách, hoặc cấp mã mới.', kind: 'warn'),
      CardBox(
        pad: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          KVRow('Đăng nhập bằng', '${t['phone']}${(t['email'] ?? '') != '' ? ' · ${t['email']}' : ''}'),
          KVRow('Mật khẩu', tenantHasPw(t) ? 'Đã tạo${acc['pwAt'] != null ? ' · ${fmtDT(acc['pwAt'])}' : ''}' : 'Chưa kích hoạt (khách chưa tạo mật khẩu)', color: tenantHasPw(t) ? null : C.amber),
          KVRow(tenantHasPw(t) ? 'Mã đặt lại (1 lần)' : 'Mã kích hoạt (1 lần)', null, vw: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(showCode ? '${acc['code']}' : '••••••', style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 3)),
            const SizedBox(width: 8),
            Lnk(showCode ? 'Ẩn' : 'Hiện', () => setState(() => showCode = !showCode)),
          ])),
          KVRow('Cấp lúc', acc['codeAt'] != null ? fmtDT(acc['codeAt']) : '—'),
          KVRow('Đăng nhập gần nhất', acc['lastLogin'] != null ? fmtDT(acc['lastLogin']) : 'Chưa đăng nhập'),
          if (acc['lockUntil'] != null && sLt(nowStr(), acc['lockUntil'])) KVRow('Trạng thái', 'Tạm khóa đến ${'${acc['lockUntil']}'.substring(11, 16)} (nhập sai 5 lần)', color: C.red),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: BtnRow([
              Btn('Sao chép tin gửi khách', () => copyText(loginCodeMsg(t)), icon: 'copy', sm: true),
              Btn('Cấp mã mới', () async {
                await reissueCode(context, t);
                setState(() => showCode = true);
              }, kind: acc['resetReq'] != null ? BtnKind.pri : BtnKind.normal, icon: 'key', sm: true),
            ]),
          ),
        ]),
      ),
      if (hist.isNotEmpty) ...[
        const Sec('Lịch sử đổi phòng'),
        Timeline([for (final h in hist) (h['date'] as String, '${h['from']} → ${h['to']}${(h['note'] ?? '') != '' ? ' · ${h['note']}' : ''}')]),
      ],
      const Gap(18),
      BtnRow([
        Btn('Xóa khách', () => _delete(t), kind: BtnKind.danger, icon: 'trash'),
        Btn('Chỉnh sửa', () => nav(context, TenantFormScreen(id: t['id'])), icon: 'edit'),
      ]),
    ];
  }

  Future<void> _delete(J t) async {
    if (!await confirmBox(context,
        title: 'Xóa khách',
        msg: 'Bạn có chắc muốn xóa hồ sơ khách này khỏi hệ thống?',
        extra: Padding(padding: const EdgeInsets.only(top: 10), child: Note('${t['name']} · ${placeLabel(t['roomId'], t['box'])}. Phòng sẽ được trả về trạng thái trống, tài khoản khách bị vô hiệu hóa. Toàn bộ ảnh trong hồ sơ khách (CCCD/hộ chiếu, hợp đồng) sẽ bị xóa. Lịch sử hóa đơn vẫn được giữ lại.')),
        ok: 'Xác nhận xóa',
        danger: true)) {
      return;
    }
    t['status'] = 'deleted';
    purgeTenantMedia(t);
    t['deletedAt'] = nowStr();
    for (final x in L('invoices').where((x) => x['tenantId'] == t['id'] && ['draft', 'scheduled'].contains(x['status'])).toList()) {
      cancelInvoice(x['id']);
    }
    notify('tenant', 'Xóa khách', 'Đã xóa hồ sơ ${t['name']} — ${placeLabel(t['roomId'], t['box'])} hiện đang trống.', null, t['propId']);
    if (mounted) Navigator.pop(context);
    commit();
    toast('Đã xóa hồ sơ khách');
  }

  List<Widget> _viol(J t) {
    final list = L('violations').where((v) => v['tenantId'] == t['id']).toList()..sort((a, b) => (b['date'] as String).compareTo(a['date']));
    return [
      Row(children: [
        Expanded(child: Text('${list.length} lần vi phạm', style: tS)),
        Btn.pri('Thêm', () => violSheet(context, t['id']), icon: 'plus', sm: true),
      ]),
      const Gap(10),
      if (list.isEmpty)
        const Empty('shield', 'Khách hàng chưa vi phạm nội quy.')
      else
        ListBox([
          for (final v in list)
            RowItem(
              leading: const IconChip('alert', 'red'),
              title: v['content'],
              wrap: true,
              subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${fmtDate(v['date'])} · Xử lý: ${v['handling']}', style: tS),
                if ((v['note'] ?? '') != '') Text(v['note'], style: tS),
              ]),
              trailing: IconButton(tooltip: 'Sửa', icon: const Icon(Icons.edit_outlined, size: 18, color: C.ink2), onPressed: () => violSheet(context, t['id'], v)),
            ),
        ]),
    ];
  }

  List<Widget> _reports(J t) {
    final items = <(String, J)>[
      for (final m in L('maint').where((m) => m['tenantId'] == t['id'])) ('maint', m),
      for (final c in L('complaints').where((c) => c['tenantId'] == t['id'])) ('comp', c),
    ]..sort((a, b) {
        final da = a.$2['status'] == 'done' ? 1 : 0, dbb = b.$2['status'] == 'done' ? 1 : 0;
        if (da != dbb) return da - dbb;
        return (b.$2['date'] as String).compareTo(a.$2['date']);
      });
    if (items.isEmpty) return const [Empty('clipboard', 'Khách chưa gửi báo cáo nào')];
    return [
      for (final (kind, o) in items)
        CardBox(
          margin: const EdgeInsets.only(bottom: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${fmtDate(o['date'])} · ${kind == 'maint' ? 'Bảo trì · ${o['category']}' : 'Phản ánh'}', style: tS),
                  const Gap(2),
                  Text(o['content'], style: tT),
                ]),
              ),
              RCol(prioBadge(o['priority']), kind == 'maint' ? mStatusBadge(o) : (o['status'] == 'done' ? const Bdg('Đã xử lý', 'green') : const Bdg('Chưa xử lý', 'amber'))),
            ]),
            if ((o['detail'] ?? '') != '') Padding(padding: const EdgeInsets.only(top: 6), child: Text(o['detail'], style: const TextStyle(fontSize: 12.5, color: C.ink2))),
            if (o['status'] == 'done' && o['resolution'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Note('', child: Text.rich(TextSpan(style: const TextStyle(fontSize: 12.5, color: C.ink2), children: [
                  TextSpan(text: 'Đã xử lý ${fmtDate(o['resolution']['date'])}: ', style: const TextStyle(fontWeight: FontWeight.w700)),
                  TextSpan(text: '${o['resolution']['detail']}${toNum(o['resolution']['expense']) > 0 ? ' · Chi phí ${money(o['resolution']['expense'])}' : ''}'),
                ]))),
              ),
            if (o['status'] != 'done')
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: kind == 'maint'
                    ? BtnRow([
                        Btn('Xem bảo trì', () => nav(context, MaintDetailScreen(o['id'])), sm: true),
                        Btn.pri('Đã xử lý', () => resolveSheet(context, o), icon: 'check', sm: true),
                      ])
                    : GestureDetector(
                        onTap: () => compSheet(context, o),
                        child: const Row(children: [Cb(false), SizedBox(width: 8), Text('Đã xử lý', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))]),
                      ),
              )
            else if (kind == 'maint')
              Padding(padding: const EdgeInsets.only(top: 6), child: Lnk('Xem lịch sử bảo trì ›', () => nav(context, MaintDetailScreen(o['id'])))),
          ]),
        ),
    ];
  }
}

Future<void> violSheet(BuildContext context, String tid, [J? v]) async {
  final fm = FormCtl(v != null ? {'date': v['date'], 'content': v['content'], 'handling': v['handling'], 'note': v['note']} : {'date': today(), 'handling': 'Nhắc nhở lần 1'});
  const hs = ['Nhắc nhở lần 1', 'Nhắc nhở lần 2', 'Phạt tiền', 'Ký cam kết', 'Chấm dứt hợp đồng'];
  await openSheet(
    context,
    title: v != null ? 'Sửa vi phạm' : 'Thêm vi phạm nội quy',
    body: (ctx, setS) => [
      FDate(fm, 'date', 'Ngày vi phạm', req: true),
      FText(fm, 'content', 'Nội dung vi phạm', req: true, lines: 3, ph: 'VD: Hút thuốc trong phòng'),
      FChips(fm, 'handling', 'Hình thức xử lý', [for (final h in hs) (h, h)], req: true),
      FText(fm, 'handling', null, ph: 'Hoặc nhập hình thức khác, VD: Phạt 200.000đ'),
      FText(fm, 'note', 'Ghi chú', lines: 2),
      if (v != null)
        Btn('Xóa bản ghi', () async {
          if (!await confirmBox(ctx, title: 'Xóa bản ghi vi phạm?', msg: 'Bản ghi sẽ bị xóa khỏi lịch sử của khách.', ok: 'Xác nhận xóa', danger: true)) return;
          (db['violations'] as List).remove(v);
          if (ctx.mounted) Navigator.pop(ctx);
          commit();
        }, kind: BtnKind.danger, icon: 'trash', block: true),
    ],
    footer: (ctx, _) => [
      Btn('Hủy', () => Navigator.pop(ctx)),
      Btn.pri('Xác nhận', () {
        if (!fm.validate([('date', 'Chọn ngày', null), ('content', 'Nhập nội dung vi phạm', null), ('handling', 'Nhập hình thức xử lý', null)])) return;
        var x = v;
        final isNew = x == null;
        if (x == null) {
          x = {'id': uid('vi'), 'tenantId': tid};
          (db['violations'] as List).add(x);
        }
        x.addAll({'date': fm.s('date'), 'content': fm.s('content'), 'handling': fm.s('handling'), 'note': fm.s('note')});
        if (isNew) tnotify(tid, 'announce', 'Ghi nhận vi phạm nội quy', 'Ngày ${fmtDate(x['date'])}: ${x['content']}. Hình thức xử lý: ${x['handling']}.', {'kind': 'violation', 'id': x['id']});
        Navigator.pop(ctx);
        commit();
        toast(isNew ? 'Đã thêm vào lịch sử vi phạm' : 'Đã lưu');
      }),
    ],
  );
  fm.dispose();
}

Future<void> compSheet(BuildContext context, J c) async {
  final fm = FormCtl({'date': today()});
  await openSheet(
    context,
    title: 'Đánh dấu đã xử lý',
    body: (ctx, _) => [
      Note('', child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(c['content'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)), Text(c['detail'] ?? '', style: const TextStyle(fontSize: 12.5, color: C.ink2))])),
      FText(fm, 'detail', 'Cách xử lý', req: true, lines: 3, ph: 'VD: Đã nhắc nhở phòng P203 giữ trật tự sau 23h'),
      FDate(fm, 'date', 'Ngày xử lý', req: true),
    ],
    footer: (ctx, _) => [
      Btn('Hủy', () => Navigator.pop(ctx)),
      Btn.pri('Xác nhận', () {
        if (!fm.validate([('detail', 'Nhập cách xử lý', null), ('date', 'Chọn ngày', null)])) return;
        c['status'] = 'done';
        c['resolution'] = {'detail': fm.s('detail'), 'date': fm.s('date')};
        tnotify(c['tenantId'], 'maint', 'Phản ánh đã được xử lý', '${c['content']}: ${fm.s('detail')}', {'kind': 'complaint', 'id': c['id']});
        final t = tenant(c['tenantId'])!;
        notify('maint', 'Đã xử lý phản ánh', 'Đã xử lý phản ánh của ${t['name']} — ${c['content']}.', {'kind': 'tenant', 'id': t['id']}, t['propId'], t['id']);
        Navigator.pop(ctx);
        commit();
        toast('Đã lưu trạng thái xử lý');
      }),
    ],
  );
  fm.dispose();
}

/* ---------- mã đăng nhập cho khách (sau khi tạo) ---------- */
class InviteScreen extends StatefulWidget {
  const InviteScreen(this.id, {super.key});
  final String id;
  @override
  State<InviteScreen> createState() => _InviteState();
}

class _InviteState extends State<InviteScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final t = tenant(widget.id)!;
    final msg = loginCodeMsg(t);
    return Scr(title: 'Mã kích hoạt cho khách', body: [
      AlertBox('', kind: 'ok', child: Text.rich(TextSpan(style: const TextStyle(fontSize: 13, color: C.green), children: [
        const TextSpan(text: 'Đã tạo hồ sơ cho '),
        TextSpan(text: t['name'], style: const TextStyle(fontWeight: FontWeight.w700)),
        TextSpan(text: ' tại ${unitFull(t['roomId'], t['box'])}. Gửi mã dưới đây để khách kích hoạt tài khoản.'),
      ]))),
      CardBox(
        child: Column(children: [
          const Text('Mã kích hoạt 6 số (dùng 1 lần)', style: tS),
          Text('${t['account']['code']}', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 8)),
          Text.rich(TextSpan(style: tS, children: [
            const TextSpan(text: 'Khách nhập '),
            TextSpan(text: t['phone'], style: const TextStyle(fontWeight: FontWeight.w700)),
            if ((t['email'] ?? '') != '') ...[const TextSpan(text: ' hoặc '), TextSpan(text: t['email'], style: const TextStyle(fontWeight: FontWeight.w700))],
            const TextSpan(text: ' → nhập mã này → tự tạo mật khẩu'),
          ]), textAlign: TextAlign.center),
        ]),
      ),
      const Sec('Tin nhắn gửi khách (Zalo / SMS)'),
      Note(msg, icon: 'mail'),
      Btn('Sao chép tin nhắn', () => copyText(msg), icon: 'copy', block: true),
      const Gap(10),
      const Text('Mã chỉ dùng 1 lần. Sau khi khách tạo mật khẩu, app tự đổi sang mã mới để dùng khi khách quên mật khẩu — xem trong hồ sơ khách, mục Tài khoản ứng dụng.', style: tS),
      const Gap(10),
      Btn.pri('Xem hồ sơ khách', () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => TenantDetailScreen(t['id']))), block: true),
    ]);
  }
}

/* ---------- thêm / sửa khách ---------- */
const monthOptsC = [('3', '3 tháng'), ('6', '6 tháng'), ('12', '12 tháng'), ('24', '24 tháng')];

class TenantFormScreen extends StatefulWidget {
  const TenantFormScreen({super.key, this.id, this.propId, this.roomId, this.box});
  final String? id, propId, roomId, box;
  @override
  State<TenantFormScreen> createState() => _TenantFormState();
}

class _TenantFormState extends State<TenantFormScreen> with Watch {
  late final FormCtl fm;
  J? get t0 => widget.id == null ? null : tenant(widget.id);

  @override
  void initState() {
    super.initState();
    final t = t0;
    if (t != null) {
      fm = FormCtl({
        'nationality': t['nationality'] ?? 'vn', 'country': t['country'] ?? '', 'name': t['name'], 'phone': t['phone'], 'email': t['email'] ?? '',
        'propId': t['propId'], 'unit': '${t['roomId']}|${t['box'] ?? ''}', 'plate': t['plate'], 'cccd': t['cccd'],
        'cccdImgs': {...((t['cccdImgs'] as Map?) ?? {})}, 'price': t['price'], 'deposit': t['deposit'], 'months': '${t['months']}', 'moveIn': t['moveIn'], 'endDate': contractEnd(t),
        'contractImgs': List.of((t['contractImgs'] as List?) ?? []), 'note': t['note'], 'people': '${t['people'] ?? 1}',
      });
    } else {
      final r = widget.roomId != null ? room(widget.roomId) : null;
      fm = FormCtl({
        'nationality': 'vn', 'country': '', 'propId': r?['propId'] ?? widget.propId ?? firstPropId(), 'unit': r != null ? '${r['id']}|${widget.box ?? ''}' : '', 'months': '12', 'moveIn': today(), 'people': '1',
        'cccdImgs': {'front': null, 'back': null}, 'contractImgs': <dynamic>[], 'price': r != null && toNum(r['price']) > 0 ? r['price'] : null, 'deposit': r == null ? null : (r['propId'] == 'p1' ? 1000000 : r['price']),
      });
    }
    feeFormInit(fm.f, t);
  }

  @override
  void dispose() {
    fm.dispose();
    super.dispose();
  }

  Widget _feeSection() {
    final f = fm.f;
    final box = unitIsBox(f['unit']);
    final kind = box ? 'box' : 'room';
    if (t0?['fees'] == null && f['_feeKind'] != null && f['_feeKind'] != kind) feeFormInit(f, null);
    f['_feeKind'] = kind;
    final flat = box || f['feeMode'] == 'flat';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      FChips(fm, 'feeOn', 'Chi phí khác', const [('yes', 'Có'), ('no', 'Không')]),
      if (f['feeOn'] == 'yes')
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 2),
          decoration: BoxDecoration(color: C.surface2, borderRadius: BorderRadius.circular(radius), border: Border.all(color: C.line)),
          child: Column(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: FText(fm, 'fElec', flat ? 'Điện (trọn gói / tháng)' : 'Điện (đ/kWh, theo công tơ)', money: true)),
              const SizedBox(width: 8),
              Expanded(child: FText(fm, 'fWater', 'Nước (đ/tháng)', money: true)),
            ]),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: FText(fm, 'fWifi', 'Wi‑Fi (đ/tháng)', money: true)),
              const SizedBox(width: 8),
              Expanded(child: FText(fm, 'fService', 'Phí dịch vụ (đ/tháng)', money: true)),
            ]),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: FText(fm, 'fParking', 'Gửi xe (đ/tháng)', money: true)),
              const SizedBox(width: 8),
              const Expanded(child: SizedBox()),
            ]),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: FText(fm, 'fOtherLabel', 'Khoản khác', ph: 'VD: Phí rác')),
              const SizedBox(width: 8),
              Expanded(child: FText(fm, 'fOther', 'Số tiền', money: true)),
            ]),
            const Padding(padding: EdgeInsets.only(bottom: 10), child: Text('Mục để trống hoặc 0đ sẽ không hiện trên hồ sơ khách và hóa đơn.', style: tS)),
          ]),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final t = t0;
    final editing = t != null && t['status'] == 'active';
    return ListenableBuilder(
      listenable: fm,
      builder: (_, _) {
        final f = fm.f;
        final fgn = f['nationality'] == 'foreign';
        final unitRid = '${f['unit'] ?? ''}'.split('|')[0];
        if (unitRid.isNotEmpty && room(unitRid)?['propId'] != f['propId']) f['unit'] = '';
        final units = freeUnits(f['propId'], t?['id']);
        if (t != null && t['propId'] == f['propId'] && !units.any((u) => u['roomId'] == t['roomId'] && (u['box'] ?? '') == (t['box'] ?? ''))) {
          units.insert(0, {'roomId': t['roomId'], 'box': t['box']});
        }
        final unitOpts = [for (final u in units) ('${u['roomId']}|${u['box'] ?? ''}', '${unitFull(u['roomId'], u['box'])}${toNum(room(u['roomId'])!['price']) > 0 ? ' — ${moneyShort(room(u['roomId'])!['price'])}' : ''}')];
        final isBox = isBoxProp(f['propId']);
        final curUnit = t != null ? '${t['roomId']}|${t['box'] ?? ''}' : '';
        final up = '${f['unit'] ?? ''}'.split('|');
        return Scr(
          title: t == null ? 'Thêm khách mới' : t['status'] == 'draft' ? 'Hoàn thiện hồ sơ nháp' : 'Chỉnh sửa hồ sơ khách',
          body: [
            if (t != null && t['status'] == 'draft') AlertBox('Hồ sơ nháp lưu lúc ${fmtDT(t['updatedAt'] ?? t['createdAt'])}. Bản nháp chưa giữ phòng và khách chưa có tài khoản.', kind: 'warn'),
            const Sec('Thông tin khách', first: true),
            FText(fm, 'name', 'Họ và tên', req: true, ph: 'VD: Nguyễn Minh Anh'),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: FText(fm, 'phone', 'Số điện thoại', req: true, phone: true, ph: '09xx xxx xxx')),
              const SizedBox(width: 8),
              Expanded(child: FText(fm, 'plate', 'Biển số xe', ph: 'VD: 59X2-123.45')),
            ]),
            FText(fm, 'email', 'Gmail (không bắt buộc)', ph: 'VD: ten@gmail.com — khách có thể đăng nhập bằng Gmail'),
            FChips(fm, 'nationality', 'Quốc tịch', const [('vn', 'Việt Nam'), ('foreign', 'Nước ngoài')], req: true),
            if (fgn) FText(fm, 'country', 'Quốc gia', req: true, ph: 'VD: Hàn Quốc, Nhật Bản, Mỹ…'),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: fgn ? FText(fm, 'cccd', 'Số hộ chiếu', req: true, ph: 'VD: M12345678') : FText(fm, 'cccd', 'Số CCCD', req: true, number: true, ph: '12 chữ số', maxLen: 12)),
              const SizedBox(width: 8),
              Expanded(child: FText(fm, 'people', 'Số người ở', number: true)),
            ]),
            Field(
              label: fgn ? 'Ảnh hộ chiếu (không bắt buộc)' : 'Ảnh CCCD (không bắt buộc)',
              hint: 'Ảnh giấy tờ được giữ chất lượng cao để in khi cần.',
              child: CccdSlots(imgs: f['cccdImgs'], foreign: fgn, onChanged: (c) => fm.set('cccdImgs', c)),
            ),
            const Sec('Phòng & hợp đồng'),
            if (editing && f['unit'] != curUnit)
              AlertBox('', kind: 'warn', child: Text.rich(TextSpan(style: const TextStyle(fontSize: 13, color: C.amber), children: [
                TextSpan(text: 'Đổi phòng: ${placeLabel(t['roomId'], t['box'])} → '),
                TextSpan(text: up[0].isNotEmpty ? placeLabel(up[0], up.length > 1 && up[1].isNotEmpty ? up[1] : null) : '…', style: const TextStyle(fontWeight: FontWeight.w700)),
                const TextSpan(text: '. Khi lưu, phòng cũ chuyển sang trống, phòng mới có người ở, hóa đơn chưa gửi chuyển theo.'),
              ]))),
            FSelect(fm, 'propId', 'Nhà', propOpts(), req: true, onChanged: (_) => fm.f['unit'] = ''),
            FSelect(
              fm,
              'unit',
              isBox ? 'Phòng · Box còn trống' : 'Phòng còn trống',
              unitOpts,
              req: true,
              ph: units.isNotEmpty ? 'Chọn ${isBox ? 'box' : 'phòng'}' : 'Nhà này đã hết phòng trống',
              hint: isBox ? 'Sleepbox: mỗi box một khách, nhiều khách ở chung một phòng.' : 'Mỗi phòng một hợp đồng. Phòng đang có người sẽ không hiển thị.',
              onChanged: (v) {
                if (v != null && fm.m('price') == 0) {
                  final r = room(v.split('|')[0])!;
                  if (toNum(r['price']) > 0) fm.set('price', fmtNum(r['price']));
                }
              },
            ),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: FText(fm, 'price', 'Giá thuê / tháng', req: true, money: true)),
              const SizedBox(width: 8),
              Expanded(child: FText(fm, 'deposit', 'Tiền cọc', req: true, money: true)),
            ]),
            _feeSection(),
            if (editing) ...[
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: FDate(fm, 'moveIn', 'Ngày vào ở', req: true)),
                const SizedBox(width: 8),
                Expanded(child: FDate(fm, 'endDate', 'Ngày hết hạn', req: true)),
              ]),
              if (fm.s('moveIn').isNotEmpty && fm.s('endDate').isNotEmpty && sLt(fm.s('moveIn'), fm.s('endDate')))
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text('Thời hạn khoảng ${(daysBetween(fm.s('moveIn'), fm.s('endDate')) / 30.44).round().clamp(1, 1000)} tháng${fm.s('endDate') != contractEnd(t) ? ' · hạn cũ ${fmtDate(contractEnd(t))}' : ''}', style: tS),
                ),
            ] else ...[
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: FSelect(fm, 'months', 'Thời hạn hợp đồng', monthOptsC, req: true)),
                const SizedBox(width: 8),
                Expanded(child: FDate(fm, 'moveIn', 'Ngày vào ở', req: true)),
              ]),
              if (fm.s('moveIn').isNotEmpty && fm.s('months').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text.rich(TextSpan(style: tS, children: [const TextSpan(text: 'Hết hạn: '), TextSpan(text: fmtDate(addMonths(fm.s('moveIn'), int.parse(fm.s('months')))), style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink))])),
                ),
            ],
            Field(
              label: 'Ảnh hợp đồng',
              hint: 'Chọn được nhiều ảnh cùng lúc. Ảnh được nén để tiết kiệm bộ nhớ.',
              child: ThumbRow(
                f['contractImgs'],
                addLabel: 'Thêm trang',
                onAdd: () async {
                  final got = await pickImages(context);
                  if (got.isNotEmpty) fm.set('contractImgs', [...f['contractImgs'], ...got]);
                },
                onRemove: (i) => fm.set('contractImgs', [...f['contractImgs']]..removeAt(i)),
              ),
            ),
            FText(fm, 'note', 'Ghi chú', lines: 3, ph: 'Thói quen, yêu cầu đặc biệt, thỏa thuận riêng…'),
          ],
          footer: editing
              ? ActionBar(children: [Btn('Hủy', () => Navigator.pop(context)), Btn.pri('Lưu thay đổi', () => save('edit'))])
              : ActionBar(children: [Btn('Lưu nháp', () => save('draft')), Btn.pri('Xác nhận tạo khách', () => save('create'), icon: 'check')]),
        );
      },
    );
  }

  Future<void> save(String mode) async {
    final t0 = this.t0;
    final f = fm.f;
    final ph = normPhone(fm.s('phone'));
    final fgn = f['nationality'] == 'foreign';
    final mailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    final rules = <(String, String, bool Function(dynamic)?)>[
      ('name', 'Vui lòng nhập họ tên', (v) => v != null && v.toString().trim().length >= 2),
      ('phone', 'Số điện thoại phải có 10 chữ số, bắt đầu bằng 0', (_) => RegExp(r'^0\d{9}$').hasMatch(ph)),
      ('phone', 'Số điện thoại đã được dùng cho khách khác', (_) => !L('tenants').any((x) => x['phone'] == ph && x['status'] != 'deleted' && (t0 == null || x['id'] != t0['id'])) && ph != db['owner']['phone']),
      ('email', 'Gmail không hợp lệ', (v) => '${v ?? ''}'.trim().isEmpty || mailRe.hasMatch('$v'.trim())),
      ('email', 'Gmail đã được dùng cho khách khác', (v) => '${v ?? ''}'.trim().isEmpty || !L('tenants').any((x) => '${x['email'] ?? ''}'.toLowerCase() == '$v'.trim().toLowerCase() && x['status'] != 'deleted' && (t0 == null || x['id'] != t0['id']))),
    ];
    if (fgn) rules.add(('country', 'Nhập quốc gia', (v) => '${v ?? ''}'.trim().length >= 2));
    if (mode != 'draft') {
      rules.addAll([
        fgn
            ? ('cccd', 'Số hộ chiếu gồm 6–12 chữ/số', (v) => RegExp(r'^[A-Za-z0-9]{6,12}$').hasMatch('${v ?? ''}'.replaceAll(RegExp(r'\s'), '')))
            : ('cccd', 'Số CCCD gồm 12 chữ số', (v) => RegExp(r'^\d{12}$').hasMatch('${v ?? ''}'.replaceAll(RegExp(r'\s'), ''))),
        ('price', 'Nhập giá thuê', (v) => parseMoney(v) > 0),
        ('deposit', 'Nhập tiền cọc (có thể là 0)', (v) => '${v ?? ''}'.trim().isNotEmpty),
        ('moveIn', 'Chọn ngày vào ở', null),
      ]);
    }
    if (mode == 'edit') rules.add(('unit', 'Chọn phòng', (v) => '${v ?? ''}'.split('|')[0].isNotEmpty));
    if (mode == 'create') {
      rules.add(('unit', 'Chọn phòng còn trống', (v) {
        final p = '${v ?? ''}'.split('|');
        if (p[0].isEmpty) return false;
        return isUnitFree(p[0], p.length > 1 && p[1].isNotEmpty ? p[1] : null, t0?['id']);
      }));
    }
    if (!fm.validate(rules)) return;
    final up = (fm.s('unit').isEmpty ? '|' : fm.s('unit')).split('|');
    final rid = up[0].isEmpty ? null : up[0], box = up.length > 1 && up[1].isNotEmpty ? up[1] : null;
    final data = <String, dynamic>{
      'nationality': f['nationality'] ?? 'vn', 'country': fgn ? fm.s('country') : '', 'name': fm.s('name'), 'phone': ph, 'email': fm.s('email').toLowerCase(),
      'plate': fm.s('plate'), 'cccd': fm.s('cccd').replaceAll(RegExp(r'\s'), '').toUpperCase(), 'cccdImgs': f['cccdImgs'],
      'price': fm.m('price'), 'deposit': fm.m('deposit'), 'months': int.tryParse(fm.s('months')) ?? 12, 'moveIn': fm.s('moveIn'), 'contractImgs': f['contractImgs'],
      'note': fm.s('note'), 'people': int.tryParse(fm.s('people')) ?? 1, 'fees': feesFromForm(f),
    };
    if (mode == 'edit') {
      final t = t0!;
      if (fm.s('endDate').isEmpty || !sLt(fm.s('moveIn'), fm.s('endDate'))) {
        fm.err['endDate'] = 'Ngày hết hạn phải sau ngày vào ở';
        fm.refresh();
        return;
      }
      final oldEnd = contractEnd(t);
      final months = (daysBetween(fm.s('moveIn'), fm.s('endDate')) / 30.44).round().clamp(1, 1000);
      data['months'] = months;
      data['endDate'] = addMonths(fm.s('moveIn'), months) == fm.s('endDate') ? null : fm.s('endDate');
      if ((t['moveOutDate'] ?? '') != '' && fm.s('endDate') != oldEnd) data['moveOutDate'] = fm.s('endDate');
      final moved = rid != null && (rid != t['roomId'] || (box ?? '') != (t['box'] ?? ''));
      if (moved && !isUnitFree(rid, box, t['id'])) {
        fm.err['unit'] = 'Phòng này đã có người, chọn phòng khác';
        fm.refresh();
        return;
      }
      if (moved && !await confirmBox(context, title: 'Xác nhận đổi phòng', msg: '${t['name']}: ${placeLabel(t['roomId'], t['box'])} → ${placeLabel(rid, box)}. Phòng cũ chuyển sang trống, phòng mới có người ở; hóa đơn chưa gửi chuyển sang phòng mới. Khách nhận thông báo.', ok: 'Lưu & đổi phòng')) return;
      final from = placeLabel(t['roomId'], t['box']);
      final oldPrice = t['price'];
      t.addAll(data);
      t['account']['username'] = ph;
      if (moved) {
        t['roomHistory'] = [{'from': from, 'to': placeLabel(rid, box), 'date': today(), 'note': 'Chỉnh sửa hồ sơ', 'oldPrice': oldPrice}, ...((t['roomHistory'] as List?) ?? [])];
        t.addAll({'propId': room(rid)!['propId'], 'roomId': rid, 'box': box});
        for (final x in L('invoices').where((x) => x['tenantId'] == t['id'] && ['draft', 'scheduled'].contains(x['status']))) {
          final n = makeInvoice(db, t, x['period']);
          db['seq']['inv'] = (db['seq']['inv'] as int) - 1;
          for (final k in ['elecMode', 'elecFlat', 'elecPrice', 'elecOld', 'elecNew', 'water', 'wifi', 'others']) {
            x[k] = n[k];
          }
          x.addAll({'propId': t['propId'], 'roomId': t['roomId'], 'box': t['box'], 'rent': t['price']});
        }
        final to = placeLabel(t['roomId'], t['box']);
        notify('tenant', 'Đổi phòng', '${t['name']}: $from → $to.', {'kind': 'tenant', 'id': t['id']}, t['propId'], t['id']);
        tnotify(t['id'], 'announce', 'Thông tin phòng đã thay đổi', 'Bạn đã được chuyển sang $to từ ngày ${fmtDate(today())}. Giá thuê ${money(t['price'])}/tháng.');
        sysMsg(t['id'], 'Chuyển phòng: $from → $to.');
      }
      if (contractEnd(t) != oldEnd) {
        sysMsg(t['id'], 'Chủ nhà cập nhật hợp đồng: hết hạn ${fmtDate(oldEnd)} → ${fmtDate(contractEnd(t))}.');
        tnotify(t['id'], 'announce', 'Hợp đồng đã được cập nhật', 'Ngày hết hạn hợp đồng của bạn được cập nhật thành ${fmtDate(contractEnd(t))}.');
      }
      commit();
      if (mounted) Navigator.pop(context);
      toast(moved ? 'Đã lưu và đổi phòng cho ${t['name']}' : 'Đã lưu hồ sơ');
      return;
    }
    var t = t0;
    if (t == null) {
      t = {'id': uid('t'), 'status': 'draft', 'createdAt': nowStr(), 'emergency': {'name': '', 'phone': '', 'rel': ''}, 'account': {'username': ph}};
      (db['tenants'] as List).add(t);
    }
    t.addAll({...data, 'propId': f['propId'], 'roomId': rid, 'box': box, 'updatedAt': nowStr()});
    if (mode == 'draft') {
      t['status'] = 'draft';
      commit();
      if (mounted) Navigator.pop(context);
      toast('Đã lưu bản nháp');
      return;
    }
    final ok = await confirmBox(context, title: 'Xác nhận tạo khách', msg: 'Tạo hồ sơ ${t['name']} tại ${placeLabel(rid, box)}, giá ${money(t['price'])}/tháng. Phòng sẽ chuyển sang có người ở và hệ thống cấp mã đăng nhập 6 số để bạn đưa cho khách.', ok: 'Tạo khách');
    if (!ok) {
      if (t0 == null) t['status'] = 'draft';
      commit();
      return;
    }
    t['status'] = 'active';
    t['account'] = {'username': ph};
    issueLoginCode(t);
    notify('tenant', 'Khách mới', 'Đã tạo hồ sơ cho ${t['name']} — ${placeLabel(t['roomId'], t['box'])}.', {'kind': 'tenant', 'id': t['id']}, t['propId'], t['id']);
    commit();
    toast('Đã tạo khách và cấp mã đăng nhập');
    if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => InviteScreen(t!['id'])));
  }
}

/* ---------- đổi phòng ---------- */
class MoveScreen extends StatefulWidget {
  const MoveScreen(this.id, {super.key});
  final String id;
  @override
  State<MoveScreen> createState() => _MoveState();
}

class _MoveState extends State<MoveScreen> with Watch {
  int step = 1;
  late final J t = tenant(widget.id)!;
  late final FormCtl fm = FormCtl({'propId': t['propId'], 'unit': '', 'price': '', 'deposit': t['deposit'], 'months': '${t['months']}', 'date': today(), 'note': ''});

  @override
  void dispose() {
    fm.dispose();
    super.dispose();
  }

  void next() {
    if (fm.s('unit').isNotEmpty && fm.m('price') == 0) fm.set('price', fmtNum(room(fm.s('unit').split('|')[0])!['price']));
    if (!fm.validate([
      ('unit', 'Chọn phòng mới', null),
      ('price', 'Nhập giá thuê', (v) => parseMoney(v) > 0),
      ('deposit', 'Nhập tiền cọc', (v) => (v ?? '').toString().trim().isNotEmpty),
      ('date', 'Chọn ngày chuyển', null),
    ])) {
      return;
    }
    setState(() => step = 2);
  }

  void confirm() {
    final up = fm.s('unit').split('|');
    final rid = up[0], box = up[1].isEmpty ? null : up[1];
    if (!isUnitFree(rid, box, t['id'])) {
      toast('Phòng này vừa có người, vui lòng chọn phòng khác', 'alert');
      setState(() => step = 1);
      return;
    }
    final from = placeLabel(t['roomId'], t['box']);
    t['roomHistory'] = [
      {'from': from, 'to': placeLabel(rid, box), 'date': fm.s('date'), 'note': fm.s('note'), 'oldPrice': t['price']},
      ...((t['roomHistory'] as List?) ?? []),
    ];
    t.addAll({'propId': room(rid)!['propId'], 'roomId': rid, 'box': box, 'price': fm.m('price'), 'deposit': fm.m('deposit'), 'months': int.parse(fm.s('months')), 'moveIn': fm.s('date'), 'endDate': null});
    for (final x in L('invoices').where((x) => x['tenantId'] == t['id'] && ['draft', 'scheduled'].contains(x['status']))) {
      final n = makeInvoice(db, t, x['period']);
      db['seq']['inv'] = (db['seq']['inv'] as int) - 1;
      for (final k in ['elecMode', 'elecFlat', 'elecPrice', 'elecOld', 'elecNew', 'water', 'wifi', 'others']) {
        x[k] = n[k];
      }
      x.addAll({'propId': t['propId'], 'roomId': t['roomId'], 'box': t['box'], 'rent': t['price']});
    }
    final to = placeLabel(t['roomId'], t['box']);
    notify('tenant', 'Đổi phòng', '${t['name']}: $from → $to.', {'kind': 'tenant', 'id': t['id']}, t['propId'], t['id']);
    tnotify(t['id'], 'announce', 'Thông tin phòng đã thay đổi', 'Bạn đã được chuyển sang $to từ ngày ${fmtDate(fm.s('date'))}. Giá thuê mới ${money(t['price'])}/tháng.');
    sysMsg(t['id'], 'Chuyển phòng: $from → $to.');
    Navigator.pop(context);
    commit();
    toast('Đã đổi phòng cho ${t['name']}');
  }

  Widget steps() => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(children: [
          for (var i = 1; i <= 2; i++) Expanded(child: Container(height: 4, margin: const EdgeInsets.only(right: 6), decoration: BoxDecoration(color: step >= i ? C.pri : C.line, borderRadius: BorderRadius.circular(2)))),
        ]),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: fm,
        builder: (_, _) {
          final f = fm.f;
          if (step == 1) {
            final units = freeUnits(f['propId'], t['id']).where((u) => !(u['roomId'] == t['roomId'] && (u['box'] ?? '') == (t['box'] ?? ''))).toList();
            final sel = fm.s('unit');
            return Scr(
              title: 'Đổi phòng',
              sub: t['name'],
              body: [
                steps(),
                Note('', child: Text.rich(TextSpan(style: const TextStyle(fontSize: 12.5, color: C.ink2), children: [
                  const TextSpan(text: 'Hiện tại: '),
                  TextSpan(text: placeLabel(t['roomId'], t['box']), style: const TextStyle(fontWeight: FontWeight.w700)),
                  TextSpan(text: ' · ${money(t['price'])}/tháng · cọc ${money(t['deposit'])}'),
                ]))),
                FSelect(fm, 'propId', 'Nhà mới', propOpts(), req: true, onChanged: (_) => fm.f['unit'] = ''),
                FSelect(fm, 'unit', isBoxProp(f['propId']) ? 'Phòng · Box' : 'Phòng',
                    [for (final u in units) ('${u['roomId']}|${u['box'] ?? ''}', '${unitFull(u['roomId'], u['box'])} — giá niêm yết ${moneyShort(room(u['roomId'])!['price'])}')],
                    req: true, ph: units.isNotEmpty ? 'Chọn phòng còn trống' : 'Không còn phòng trống'),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: FText(fm, 'price', 'Giá thuê mới', req: true, money: true, ph: sel.isNotEmpty ? fmtNum(room(sel.split('|')[0])!['price']) : null)),
                  const SizedBox(width: 8),
                  Expanded(child: FText(fm, 'deposit', 'Tiền cọc mới', req: true, money: true)),
                ]),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: FSelect(fm, 'months', 'Thời hạn hợp đồng', monthOptsC, req: true)),
                  const SizedBox(width: 8),
                  Expanded(child: FDate(fm, 'date', 'Ngày chuyển', req: true)),
                ]),
                FText(fm, 'note', 'Ghi chú', lines: 3, ph: 'Lý do đổi phòng, thỏa thuận về cọc…'),
              ],
              footer: ActionBar(children: [Btn('Hủy', () => Navigator.pop(context)), Btn.pri('Tiếp tục xem lại', next)]),
            );
          }
          final up = fm.s('unit').split('|');
          final rid = up[0], box = up[1].isEmpty ? null : up[1];
          final np = fm.m('price'), nd = fm.m('deposit');
          final od = toNum(t['deposit']);
          final pend = L('invoices').where((x) => x['tenantId'] == t['id'] && ['draft', 'scheduled'].contains(x['status'])).length;
          Widget arrow(String a, String b) => Text.rich(TextSpan(style: const TextStyle(fontSize: 13.5), children: [TextSpan(text: '$a → '), TextSpan(text: b, style: const TextStyle(fontWeight: FontWeight.w700))]), textAlign: TextAlign.right);
          return Scr(
            title: 'Đổi phòng',
            sub: t['name'],
            body: [
              steps(),
              const Text('Xem lại trước khi xác nhận', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const Gap(10),
              CardBox(
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Từ', style: tS), Text(placeLabel(t['roomId'], t['box']), style: tT)])),
                  const SizedBox(width: 8),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Đến', style: tS), Text(placeLabel(rid, box), style: tT.copyWith(color: C.pri))])),
                ]),
              ),
              const Gap(10),
              KVList([
                KVRow('Giá thuê', null, vw: arrow(money(t['price']), money(np))),
                KVRow('Tiền cọc', null, vw: arrow(money(od), money(nd))),
                if (nd != od) KVRow('Chênh lệch cọc', '${nd > od ? 'Khách đóng thêm ' : 'Hoàn lại khách '}${money((nd - od).abs())}', color: nd > od ? C.red : C.pri),
                KVRow('Hợp đồng mới', '${fm.s('months')} tháng · ${fmtDate(fm.s('date'))} → ${fmtDate(addMonths(fm.s('date'), int.parse(fm.s('months'))))}'),
                if (fm.s('note').isNotEmpty) KVRow('Ghi chú', fm.s('note')),
              ]),
              const Sec('Hệ thống sẽ cập nhật'),
              CardBox(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final s in [
                    '• ${unitFull(t['roomId'], t['box'])} chuyển sang trạng thái trống',
                    '• ${unitFull(rid, box)} chuyển sang có người ở',
                    '• Hồ sơ, hợp đồng và tỉ lệ lấp đầy được cập nhật',
                    if (pend > 0) '• $pend hóa đơn chưa gửi sẽ chuyển sang phòng mới với giá mới',
                    '• Khách nhận thông báo đổi phòng',
                  ])
                    Padding(padding: const EdgeInsets.only(bottom: 3), child: Text(s, style: const TextStyle(fontSize: 13))),
                ]),
              ),
            ],
            footer: ActionBar(children: [Btn('Hủy', () => setState(() => step = 1)), Btn.pri('Xác nhận đổi phòng', confirm)]),
          );
        },
      );
}
