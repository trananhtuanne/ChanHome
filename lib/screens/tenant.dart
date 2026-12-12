// Ứng dụng khách thuê – chuyển từ 10_tenant.js.
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/util.dart';
import '../core/vietqr.dart';
import '../data/store.dart';
import '../ui/bank_apps.dart';
import '../ui/images.dart';
import '../ui/widgets.dart';
import 'search.dart';
import 'auth.dart';
import 'chat.dart';
import 'owner_invoices.dart';
import 'owner_overview.dart' show InvHead, AnonReportBlock;
import 'storage.dart' show videoChip;
import '../core/i18n.dart';
import '../data/fees.dart';
import '../data/renewal.dart';
import 'owner_tenants.dart' show copyText;

const tnIcon = <String, (String, String, String)>{
  'renew': ('file', 'amber', 'Hợp đồng'),
  'invoice': ('receipt', 'blue', 'Hóa đơn'),
  'reminder': ('bell', 'red', 'Nhắc thanh toán'),
  'announce': ('mega', 'green', 'Thông báo'),
  'maint': ('wrench', 'amber', 'Bảo trì'),
  'anon': ('mask', 'violet', 'Nhắc nhở ẩn danh'),
  'chat': ('chat', 'blue', 'Tin nhắn'),
};

List<J> myNotifs() {
  final t = me()!;
  return L('tnotifs').where((n) => n['tenantId'] == t['id']).toList()..sort((a, b) => (b['time'] as String).compareTo(a['time']));
}

String tnAction(J n) {
  final r = n['ref'] ?? {};
  if (r['kind'] == 'invoice') {
    final x = invoice(r['id']);
    return x != null && x['status'] == 'sent' ? 'Xem & thanh toán' : 'Xem hóa đơn';
  }
  if (r['kind'] == 'maint' || r['kind'] == 'complaint') return 'Xem yêu cầu';
  if (r['kind'] == 'chat') return 'Mở tin nhắn';
  if (r['kind'] == 'violation') return 'Xem vi phạm';
  return 'Xem chi tiết';
}

/* ---------- thông báo ---------- */
class TNotifsScreen extends StatefulWidget {
  const TNotifsScreen({super.key});
  @override
  State<TNotifsScreen> createState() => _TNotifsState();
}

class _TNotifsState extends State<TNotifsScreen> with Watch {
  String nf = 'all';

  void open(J n) => openTenantNotif(context, n);

  @override
  Widget build(BuildContext context) {
    final t = me()!;
    final all = myNotifs();
    final list = all.where((n) {
      final ty = n['type'];
      return switch (nf) {
        'all' => true,
        'unread' => n['read'] != true,
        'invoice' => ['invoice', 'reminder'].contains(ty),
        'other' => ['announce', 'anon', 'chat', 'renew'].contains(ty),
        _ => ty == nf,
      };
    }).toList();
    final unpaid = L('invoices').where((x) => x['tenantId'] == t['id'] && x['status'] == 'sent').toList();
    final od = unpaid.where(isOverdue).toList();
    return Scr(
      title: 'Thông báo',
      logo: true,
      gbar: const GlobalSearchBar(),
      sub: '${t['name']} · ${placeLabel(t['roomId'], t['box'])}',
      actions: [
        if (all.any((n) => n['read'] != true))
          TextButton(
            onPressed: () {
              for (final n in all) {
                n['read'] = true;
              }
              commit();
            },
            child: const T('Đọc tất cả', style: TextStyle(color: C.pri, fontWeight: FontWeight.w600, fontSize: 12.5)),
          ),
      ],
      body: [
        if (unpaid.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Material(
              color: od.isNotEmpty ? C.redSoft : C.surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: BorderSide(color: od.isNotEmpty ? const Color(0xFFEFC6C1) : C.line)),
              child: InkWell(
                borderRadius: BorderRadius.circular(radius),
                onTap: () => goTab('t_invoices'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(children: [
                    IconChip('receipt', od.isNotEmpty ? 'red' : 'amber'),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        T(od.isNotEmpty ? 'Bạn có hóa đơn quá hạn' : 'Hóa đơn chờ thanh toán', style: const TextStyle(fontWeight: FontWeight.w700)),
                        T('${unpaid.length} hóa đơn · ${money(sumOf(unpaid, invTotal))}', style: tS),
                      ]),
                    ),
                    const Icon(Icons.chevron_right, color: C.ink3),
                  ]),
                ),
              ),
            ),
          ),
        ChipsBar(nf, [('all', 'Tất cả'), ('unread', 'Chưa đọc (${all.where((n) => n['read'] != true).length})'), ('invoice', 'Hóa đơn'), ('maint', 'Bảo trì'), ('other', 'Thông báo khác')], (v) => setState(() => nf = v)),
        if (list.isEmpty)
          const Empty('bell', 'Không có thông báo')
        else
          ListBox([
            for (final n in list)
              () {
                final ti = tnIcon[n['type']] ?? tnIcon['announce']!;
                final unread = n['read'] != true;
                return RowItem(
                  bg: unread ? const Color(0xFFFBFDFB) : null,
                  leading: IconChip(ti.$1, ti.$2),
                  title: '',
                  titleW: T('${ti.$3} · ${relTime(n['time'])}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: C.ink2)),
                  subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      if (unread) Container(width: 8, height: 8, margin: const EdgeInsets.only(right: 6), decoration: const BoxDecoration(color: C.pri, shape: BoxShape.circle)),
                      Expanded(child: T(n['title'] ?? '', style: tT)),
                    ]),
                    T(n['content'] ?? '', style: const TextStyle(fontSize: 12.5, color: C.ink2)),
                    const SizedBox(height: 3),
                    T('${tnAction(n)} ›', style: const TextStyle(fontSize: 12.5, color: C.pri, fontWeight: FontWeight.w600)),
                  ]),
                  onTap: () => open(n),
                );
              }(),
          ]),
      ],
    );
  }
}

/// Mở một thông báo của khách (dùng ở danh sách và tìm kiếm).
void openTenantNotif(BuildContext context, J n) {
  n['read'] = true;
  commit();
  final r = n['ref'] ?? {};
  if (r['kind'] == 'invoice' && invoice(r['id']) != null) return goTab('t_invoices', w: TInvoiceScreen(r['id']));
  if (r['kind'] == 'maint') return goTab('t_requests', w: TRequestScreen(id: r['id']));
  if (r['kind'] == 'complaint') return goTab('t_requests', w: TRequestScreen(cid: r['id']));
  if (r['kind'] == 'chat') {
    TChatScreen.req.value = 'admin';
    return goTab('t_chat', reset: true);
  }
  if (r['kind'] == 'violation') {
    TProfileScreen.req.value = 'viol';
    return goTab('t_profile', reset: true);
  }
  nav(context, TNotifDetailScreen(n['id']));
}

class TNotifDetailScreen extends StatefulWidget {
  const TNotifDetailScreen(this.id, {super.key});
  final String id;
  @override
  State<TNotifDetailScreen> createState() => _TNotifDetailState();
}

class _TNotifDetailState extends State<TNotifDetailScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final n = L('tnotifs').firstWhere((x) => x['id'] == widget.id);
    if (n['type'] == 'renew') return Scr(title: 'Thông báo', body: renewDetail(context, n));
    final ti = tnIcon[n['type']] ?? tnIcon['announce']!;
    final a = n['ref']?['kind'] == 'anon' ? L('anon').cast<J?>().firstWhere((x) => x!['id'] == n['ref']['id'], orElse: () => null) : null;
    return Scr(title: 'Thông báo', body: [
      CardBox(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            IconChip(ti.$1, ti.$2),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [T('${ti.$3} · ${fmtDT(n['time'])}', style: tS), T(n['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))])),
          ]),
          const Gap(10),
          T(n['content'] ?? '', style: const TextStyle(fontSize: 13.5)),
        ]),
      ),
      if (n['type'] == 'anon') ...[
        if (a != null && ((a['imgs'] as List?) ?? const []).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: ThumbRow(a['imgs'])),
        const Gap(12),
        const AlertBox('Nhắc nhở này được gửi ẩn danh bởi một bạn cùng phòng. Nếu thấy không đúng, đã khắc phục hoặc cần hỗ trợ, bạn có thể báo cáo cho chủ nhà, kèm ảnh nếu muốn.'),
        if (a != null) ...[
          AnonReportBlock(a),
          const Gap(10),
          Btn.pri(a['report'] != null ? 'Sửa báo cáo gửi chủ nhà' : 'Báo cáo chủ nhà', () => anonReportSheet(context, a), block: true),
        ],
      ],
      if (n['type'] == 'announce' && n['ref']?['kind'] == 'broadcast') const Padding(padding: EdgeInsets.only(top: 10), child: T('Gửi bởi chủ nhà.', style: tS)),
    ]);
  }
}

/// Chi tiết thông báo gia hạn hợp đồng (renewDetail).
List<Widget> renewDetail(BuildContext context, J n) {
  final t = me()!;
  final r0 = t['renewal'] as Map?;
  final r = r0 != null && r0['end'] == n['ref']?['end'] ? r0 : null;
  Widget term([Map? r]) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Sec('Thời hạn hợp đồng'),
        KVList([
          KVRow('Bắt đầu', fmtDate(t['moveIn'])),
          KVRow('Hết hạn', fmtDate(r != null ? r['end'] : contractEnd(t))),
          if (r != null && r['status'] == 'pending') ...[
            KVRow('Ngày tự động gia hạn', fmtDate(renewDate(r['end'])), bold: true),
            KVRow('Nếu gia hạn, hết hạn mới', fmtDate(addMonths(contractEnd(t), renewMonths))),
          ],
          if (r != null && r['newEnd'] != null) KVRow('Hết hạn mới', fmtDate(r['newEnd']), bold: true),
        ]),
      ]);
  if (r == null || n['ref']?['done'] == true) {
    return [CardBox(child: T(n['content'] ?? '')), term()];
  }
  final pending = r['status'] == 'pending';
  return [
    CardBox(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        T(fmtDT(n['time']), style: tS),
        T(n['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        const Gap(6),
        T(renewContent(t)),
      ]),
    ),
    term(r),
    const Sec('Tiền thuê và chi phí liên quan'),
    KVList([for (final c in renewalCosts(t)) KVRow(c.$1, c.$2)]),
    if (pending) ...[
      const Sec('Lựa chọn của bạn'),
      Btn.pri('Chủ động gia hạn', () => _renewChoose(context, t, 'renewed'), block: true),
      const Gap(8),
      Btn('Từ chối gia hạn', () => _renewChoose(context, t, 'declined'), block: true),
      const Gap(8),
      Btn('Để sau', () => Navigator.pop(context), block: true),
      const Gap(8),
      T('Nếu không chọn, hợp đồng sẽ tự động gia hạn thêm $renewMonths tháng vào ngày ${fmtDate(renewDate(r['end']))}.', style: tS),
    ] else ...[
      const Gap(12),
      AlertBox(renewContent(t), kind: r['status'] == 'declined' ? 'warn' : 'ok'),
    ],
  ];
}

Future<void> _renewChoose(BuildContext context, J t, String v) async {
  final r = t['renewal'];
  if (r == null || r['status'] != 'pending') return;
  final ok = v == 'renewed';
  if (!await confirmBox(context,
      title: ok ? 'Gia hạn hợp đồng?' : 'Từ chối gia hạn?',
      msg: ok
          ? 'Hợp đồng sẽ được gia hạn thêm $renewMonths tháng, đến ngày ${fmtDate(addMonths(contractEnd(t), renewMonths))}. Chủ nhà sẽ nhận được thông báo.'
          : 'Hợp đồng sẽ kết thúc ngày ${fmtDate(r['end'])} và bạn sẽ trả phòng vào ngày này. Chủ nhà sẽ nhận được thông báo.',
      ok: ok ? 'Gia hạn' : 'Từ chối gia hạn',
      danger: !ok)) {
    return;
  }
  renewApply(t, v);
  commit();
  toast(ok ? 'Đã gia hạn hợp đồng' : 'Đã gửi từ chối gia hạn cho chủ nhà');
}

/// Báo cáo chủ nhà về nhắc nhở ẩn danh nhận được.
Future<void> anonReportSheet(BuildContext context, J a) async {
  final r = (a['report'] as Map?) ?? {};
  final fm = FormCtl({'type': r['type'] ?? '', 'content': r['content'] ?? '', 'imgs': List.of((r['imgs'] as List?) ?? const [])});
  final c = '${a['content']}';
  await openSheet(
    context,
    title: 'Báo cáo chủ nhà',
    body: (ctx, setS) => [
      Note('${tr('Về nhắc nhở')}: “${c.length > 90 ? '${c.substring(0, 90)}…' : c}”'),
      FChips(fm, 'type', 'Bạn muốn báo cáo', anonReportTypes, req: true),
      FText(fm, 'content', 'Nội dung', lines: 3, ph: 'VD: Mình đã dọn đồ ở lối đi rồi, gửi ảnh để chủ nhà xem.'),
      Field(
        label: 'Ảnh (không bắt buộc)',
        child: ThumbRow(fm.f['imgs'], onAdd: () async {
          final got = await pickImages(ctx);
          if (got.isNotEmpty) setS(() => (fm.f['imgs'] as List).addAll(got));
        }, onRemove: (i) => setS(() => (fm.f['imgs'] as List).removeAt(i))),
      ),
      const T('Chỉ chủ nhà xem được báo cáo này. Người gửi nhắc nhở không nhận được.', style: tS),
    ],
    footer: (ctx, _) => [
      Btn('Hủy', () => Navigator.pop(ctx)),
      Btn.pri('Gửi báo cáo', () {
        if (!fm.validate([('type', 'Chọn loại báo cáo', null), ('content', 'Vui lòng ghi rõ nội dung (ít nhất 5 ký tự)', (v) => fm.f['type'] != 'other' || '$v'.trim().length >= 5)])) return;
        final t = me()!;
        final upd = a['report'] != null;
        a['report'] = {'type': fm.f['type'], 'content': fm.s('content'), 'imgs': List.of(fm.f['imgs']), 'time': nowStr(), 'seenAt': null};
        notify('anon', 'Báo cáo từ nhắc nhở ẩn danh', '${t['name']} (${placeLabel(t['roomId'], t['box'])}) ${upd ? 'cập nhật' : 'gửi'} báo cáo: ${anonRepLabel(fm.f['type']).toLowerCase()}${(fm.f['imgs'] as List).isNotEmpty ? ' · ${(fm.f['imgs'] as List).length} ảnh' : ''}.', {'kind': 'anon', 'id': a['id']}, t['propId'], t['id']);
        Navigator.pop(ctx);
        commit();
        toast('Đã gửi báo cáo cho chủ nhà');
      }),
    ],
  );
  fm.dispose();
}

/// Khách đã xem hóa đơn (chủ nhà thấy "Đã xem").
void markInvViewed(J x) {
  if (x['tenantId'] == me()?['id'] && x['viewedAt'] == null && ['sent', 'paid'].contains(x['status'])) {
    x['viewedAt'] = nowStr();
    Store.i.saveNow();
  }
}

/// Hệ thống "đọc biến động số dư" và tự khớp với hóa đơn (17_banksim).
void autoReconcile(String id, [String? fromBank]) {
  final x = invoice(id);
  if (x == null || x['status'] != 'sent') return;
  final t = tenant(x['tenantId']);
  final amount = invTotal(x), content = invContent(x);
  final match = L('invoices').cast<J?>().firstWhere((i) => i!['status'] == 'sent' && invContent(i) == content && invTotal(i) == amount, orElse: () => null);
  if (match == null) {
    notify('payment', 'Giao dịch chưa khớp', 'Nhận ${money(amount)} nội dung "$content" nhưng không khớp hóa đơn nào. Vui lòng đối soát thủ công.', null, x['propId'], x['tenantId']);
    commit();
    return;
  }
  payInvoice(match['id'], 'transfer', nowStr(), false);
  match['autoMatched'] = true;
  match['txn'] = {'at': nowStr(), 'amount': amount, 'content': content, 'fromBank': fromBank ?? '', 'fromName': t?['name'] ?? ''};
  notify('payment', 'Tự động đối soát', 'Biến động số dư +${money(amount)} · "$content" đã tự khớp với hóa đơn ${match['code']} (${t?['name'] ?? ''} · ${placeLabel(match['roomId'], match['box'])}). Hóa đơn chuyển sang Đã thanh toán.', {'kind': 'invoice', 'id': match['id']}, match['propId'], match['tenantId']);
  commit();
  toast('Hệ thống đã tự động xác nhận thanh toán');
}

/* ---------- hóa đơn ---------- */
class TInvoicesScreen extends StatefulWidget {
  const TInvoicesScreen({super.key});
  static final req = ValueNotifier<String?>(null);
  @override
  State<TInvoicesScreen> createState() => _TInvoicesState();
}

class _TInvoicesState extends State<TInvoicesScreen> with Watch {
  String itab = 'unpaid';

  @override
  void initState() {
    super.initState();
    TInvoicesScreen.req.addListener(_r);
  }

  void _r() {
    if (TInvoicesScreen.req.value == null) return;
    setState(() => itab = TInvoicesScreen.req.value!);
    TInvoicesScreen.req.value = null;
  }

  @override
  void dispose() {
    TInvoicesScreen.req.removeListener(_r);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = me()!;
    final unpaid = L('invoices').where((x) => x['tenantId'] == t['id'] && x['status'] == 'sent').toList()..sort((a, b) => (a['due'] as String).compareTo(b['due']));
    unpaid.forEach(markInvViewed);
    final tabs = TabsBar(itab, [('unpaid', 'Chưa thanh toán', unpaid.length), ('paid', 'Đã thanh toán', null)], (v) => setState(() => itab = v));
    if (itab == 'unpaid') {
      return Scr(title: 'Hóa đơn', logo: true, gbar: const GlobalSearchBar(), tabs: tabs, body: [
        if (unpaid.isEmpty) const Empty('check', 'Bạn không có hóa đơn cần thanh toán', 'Hóa đơn mới sẽ xuất hiện tại đây khi chủ nhà gửi.'),
        for (final x in unpaid)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: C.surface, border: Border.all(color: C.line), borderRadius: BorderRadius.circular(radius)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              InvHead(
                'Kỳ ${fmtYM(x['period'])} · ${x['code']}',
                money(invTotal(x)),
                'Hạn thanh toán: ${fmtDate(x['due'])}',
                Padding(padding: const EdgeInsets.only(top: 6), child: isOverdue(x) ? Bdg('Quá hạn ${daysBetween(x['due'], today())} ngày', 'red') : const Bdg('Chờ thanh toán', 'amber')),
                isOverdue(x),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  InvLines(x),
                  const Sec('Mã QR thanh toán'),
                  QrBlock(x),
                  const Gap(12),
                  Btn.pri('Thanh toán ${money(invTotal(x))}', () => nav(context, TPayScreen(x['id'])), icon: 'cash', block: true),
                ]),
              ),
            ]),
          ),
      ]);
    }
    final list = L('invoices').where((x) => x['tenantId'] == t['id'] && x['status'] == 'paid').toList()..sort((a, b) => (b['period'] as String).compareTo(a['period']));
    return Scr(title: 'Hóa đơn', logo: true, gbar: const GlobalSearchBar(), tabs: tabs, body: [
      if (list.isEmpty)
        const Empty('receipt', 'Chưa có lịch sử thanh toán')
      else ...[
        PillSum([('Đã thanh toán ${list.length} hóa đơn', money(sumOf(list, invTotal)), C.pri)]),
        ListBox([
          for (final x in list)
            RowItem(
              leading: const IconChip('check', 'green'),
              title: 'Tháng ${fmtYM(x['period'])}',
              sub: '${fmtDT(x['paidAt'])} · ${methodLabel(x['method'])}',
              trailing: Amt(invTotal(x)),
              chev: true,
              onTap: () => nav(context, TInvoiceScreen(x['id'])),
            ),
        ]),
      ],
    ]);
  }
}

class TInvoiceScreen extends StatefulWidget {
  const TInvoiceScreen(this.id, {super.key});
  final String id;
  @override
  State<TInvoiceScreen> createState() => _TInvoiceState();
}

class _TInvoiceState extends State<TInvoiceScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final x = invoice(widget.id)!;
    if (x['tenantId'] != me()?['id']) return const Scr(title: 'Chi tiết hóa đơn', body: [Empty('shield', 'Không có quyền xem')]);
    markInvViewed(x);
    return Scr(
      title: 'Chi tiết hóa đơn',
      sub: x['code'],
      body: invView(context, x, 'tenant'),
      footer: x['status'] == 'sent' ? ActionBar(children: [Btn.pri('Thanh toán ${money(invTotal(x))}', () => nav(context, TPayScreen(x['id'])), icon: 'cash', block: true)]) : null,
    );
  }
}

class TPayScreen extends StatefulWidget {
  const TPayScreen(this.id, {super.key});
  final String id;
  @override
  State<TPayScreen> createState() => _TPayState();
}

class _TPayState extends State<TPayScreen> with Watch {
  bool checking = false;

  void paid() {
    setState(() => checking = true);
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => checking = false);
      autoReconcile(widget.id, me()?['payBank']);
    });
  }

  @override
  Widget build(BuildContext context) {
    final x = invoice(widget.id)!;
    final b = invBank(x);
    final sub = 'Hóa đơn ${fmtYM(x['period'])}';
    if (x['status'] == 'paid') {
      return Scr(title: 'Thanh toán', sub: sub, body: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 10),
          child: Column(children: [
            Container(width: 64, height: 64, decoration: const BoxDecoration(color: C.priSoft, shape: BoxShape.circle), child: const Icon(Icons.check, color: C.pri, size: 32)),
            const Gap(12),
            const T('Thanh toán thành công', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const Gap(4),
            T('${money(invTotal(x))} · ${fmtDT(x['paidAt'])}', style: const TextStyle(color: C.ink3)),
            T('${methodLabel(x['method'])} · ${x['code']}', style: tS),
            if (x['autoMatched'] == true) const Padding(padding: EdgeInsets.only(top: 8), child: T('Giao dịch đã khớp với hóa đơn', style: TextStyle(fontSize: 12.5, color: C.pri, fontWeight: FontWeight.w600))),
          ]),
        ),
        Btn('Về danh sách hóa đơn', () {
          TInvoicesScreen.req.value = 'paid';
          Navigator.of(context).popUntil((r) => r.isFirst);
        }, block: true),
      ]);
    }
    if (checking) {
      return const Scr(title: 'Thanh toán', body: [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 50),
          child: Column(children: [
            SizedBox(width: 40, height: 40, child: CircularProgressIndicator(color: C.pri, strokeWidth: 3)),
            Gap(14),
            T('Đang chờ ngân hàng xác nhận…', style: TextStyle(fontWeight: FontWeight.w700)),
            T('Hệ thống đang rà soát biến động số dư và tự khớp với hóa đơn của bạn', style: tS, textAlign: TextAlign.center),
          ]),
        ),
      ]);
    }
    return Scr(
      title: 'Thanh toán',
      sub: sub,
      body: [
        InvHead('Số tiền cần thanh toán', money(invTotal(x)), 'Hạn ${fmtDate(x['due'])}'),
        const Gap(12),
        CardBox(child: Column(children: [QrBox(invQR(x), size: 210), const Gap(8), const T('Mã VietQR — quét bằng ứng dụng ngân hàng bất kỳ', style: tS, textAlign: TextAlign.center)])),
        if (b != null) ...[
          const Gap(12),
          KVList([
            KVRow('Ngân hàng', bankBy(b['bank']).name),
            KVRow('Số tài khoản', null, vw: Row(mainAxisSize: MainAxisSize.min, children: [T(b['number'], style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)), const SizedBox(width: 8), Lnk('Sao chép', () => copyText(b['number']))])),
            KVRow('Chủ tài khoản', b['holder']),
            KVRow('Số tiền', null, vw: Row(mainAxisSize: MainAxisSize.min, children: [T(money(invTotal(x)), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)), const SizedBox(width: 8), Lnk('Sao chép', () => copyText('${invTotal(x).round()}'))])),
            KVRow('Nội dung', null, vw: Row(mainAxisSize: MainAxisSize.min, children: [Flexible(child: T(invContent(x), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700))), const SizedBox(width: 8), Lnk('Sao chép', () => copyText(invContent(x)))])),
          ]),
        ],
        const Sec('Hướng dẫn'),
        const Timeline([
          ('', 'Mở ứng dụng ngân hàng trên điện thoại, chọn Quét QR.'),
          ('', 'Quét mã ở trên — số tiền và nội dung được điền sẵn. Nếu chuyển thủ công, nhập đúng nội dung để hệ thống tự đối soát.'),
          ('', 'Xác nhận chuyển khoản, sau đó bấm “Tôi đã chuyển khoản”.'),
        ]),
        const Gap(10),
        const T('Muốn trả tiền mặt? Liên hệ chủ nhà, chủ nhà sẽ xác nhận trên hệ thống.', style: tS),
      ],
      footer: x['status'] == 'sent'
          ? Container(
              decoration: const BoxDecoration(color: C.surface, border: Border(top: BorderSide(color: C.line))),
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Btn.pri('Mở app ngân hàng để thanh toán', () => openBankAppSheet(context, x), icon: 'bank', block: true),
                const Gap(8),
                Btn('Tôi đã chuyển khoản', paid, icon: 'check', block: true),
              ]),
            )
          : null,
    );
  }
}

/* ---------- chat ---------- */
bool anonAvailable(J t) => roomAnon(room(t['roomId'])) && tenantsInRoom(t['roomId']).length > 1;

class TChatScreen extends StatefulWidget {
  const TChatScreen({super.key});
  static final req = ValueNotifier<String?>(null);
  @override
  State<TChatScreen> createState() => _TChatState();
}

class _TChatState extends State<TChatScreen> with Watch {
  String cs = 'admin';
  final fm = FormCtl({'to': '', 'content': ''});

  @override
  void initState() {
    super.initState();
    TChatScreen.req.addListener(_r);
  }

  void _r() {
    if (TChatScreen.req.value == null) return;
    setState(() => cs = TChatScreen.req.value!);
    TChatScreen.req.value = null;
  }

  @override
  void dispose() {
    TChatScreen.req.removeListener(_r);
    fm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = me()!;
    final sleep = prop(t['propId'])!['type'] == 'sleepbox';
    final mode = sleep ? cs : 'admin';
    final tabs = sleep ? TabsBar(mode, const [('admin', 'Chat với Admin', null), ('anon', 'Nhắc nhở ẩn danh', null)], (v) => setState(() => cs = v)) : null;
    final title = 'Chat', sub = 'Chủ nhà: ${db['owner']['name']}';
    if (mode == 'admin') return Scr(title: title, sub: sub, logo: true, gbar: const GlobalSearchBar(), tabs: tabs, child: ChatPane(tid: t['id'], viewer: 'tenant'));
    if (!anonAvailable(t)) {
      return Scr(title: title, sub: sub, logo: true, gbar: const GlobalSearchBar(), tabs: tabs, body: [
        Empty('mask', 'Tính năng chưa được bật', prop(t['propId'])!['anonEnabled'] == true ? 'Phòng của bạn hiện chỉ có một người ở.' : 'Chủ nhà chưa bật nhắc nhở ẩn danh cho nhà này.'),
      ]);
    }
    final mates = tenantsInRoom(t['roomId']).where((x) => x['id'] != t['id']).toList();
    final sent = L('anon').where((a) => a['fromTenantId'] == t['id']).toList()..sort((a, b) => (b['time'] as String).compareTo(a['time']));
    final got = L('anon').where((a) => a['toTenantId'] == t['id']).toList()..sort((a, b) => (b['time'] as String).compareTo(a['time']));
    const quick = ['Bạn ơi nói chuyện điện thoại nhỏ lại sau 23h giúp mình nhé.', 'Nhớ tắt đèn đọc sách khi mọi người đi ngủ nha.', 'Bạn ơi dọn giúp đồ cá nhân ở lối đi chung nhé.', 'Nhớ đóng cửa phòng khi ra ngoài nha, cảm ơn bạn!'];
    return Scr(title: title, sub: sub, logo: true, gbar: const GlobalSearchBar(), tabs: tabs, body: [
      AlertBox('', child: Text.rich(TextSpan(style: const TextStyle(fontSize: 13, color: C.blue), children: [
        const TextSpan(text: 'Gửi lời nhắc lịch sự tới bạn cùng phòng mà không lộ danh tính. Người nhận '),
        const TextSpan(text: 'không biết', style: TextStyle(fontWeight: FontWeight.w700)),
        const TextSpan(text: ' ai gửi. Chủ nhà có thể xem để hỗ trợ khi cần.'),
      ]))),
      FChips(fm, 'to', 'Gửi tới box', [for (final m in mates) (m['id'] as String, 'Box ${m['box']}')], req: true),
      Field(
        label: 'Gợi ý nhanh',
        child: Wrap(spacing: 6, runSpacing: 6, children: [for (final s in quick) ChipX('${s.substring(0, 28)}…', false, () => fm.set('content', s))]),
      ),
      FText(fm, 'content', 'Nội dung nhắc nhở', req: true, lines: 3, ph: 'Viết lời nhắc lịch sự, tôn trọng'),
      Field(
        label: 'Ảnh minh họa (không bắt buộc)',
        child: ThumbRow(fm.f['imgs'] ?? (fm.f['imgs'] = <dynamic>[]), onAdd: () async {
          final got = await pickImages(context);
          if (got.isNotEmpty) setState(() => (fm.f['imgs'] as List).addAll(got));
        }, onRemove: (i) => setState(() => (fm.f['imgs'] as List).removeAt(i))),
      ),
      Btn.pri('Gửi ẩn danh', () => _send(t), icon: 'send', block: true),
      Sec('Bạn đã nhận (${got.length})'),
      if (got.isEmpty)
        const CardBox(child: T('Chưa có nhắc nhở nào.', style: tS))
      else
        ListBox([
          for (final a in got)
            RowItem(
              leading: const IconChip('mask', 'violet'),
              title: '',
              titleW: T('Từ một bạn cùng phòng · ${relTime(a['time'])}', style: tS),
              subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(a['content'], style: const TextStyle(fontSize: 13.5)),
                if (((a['imgs'] as List?) ?? const []).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: ThumbRow(a['imgs'])),
                AnonReportBlock(a),
                const Gap(8),
                Btn(a['report'] != null ? 'Sửa báo cáo' : 'Báo cáo chủ nhà', () => anonReportSheet(context, a), icon: 'alert', sm: true),
              ]),
            ),
        ]),
      Sec('Bạn đã gửi (${sent.length})'),
      if (sent.isEmpty)
        const CardBox(child: T('Bạn chưa gửi nhắc nhở nào.', style: tS))
      else
        ListBox([
          for (final a in sent)
            RowItem(
              leading: const IconChip('send', 'blue'),
              title: '',
              titleW: T('Tới Box ${tenant(a['toTenantId'])?['box'] ?? ''} · ${relTime(a['time'])}', style: tS),
              subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T(a['content'], style: const TextStyle(fontSize: 13.5)),
                if (((a['imgs'] as List?) ?? const []).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: ThumbRow(a['imgs'])),
              ]),
            ),
        ]),
    ]);
  }

  Future<void> _send(J t) async {
    if (!fm.validate([('to', 'Chọn box nhận nhắc nhở', null), ('content', 'Nhập nội dung (ít nhất 10 ký tự)', (v) => v != null && v.toString().trim().length >= 10)])) return;
    final to = tenant(fm.s('to'))!;
    if (!await confirmBox(context, title: 'Gửi nhắc nhở ẩn danh?', msg: 'Gửi tới Box ${to['box']}. Người nhận sẽ không biết bạn là người gửi.', ok: 'Gửi')) return;
    final a = {'id': uid('an'), 'propId': t['propId'], 'roomId': t['roomId'], 'fromTenantId': t['id'], 'toTenantId': to['id'], 'content': fm.s('content'), 'imgs': List.of((fm.f['imgs'] as List?) ?? const []), 'time': nowStr()};
    (db['anon'] as List).add(a);
    tnotify(to['id'], 'anon', 'Nhắc nhở từ bạn cùng phòng', a['content']!, {'kind': 'anon', 'id': a['id']});
    notify('anon', 'Nhắc nhở ẩn danh', 'Có nhắc nhở ẩn danh mới trong ${propName(t['propId'])} ${room(t['roomId'])!['code']} gửi tới Box ${to['box']}.', {'kind': 'anon', 'id': a['id']}, t['propId'], to['id']);
    fm.set('to', '');
    fm.set('content', '');
    fm.f['imgs'] = <dynamic>[];
    commit();
    toast('Đã gửi ẩn danh');
  }
}

/* ---------- yêu cầu ---------- */
class TRequestsScreen extends StatefulWidget {
  const TRequestsScreen({super.key});
  @override
  State<TRequestsScreen> createState() => _TRequestsState();
}

class _TRequestsState extends State<TRequestsScreen> with Watch {
  String rf = 'all';
  @override
  Widget build(BuildContext context) {
    final t = me()!;
    final items = <(String, J)>[
      for (final m in L('maint').where((m) => m['tenantId'] == t['id'])) ('m', m),
      for (final c in L('complaints').where((c) => c['tenantId'] == t['id'])) ('c', c),
    ].where((e) => rf == 'all' || e.$2['status'] == rf).toList()
      ..sort((a, b) {
        final da = a.$2['status'] == 'done' ? 1 : 0, dbb = b.$2['status'] == 'done' ? 1 : 0;
        return da != dbb ? da - dbb : (b.$2['date'] as String).compareTo(a.$2['date']);
      });
    return Scr(title: 'Yêu cầu', sub: 'Sửa chữa, bảo trì và phản ánh', logo: true, gbar: const GlobalSearchBar(), body: [
      Padding(padding: const EdgeInsets.only(bottom: 12), child: Btn.pri('Gửi yêu cầu mới', () => nav(context, const TRequestFormScreen()), icon: 'plus', block: true)),
      ChipsBar(rf, const [('all', 'Tất cả'), ('new', 'Mới gửi'), ('doing', 'Đang xử lý'), ('done', 'Đã xử lý')], (v) => setState(() => rf = v)),
      if (items.isEmpty)
        const Empty('clipboard', 'Chưa có yêu cầu', 'Gửi yêu cầu khi cần sửa chữa thiết bị trong phòng.')
      else
        ListBox([
          for (final (k, o) in items)
            RowItem(
              leading: IconChip(k == 'm' ? 'wrench' : 'chat', o['status'] == 'done' ? 'green' : o['status'] == 'doing' ? 'blue' : 'amber'),
              title: o['content'],
              subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                T('${k == 'm' ? o['category'] : 'Phản ánh'} · gửi ${fmtDate(o['date'])}', style: tS),
                if (o['status'] == 'done' && o['resolution'] != null) T('✓ ${o['resolution']['detail']}', style: const TextStyle(fontSize: 12.5, color: C.pri)),
              ]),
              trailing: o['status'] == 'done' ? const Bdg('Đã xử lý', 'green') : o['status'] == 'doing' ? const Bdg('Đang xử lý', 'blue') : const Bdg('Mới gửi', 'amber'),
              onTap: () => nav(context, k == 'm' ? TRequestScreen(id: o['id']) : TRequestScreen(cid: o['id'])),
            ),
        ]),
    ]);
  }
}

class TRequestScreen extends StatefulWidget {
  const TRequestScreen({super.key, this.id, this.cid});
  final String? id, cid;
  @override
  State<TRequestScreen> createState() => _TRequestState();
}

class _TRequestState extends State<TRequestScreen> with Watch {
  @override
  Widget build(BuildContext context) {
    final o = widget.id != null ? maintById(widget.id) : L('complaints').cast<J?>().firstWhere((c) => c!['id'] == widget.cid, orElse: () => null);
    if (o == null || o['tenantId'] != me()?['id']) return const Scr(title: 'Chi tiết yêu cầu', body: [Empty('shield', 'Không tìm thấy yêu cầu')]);
    final st = o['status'];
    const steps = [('new', 'Mới gửi'), ('doing', 'Đang xử lý'), ('done', 'Đã xử lý')];
    final idx = steps.indexWhere((s) => s.$1 == st);
    final imgs = (o['images'] as List?) ?? [];
    final hist = o['history'] as List?;
    return Scr(title: 'Chi tiết yêu cầu', body: [
      CardBox(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          T('${widget.id != null ? o['category'] : 'Phản ánh'} · ${fmtDate(o['date'])}', style: tS),
          const Gap(2),
          T(o['content'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          if ((o['detail'] ?? '') != '') Padding(padding: const EdgeInsets.only(top: 8), child: T(o['detail'], style: const TextStyle(fontSize: 13.5))),
          if (imgs.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: ThumbRow(imgs)),
          videoChip(context, o),
        ]),
      ),
      const Gap(10),
      CardBox(
        child: Row(children: [
          for (var i = 0; i < steps.length; i++)
            Expanded(
              child: Column(children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: i <= idx ? C.pri : C.graySoft, shape: BoxShape.circle),
                  child: T(i < idx || st == 'done' ? '✓' : '${i + 1}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: i <= idx ? Colors.white : C.ink3)),
                ),
                const Gap(4),
                T(steps[i].$2, style: TextStyle(fontSize: 12.5, fontWeight: i == idx ? FontWeight.w700 : FontWeight.w500, color: i <= idx ? C.ink : C.ink3)),
              ]),
            ),
        ]),
      ),
      if (st == 'done' && o['resolution'] != null) ...[
        const Sec('Kết quả xử lý'),
        CardBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [T(o['resolution']['detail'], style: tT), T('Hoàn thành ${fmtDate(o['resolution']['date'])}', style: tS)])),
      ],
      if (hist != null) ...[
        const Sec('Cập nhật'),
        Timeline([for (final h in hist.reversed) (h['time'] as String, (h['text'] as String).replaceFirst(RegExp(r' — chi phí [\d.]+đ'), ''))]),
      ],
      const Gap(12),
      Btn('Nhắn chủ nhà về yêu cầu này', () {
        TChatScreen.req.value = 'admin';
        goTab('t_chat', reset: true);
      }, icon: 'chat', block: true),
    ]);
  }
}

class TRequestFormScreen extends StatefulWidget {
  const TRequestFormScreen({super.key});
  @override
  State<TRequestFormScreen> createState() => _TRequestFormState();
}

class _TRequestFormState extends State<TRequestFormScreen> with Watch {
  String kind = 'maint';
  final fm = FormCtl({'category': '', 'detail': '', 'date': today(), 'urgency': 'Bình thường', 'images': <dynamic>[], 'title': ''});

  @override
  void dispose() {
    fm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: fm,
        builder: (_, _) => Scr(
          title: 'Gửi yêu cầu',
          body: [
            Seg(kind, const [('maint', 'Sửa chữa / bảo trì'), ('other', 'Phản ánh khác')], (v) => setState(() => kind = v)),
            if (kind == 'maint')
              Field(
                label: 'Hạng mục',
                req: true,
                err: fm.err['category'],
                child: GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 2.6,
                  children: [
                    for (final c in reqCats)
                      GestureDetector(
                        onTap: () => fm.set('category', c),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: fm.f['category'] == c ? C.ink : C.surface, border: Border.all(color: fm.f['category'] == c ? C.ink : C.line2), borderRadius: BorderRadius.circular(8)),
                          child: T(c, style: TextStyle(fontSize: 12.5, color: fm.f['category'] == c ? Colors.white : C.ink2, fontWeight: FontWeight.w500)),
                        ),
                      ),
                  ],
                ),
              )
            else
              FText(fm, 'title', 'Vấn đề', req: true, ph: 'VD: Phòng bên cạnh ồn sau 23h'),
            FText(fm, 'detail', 'Mô tả', req: true, lines: 4, ph: 'Mô tả tình trạng, thời điểm xảy ra…'),
            FDate(fm, 'date', 'Ngày phát hiện', req: true),
            FChips(fm, 'urgency', 'Mức độ', const [('Bình thường', 'Trung bình'), ('Cao', 'Gấp'), ('Khẩn cấp', 'Khẩn cấp')]),
            Field(
              label: 'Hình ảnh / video',
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ThumbRow(
                  fm.f['images'],
                  onAdd: () async {
                    final got = await pickImages(context);
                    if (got.isNotEmpty) fm.set('images', [...fm.f['images'], ...got]);
                  },
                  onRemove: (i) => fm.set('images', [...fm.f['images']]..removeAt(i)),
                ),
                const Gap(8),
                InkWell(
                  onTap: () async {
                    try {
                      final v = await ImagePicker().pickVideo(source: ImageSource.gallery);
                      if (v != null) {
                        fm.f['videoSize'] = await v.length();
                        fm.set('videoName', v.name);
                      }
                    } catch (_) {
                      toast('Không mở được video', 'info');
                    }
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: C.surface2, border: Border.all(color: C.line2), borderRadius: BorderRadius.circular(8)),
                    child: Column(children: [
                      const Icon(Icons.videocam_outlined, color: C.ink3),
                      T(fm.f['videoName'] != null ? 'Video: ${fm.f['videoName']}' : 'Đính kèm video (không bắt buộc)', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      const T('Video ngắn giúp chủ nhà xem tình trạng nhanh hơn', style: tS),
                    ]),
                  ),
                ),
              ]),
            ),
          ],
          footer: ActionBar(children: [Btn('Hủy', () => Navigator.pop(context)), Btn.pri('Gửi yêu cầu', _submit, icon: 'send')]),
        ),
      );

  void _submit() {
    final t = me()!;
    final rules = <(String, String, bool Function(dynamic)?)>[
      kind == 'maint' ? ('category', 'Chọn hạng mục cần sửa', null) : ('title', 'Nhập vấn đề', null),
      ('detail', 'Nhập mô tả (ít nhất 5 ký tự)', (v) => v != null && v.toString().trim().length >= 5),
      ('date', 'Chọn ngày (không sau hôm nay)', (v) => v != null && v.toString().isNotEmpty && sLe(v, today())),
    ];
    if (!fm.validate(rules)) return;
    Widget next;
    if (kind == 'maint') {
      var first = fm.s('detail').split(RegExp(r'[.\n]'))[0].trim();
      if (first.length > 60) first = '${first.substring(0, 57).replaceFirst(RegExp(r'\s+\S*$'), '')}…';
      final m = addMaint({
        'propId': t['propId'], 'roomId': t['roomId'], 'box': t['box'], 'tenantId': t['id'], 'category': fm.s('category'), 'content': capFirst(first), 'detail': fm.s('detail'),
        'reporter': t['name'], 'date': fm.s('date'), 'priority': fm.s('urgency').isEmpty ? 'Bình thường' : fm.s('urgency'), 'source': 'tenant', 'images': fm.f['images'], 'videoName': fm.f['videoName'], 'videoSize': fm.f['videoSize'], 'videoAt': nowStr(),
      });
      next = TRequestScreen(id: m['id']);
    } else {
      final c = {'id': uid('c'), 'tenantId': t['id'], 'date': fm.s('date'), 'content': fm.s('title'), 'detail': fm.s('detail'), 'priority': fm.s('urgency').isEmpty ? 'Bình thường' : fm.s('urgency'), 'status': 'new', 'resolution': null, 'images': fm.f['images']};
      (db['complaints'] as List).insert(0, c);
      notify('maint', 'Phản ánh mới', '${t['name']} (${placeLabel(t['roomId'], t['box'])}) phản ánh: ${c['content']}.', {'kind': 'tenant', 'id': t['id']}, t['propId'], t['id']);
      next = TRequestScreen(cid: c['id'] as String);
    }
    commit();
    toast('Đã gửi yêu cầu tới chủ nhà');
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => next));
  }
}

/* ---------- cá nhân ---------- */
class TProfileScreen extends StatefulWidget {
  const TProfileScreen({super.key});
  static final req = ValueNotifier<String?>(null);
  @override
  State<TProfileScreen> createState() => _TProfileState();
}

class _TProfileState extends State<TProfileScreen> with Watch {
  String ptab = 'info';
  bool showCode = false;

  @override
  void initState() {
    super.initState();
    TProfileScreen.req.addListener(_r);
    _r();
  }

  void _r() {
    if (TProfileScreen.req.value == null) return;
    setState(() => ptab = TProfileScreen.req.value!);
    TProfileScreen.req.value = null;
  }

  @override
  void dispose() {
    TProfileScreen.req.removeListener(_r);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = me()!;
    final tabs = TabsBar(ptab, const [('info', 'Thông tin', null), ('viol', 'Vi phạm', null)], (v) => setState(() => ptab = v));
    if (ptab == 'viol') {
      final list = L('violations').where((v) => v['tenantId'] == t['id']).toList()..sort((a, b) => (b['date'] as String).compareTo(a['date']));
      return Scr(title: 'Cá nhân', logo: true, gbar: const GlobalSearchBar(), tabs: tabs, body: [
        if (list.isEmpty)
          const Empty('shield', 'Bạn chưa có vi phạm nội quy.', 'Cảm ơn bạn đã giữ gìn nếp sống chung!')
        else ...[
          const Padding(padding: EdgeInsets.only(bottom: 10), child: T('Lịch sử do chủ nhà ghi nhận. Nếu có thắc mắc, vui lòng liên hệ chủ nhà.', style: tS)),
          ListBox([
            for (final v in list)
              RowItem(
                leading: const IconChip('alert', 'red'),
                title: v['content'],
                wrap: true,
                subW: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  T(fmtDate(v['date']), style: tS),
                  Text.rich(TextSpan(style: tS, children: [const TextSpan(text: 'Xử lý: '), TextSpan(text: v['handling'], style: const TextStyle(fontWeight: FontWeight.w700))])),
                ]),
              ),
          ]),
        ],
      ]);
    }
    final e = (t['emergency'] as Map?) ?? {};
    final cccd = (t['cccd'] ?? '') as String;
    final cimgs = (t['contractImgs'] as List?) ?? [];
    final hasEm = (e['name'] ?? '') != '' || (e['phone'] ?? '') != '';
    return Scr(title: 'Cá nhân', logo: true, gbar: const GlobalSearchBar(), tabs: tabs, body: [
      CardBox(
        child: Row(children: [
          CodeBadge(t['roomId'], t['box']),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              T(t['name'], style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              T(propName(t['propId']), style: tS),
              T(prop(t['propId'])!['address'], style: tS),
            ]),
          ),
        ]),
      ),
      const Sec('Thông tin thuê'),
      KVList([
        KVRow('Phòng', room(t['roomId'])!['code']),
        if (t['box'] != null) KVRow('Mã box', t['box']),
        KVRow('Họ tên', t['name']),
        KVRow('Số điện thoại', t['phone']),
        KVRow('CCCD', cccd.length > 7 ? '${cccd.substring(0, 3)}•••••${cccd.substring(cccd.length - 4)}' : cccd),
        KVRow('Biển số xe', (t['plate'] ?? '') == '' ? 'Không có' : t['plate']),
        KVRow('Giá thuê', '${money(t['price'])}/tháng'),
        KVRow('Tiền cọc', money(t['deposit'])),
        KVRow('Thời hạn hợp đồng', '${t['months']} tháng · đến ${fmtDate(contractEnd(t))}'),
        KVRow('Ngày vào ở', fmtDate(t['moveIn'])),
        for (final l in feeLines(t['fees'])) KVRow(l.$1, l.$2),
      ]),
      const Sec('Ảnh hợp đồng'),
      if (cimgs.isEmpty) const CardBox(child: T('Chưa có ảnh hợp đồng.', style: tS)) else ThumbRow(cimgs),
      Sec('Liên hệ khẩn cấp', action: (e['name'] ?? '') != '' ? 'Sửa' : '+ Thêm', onAction: () => emSheet(context, t)),
      if (hasEm)
        KVList([KVRow('Họ tên', (e['name'] ?? '') == '' ? '—' : e['name']), KVRow('Số điện thoại', (e['phone'] ?? '') == '' ? '—' : e['phone']), KVRow('Mối quan hệ', (e['rel'] ?? '') == '' ? '—' : e['rel'])])
      else
        const CardBox(child: T('Không bắt buộc. Thêm người thân để chủ nhà liên hệ khi có sự cố khẩn cấp.', style: tS)),
      const Sec('Ngôn ngữ / Language'),
      Row(children: [
        for (final l in const [('vi', 'Tiếng Việt'), ('en', 'English')])
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChipX(l.$2, I18n.lang == l.$1, () {
              Store.i.langTouched = true;
              Store.i.setLang(l.$1);
            }),
          ),
      ]),
      const Sec('Tài khoản'),
      ListBox([
        RowItem(
          leading: const IconChip('key', 'blue'),
          title: 'Mã đăng nhập',
          sub: 'Đăng nhập bằng ${t['phone']}${(t['email'] ?? '') != '' ? ' hoặc ${t['email']}' : ''}',
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            T(showCode ? '${t['account']['code']}' : '••••••', style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 3)),
            const SizedBox(width: 6),
            Lnk(showCode ? 'Ẩn' : 'Hiện', () => setState(() => showCode = !showCode)),
          ]),
        ),
        RowItem(
          leading: const IconChip('logout', 'red'),
          title: 'Đăng xuất',
          onTap: () async {
            if (await confirmBox(context, title: 'Đăng xuất', msg: 'Để đăng nhập lại, bạn cần số điện thoại ${t['phone']} và mã đăng nhập ${t['account']['code']}. Hãy lưu lại mã này trước khi đăng xuất.', ok: 'Đăng xuất')) logout();
          },
        ),
      ]),
    ]);
  }
}

Future<void> emSheet(BuildContext context, J t) async {
  final e = (t['emergency'] as Map?) ?? {};
  final fm = FormCtl({'name': e['name'] ?? '', 'phone': e['phone'] ?? '', 'rel': e['rel'] ?? ''});
  const rels = ['Bố', 'Mẹ', 'Anh/Chị/Em', 'Vợ/Chồng', 'Bạn bè', 'Khác'];
  await openSheet(
    context,
    title: 'Liên hệ khẩn cấp',
    body: (ctx, _) => [
      const Padding(padding: EdgeInsets.only(bottom: 10), child: T('Tất cả các trường đều không bắt buộc.', style: tS)),
      FText(fm, 'name', 'Họ tên người liên hệ', ph: 'VD: Lê Văn Hải'),
      FText(fm, 'phone', 'Số điện thoại', phone: true, ph: '09xx xxx xxx'),
      FChips(fm, 'rel', 'Mối quan hệ', [for (final r in rels) (r, r)]),
      FText(fm, 'rel', null, ph: 'Hoặc nhập mối quan hệ khác'),
      if ((e['name'] ?? '') != '' || (e['phone'] ?? '') != '')
        Btn('Xóa liên hệ khẩn cấp', () {
          t['emergency'] = {'name': '', 'phone': '', 'rel': ''};
          Navigator.pop(ctx);
          commit();
          toast('Đã xóa');
        }, kind: BtnKind.danger, block: true),
    ],
    footer: (ctx, _) => [
      Btn('Hủy', () => Navigator.pop(ctx)),
      Btn.pri('Lưu', () {
        if (!fm.validate([('phone', 'Số điện thoại phải có 10 chữ số', (v) => (v ?? '').toString().isEmpty || RegExp(r'^0\d{9}$').hasMatch(normPhone(v.toString())))])) return;
        t['emergency'] = {'name': fm.s('name'), 'phone': fm.s('phone').isEmpty ? '' : normPhone(fm.s('phone')), 'rel': fm.s('rel')};
        Navigator.pop(ctx);
        commit();
        toast('Đã lưu liên hệ khẩn cấp');
      }),
    ],
  );
  fm.dispose();
}

Future<void> pwSheet(BuildContext context, J t) async {
  final fm = FormCtl();
  await openSheet(
    context,
    title: 'Đổi mật khẩu',
    body: (ctx, _) => [
      FText(fm, 'old', 'Mật khẩu hiện tại', req: true, obscure: true),
      FText(fm, 'n1', 'Mật khẩu mới', req: true, obscure: true, hint: 'Tối thiểu 6 ký tự'),
      FText(fm, 'n2', 'Nhập lại mật khẩu mới', req: true, obscure: true),
    ],
    footer: (ctx, _) => [
      Btn('Hủy', () => Navigator.pop(ctx)),
      Btn.pri('Đổi mật khẩu', () {
        if (!fm.validate([
          ('old', 'Mật khẩu hiện tại không đúng', (v) => v == t['account']['password']),
          ('n1', 'Tối thiểu 6 ký tự', (v) => v != null && v.toString().length >= 6),
          ('n2', 'Mật khẩu nhập lại không khớp', (v) => v == fm.f['n1']),
        ])) {
          return;
        }
        t['account']['password'] = fm.f['n1'];
        Navigator.pop(ctx);
        commit();
        toast('Đã đổi mật khẩu');
      }),
    ],
  );
  fm.dispose();
}
