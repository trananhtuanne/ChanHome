// Thành phần giao diện dùng chung – tương đương các class CSS của bản HTML.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/util.dart';
import '../data/store.dart';
import 'theme.dart';

export 'theme.dart';

/* ---------- biểu tượng ---------- */
const _icons = <String, IconData>{
  'home': Icons.home_outlined, 'users': Icons.group_outlined, 'receipt': Icons.receipt_long_outlined,
  'wallet': Icons.account_balance_wallet_outlined, 'wrench': Icons.build_outlined, 'bell': Icons.notifications_none,
  'chat': Icons.chat_bubble_outline, 'clipboard': Icons.assignment_outlined, 'user': Icons.person_outline,
  'alert': Icons.error_outline, 'file': Icons.description_outlined, 'bolt': Icons.bolt_outlined,
  'shield': Icons.verified_user_outlined, 'search': Icons.search, 'plus': Icons.add, 'check': Icons.check,
  'x': Icons.close, 'back': Icons.arrow_back, 'info': Icons.info_outline, 'phone': Icons.phone_outlined,
  'send': Icons.send_outlined, 'clock': Icons.schedule, 'calendar': Icons.calendar_today_outlined,
  'edit': Icons.edit_outlined, 'trash': Icons.delete_outline, 'chev': Icons.chevron_right, 'down': Icons.expand_more,
  'bank': Icons.account_balance_outlined, 'logout': Icons.logout, 'camera': Icons.photo_camera_outlined,
  'image': Icons.image_outlined, 'chart': Icons.bar_chart, 'building': Icons.apartment_outlined,
  'key': Icons.key_outlined, 'lock': Icons.lock_outline, 'eye': Icons.visibility_outlined, 'eyeoff': Icons.visibility_off_outlined,
  'copy': Icons.copy, 'qr': Icons.qr_code_2, 'cash': Icons.payments_outlined, 'mega': Icons.campaign_outlined,
  'box': Icons.inventory_2_outlined, 'warn': Icons.warning_amber_outlined, 'mask': Icons.theater_comedy_outlined,
  'refresh': Icons.refresh, 'download': Icons.download_outlined, 'filter': Icons.tune, 'smile': Icons.emoji_emotions_outlined,
  'car': Icons.two_wheeler_outlined, 'door': Icons.meeting_room_outlined, 'list': Icons.list_alt, 'star': Icons.star_outline,
  'history': Icons.history, 'mail': Icons.mail_outline, 'link': Icons.link, 'cart': Icons.shopping_cart_outlined,
  'pin': Icons.place_outlined, 'flag': Icons.flag_outlined, 'repeat': Icons.autorenew, 'more': Icons.more_horiz,
};
IconData ic(String n) => _icons[n] ?? Icons.circle_outlined;

/* ---------- toast ---------- */
final messengerKey = GlobalKey<ScaffoldMessengerState>();
void toast(String msg, [String icon = 'check']) {
  final m = messengerKey.currentState;
  if (m == null) return;
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    duration: const Duration(milliseconds: 2600),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    content: Row(children: [
      Icon(ic(icon), color: Colors.white, size: 18),
      const SizedBox(width: 8),
      Expanded(child: Text(tr(msg), style: const TextStyle(color: Colors.white, fontSize: 13.5))),
    ]),
  ));
}

/* ---------- theo dõi kho dữ liệu ---------- */
mixin Watch<T extends StatefulWidget> on State<T> {
  void _l() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    Store.i.addListener(_l);
  }

  @override
  void dispose() {
    Store.i.removeListener(_l);
    super.dispose();
  }
}

/* ---------- khung màn hình ---------- */
class Scr extends StatelessWidget {
  const Scr({super.key, required this.title, this.sub, this.actions = const [], this.tabs, this.body = const [], this.child, this.footer, this.flush = false, this.canBack, this.logo = false, this.gbar});
  final Widget? child;
  /// Hiện logo ChanHome ở góc trái (màn gốc của tab).
  final bool logo;
  /// Thanh tìm kiếm chung bên dưới tiêu đề.
  final Widget? gbar;
  final String title;
  final String? sub;
  final List<Widget> actions;
  final Widget? tabs;
  final List<Widget> body;
  final Widget? footer;
  final bool flush;
  final bool? canBack;

  @override
  Widget build(BuildContext context) {
    final back = canBack ?? Navigator.of(context).canPop();
    return ColoredBox(
      color: C.bg,
      child: Column(children: [
        Container(
          color: C.bg,
          padding: EdgeInsets.fromLTRB(back ? 4 : (logo ? 4 : 14), 8 + MediaQuery.paddingOf(context).top, 8, 6),
          constraints: const BoxConstraints(minHeight: 54),
          child: Row(children: [
            if (back)
              IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back, color: C.ink), tooltip: 'Quay lại')
            else if (logo)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset(logoLock, height: 46, fit: BoxFit.contain)),
              ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(tr(title), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: C.ink)),
                if (sub != null && sub!.isNotEmpty) Text(tr(sub!), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: C.ink3)),
              ]),
            ),
            ...actions,
          ]),
        ),
        if (gbar != null) Container(color: C.bg, padding: const EdgeInsets.fromLTRB(12, 0, 12, 8), child: gbar),
        ?tabs,
        Expanded(
          child: child ??
              ListView(
                padding: flush ? EdgeInsets.zero : const EdgeInsets.fromLTRB(12, 12, 12, 24),
                children: body,
              ),
        ),
        ?footer,
      ]),
    );
  }
}

class TopBtn extends StatelessWidget {
  const TopBtn(this.icon, this.onTap, {super.key, this.tip, this.badge = 0});
  final String icon;
  final VoidCallback onTap;
  final String? tip;
  final int badge;
  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: onTap,
        tooltip: tip,
        icon: Badge(isLabelVisible: badge > 0, label: Text('$badge'), backgroundColor: C.red, child: Icon(ic(icon), color: C.ink2)),
      );
}

/* ---------- nút ---------- */
enum BtnKind { normal, pri, danger, dangerFill, ghost }

class Btn extends StatelessWidget {
  const Btn(this.label, this.onTap, {super.key, this.kind = BtnKind.normal, this.icon, this.sm = false, this.block = false});
  const Btn.pri(this.label, this.onTap, {super.key, this.icon, this.sm = false, this.block = false}) : kind = BtnKind.pri;
  final String label;
  final VoidCallback? onTap;
  final BtnKind kind;
  final String? icon;
  final bool sm, block;
  @override
  Widget build(BuildContext context) {
    final (bg, fg, bd) = switch (kind) {
      BtnKind.pri => (C.pri, Colors.white, C.pri),
      BtnKind.danger => (C.surface, C.red, const Color(0xFFF3C5CA)),
      BtnKind.dangerFill => (C.red, Colors.white, C.red),
      BtnKind.ghost => (Colors.transparent, C.pri, Colors.transparent),
      _ => (C.surface, C.ink, C.line2),
    };
    final child = Row(mainAxisSize: block ? MainAxisSize.max : MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
      if (icon != null) ...[Icon(ic(icon!), size: sm ? 15 : 17, color: fg), const SizedBox(width: 6)],
      Text(tr(label), maxLines: 1, style: TextStyle(color: fg, fontWeight: kind == BtnKind.pri ? FontWeight.w600 : FontWeight.w500, fontSize: sm ? 12.5 : 13.5)),
    ]);
    return Opacity(
      opacity: onTap == null ? .5 : 1,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: bd)),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: sm ? 32 : 40),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: sm ? 8 : 12, vertical: sm ? 5 : 8),
              child: Center(widthFactor: block ? null : 1, child: FittedBox(fit: BoxFit.scaleDown, child: child)),
            ),
          ),
        ),
      ),
    );
  }
}

class BtnRow extends StatelessWidget {
  const BtnRow(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Row(children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: children[i])]
      ]);
}

/* ---------- huy hiệu ---------- */
class Bdg extends StatelessWidget {
  const Bdg(this.text, [this.tone = 'gray', this.icon]);
  final String text, tone;
  final String? icon;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(6, 2, 7, 2),
        decoration: BoxDecoration(color: C.toneSoft(tone), borderRadius: BorderRadius.circular(4)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(ic(icon!), size: 12, color: C.tone(tone)), const SizedBox(width: 3)] else ...[
            Container(width: 6, height: 6, decoration: BoxDecoration(color: C.tone(tone).withValues(alpha: .85), shape: BoxShape.circle)),
            const SizedBox(width: 4),
          ],
          Flexible(child: Text(tr(text), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: C.tone(tone), height: 1.4))),
        ]),
      );
}

Widget invStatusBadge(J x) {
  final s = x['status'];
  if (s == 'paid') return const Bdg('Đã thanh toán', 'green');
  if (s == 'sent') return isOverdue(x) ? Bdg('Quá hạn ${daysBetween(x['due'], today())} ngày', 'red') : const Bdg('Chờ thanh toán', 'amber');
  if (s == 'scheduled') return const Bdg('Đã lên lịch', 'blue');
  if (s == 'cancelled') return const Bdg('Đã hủy');
  return const Bdg('Chưa gửi');
}

Widget batchStatusBadge(J b) => switch (b['status']) {
      'scheduled' => const Bdg('Đã lên lịch', 'blue'),
      'sent' => const Bdg('Đã gửi', 'green'),
      'cancelled' => const Bdg('Đã hủy'),
      _ => const Bdg('Chưa gửi'),
    };

Widget bcStatusBadge(String s) => switch (s) {
      'scheduled' => const Bdg('Đã lên lịch', 'blue'),
      'sent' => const Bdg('Đã gửi', 'green'),
      'cancelled' => const Bdg('Đã hủy'),
      _ => const Bdg('Bản nháp'),
    };

Widget mStatusBadge(J m) => m['status'] == 'done'
    ? const Bdg('Đã xử lý', 'green')
    : m['status'] == 'doing'
        ? const Bdg('Đang xử lý', 'blue')
        : const Bdg('Mới gửi', 'amber');

String prioTone(String? p) => switch (p) { 'Khẩn cấp' => 'red', 'Cao' => 'amber', 'Bình thường' => 'blue', _ => 'gray' };
Widget prioBadge(String? p) => Bdg(prioLabel(p), prioTone(p));

/* ---------- mã phòng ---------- */
class CodeBadge extends StatelessWidget {
  const CodeBadge(this.roomId, [this.box]);
  final dynamic roomId, box;
  @override
  Widget build(BuildContext context) {
    final r = room(roomId);
    final isBox = box != null && box != '';
    final text = r == null ? '—' : (isBox ? box.toString() : r['code'].toString());
    return CodeChip(text, isBox: isBox);
  }
}

class CodeChip extends StatelessWidget {
  const CodeChip(this.text, {super.key, this.isBox = false, this.color, this.bg});
  final String text;
  final bool isBox;
  final Color? color, bg;
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 46, minHeight: 34),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg ?? (isBox ? C.boxBg : C.graySoft), borderRadius: BorderRadius.circular(6)),
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: color ?? (isBox ? C.boxInk : C.slate), height: 1.1)),
      );
}

class IconChip extends StatelessWidget {
  const IconChip(this.icon, [this.tone = 'gray']);
  final String icon, tone;
  @override
  Widget build(BuildContext context) => Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(color: C.toneSoft(tone), borderRadius: BorderRadius.circular(8)),
        child: Icon(ic(icon), size: 19, color: C.tone(tone)),
      );
}

/* ---------- section / list / row ---------- */
class Sec extends StatelessWidget {
  const Sec(this.title, {super.key, this.action, this.onAction, this.first = false, this.trailing});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final bool first;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: first ? 2 : 16, bottom: 7),
        child: Row(children: [
          Expanded(child: Text(tr(title).toUpperCase(), style: const TextStyle(fontSize: 11.5, letterSpacing: .7, color: C.slate, fontWeight: FontWeight.w600))),
          if (trailing != null) trailing!,
          if (action != null)
            GestureDetector(onTap: onAction, child: Text(tr(action!), style: const TextStyle(fontSize: 12.5, color: C.pri, fontWeight: FontWeight.w500))),
        ]),
      );
}

class CardBox extends StatelessWidget {
  const CardBox({super.key, required this.child, this.pad = true, this.color, this.margin});
  final Widget child;
  final bool pad;
  final Color? color;
  final EdgeInsets? margin;
  @override
  Widget build(BuildContext context) => Container(
        margin: margin,
        width: double.infinity,
        padding: pad ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12) : null,
        decoration: BoxDecoration(color: color ?? C.surface, borderRadius: BorderRadius.circular(radius), boxShadow: C.shadow),
        child: child,
      );
}

class ListBox extends StatelessWidget {
  const ListBox(this.children, {super.key, this.margin});
  final List<Widget> children;
  final EdgeInsets? margin;
  @override
  Widget build(BuildContext context) => Container(
        margin: margin,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(radius), boxShadow: C.shadow),
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) const Divider(height: 1, thickness: 1, color: C.graySoft), children[i]]
        ]),
      );
}

class RowItem extends StatelessWidget {
  const RowItem({super.key, this.leading, required this.title, this.titleW, this.sub, this.subW, this.trailing, this.onTap, this.chev = false, this.wrap = false, this.dense = false, this.bg});
  final Widget? leading, titleW, subW, trailing;
  final String title;
  final String? sub;
  final VoidCallback? onTap;
  final bool chev, wrap, dense;
  final Color? bg;
  @override
  Widget build(BuildContext context) => Material(
        color: bg ?? C.surface,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: dense ? 8 : 10),
            child: Row(children: [
              if (leading != null) ...[leading!, const SizedBox(width: 10)],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  titleW ?? Text(tr(title), maxLines: wrap ? 3 : 1, overflow: TextOverflow.ellipsis, style: tT),
                  if (subW != null) ...[const SizedBox(height: 2), subW!],
                  if (sub != null && sub!.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(tr(sub!), maxLines: wrap ? 6 : 1, overflow: TextOverflow.ellipsis, style: tS),
                  ],
                ]),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              if (chev) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.chevron_right, color: C.ink3, size: 20)),
            ]),
          ),
        ),
      );
}

/// Cột phải (số tiền + huy hiệu).
class RCol extends StatelessWidget {
  const RCol(this.top, [this.bottom]);
  final Widget top;
  final Widget? bottom;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
        top,
        if (bottom != null) ...[const SizedBox(height: 3), bottom!],
      ]);
}

class Amt extends StatelessWidget {
  const Amt(this.v, {super.key, this.color, this.short = false});
  final num v;
  final Color? color;
  final bool short;
  @override
  Widget build(BuildContext context) => Text(short ? moneyShort(v) : money(v), style: tAmt.copyWith(color: color));
}

class KVRow extends StatelessWidget {
  const KVRow(this.k, this.v, {super.key, this.vw, this.bold = false, this.color});
  final String k;
  final String? v;
  final Widget? vw;
  final bool bold;
  final Color? color;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr(k), style: const TextStyle(color: C.ink3, fontSize: 13.5)),
          const SizedBox(width: 14),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: vw ?? Text(tr(v ?? '—'), textAlign: TextAlign.right, style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w500, fontSize: 13.5, color: color ?? C.ink)),
            ),
          ),
        ]),
      );
}

class KVList extends StatelessWidget {
  const KVList(this.rows, {super.key, this.margin});
  final List<Widget> rows;
  final EdgeInsets? margin;
  @override
  Widget build(BuildContext context) => ListBox(rows, margin: margin);
}

/* ---------- thống kê ---------- */
class Stat extends StatelessWidget {
  const Stat(this.label, this.value, {super.key, this.sub, this.color, this.sm = false, this.onTap});
  final String label, value;
  final String? sub;
  final Color? color;
  final bool sm;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: C.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
        elevation: 0,
        shadowColor: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr(label), style: const TextStyle(fontSize: 11.5, color: C.ink3, fontWeight: FontWeight.w500)),
              const SizedBox(height: 2),
              Text(tr(value), style: TextStyle(fontSize: sm ? 15.5 : 18, fontWeight: FontWeight.w600, color: color ?? C.ink, fontFeatures: const [FontFeature.tabularFigures()])),
              if (sub != null) Text(tr(sub!), style: const TextStyle(fontSize: 11.5, color: C.ink3)),
            ]),
          ),
        ),
      );
}

class Grid2 extends StatelessWidget {
  const Grid2(this.children, {super.key, this.gap = 8});
  final List<Widget> children;
  final double gap;
  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += 2) {
      rows.add(IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: children[i]),
          SizedBox(width: gap),
          Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox()),
        ]),
      ));
      if (i + 2 < children.length) rows.add(SizedBox(height: gap));
    }
    return Column(children: rows);
  }
}

class Meter extends StatelessWidget {
  const Meter(this.ratio, {super.key, this.color = C.pri});
  final double ratio;
  final Color color;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(value: ratio.clamp(0, 1), minHeight: 6, backgroundColor: C.graySoft, color: color),
      );
}

/* ---------- empty / note / alert ---------- */
class Empty extends StatelessWidget {
  const Empty(this.icon, this.title, [this.text]);
  final String icon, title;
  final String? text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
        child: Column(children: [
          Icon(ic(icon), size: 34, color: C.line2),
          const SizedBox(height: 8),
          Text(tr(title), textAlign: TextAlign.center, style: const TextStyle(color: C.ink2, fontSize: 14.5, fontWeight: FontWeight.w700)),
          if (text != null) Text(tr(text!), textAlign: TextAlign.center, style: const TextStyle(color: C.ink3, fontSize: 13.5)),
        ]),
      );
}

class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.icon = 'info', this.child});
  final String text;
  final String icon;
  final Widget? child;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: C.surface2, border: Border.all(color: C.line), borderRadius: BorderRadius.circular(8)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(ic(icon), size: 16, color: C.ink3),
          const SizedBox(width: 8),
          Expanded(child: child ?? Text(tr(text), style: const TextStyle(fontSize: 12.5, color: C.ink2))),
        ]),
      );
}

class AlertBox extends StatelessWidget {
  const AlertBox(this.text, {super.key, this.kind = 'info', this.child});
  final String text, kind;
  final Widget? child;
  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (kind) {
      'err' => (C.redSoft, C.red, 'alert'),
      'ok' => (C.priSoft, C.pri, 'check'),
      'warn' => (C.amberSoft, C.amber, 'warn'),
      _ => (C.blueSoft, C.blue, 'info'),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(ic(icon), size: 17, color: fg),
        const SizedBox(width: 8),
        Expanded(child: child ?? Text(tr(text), style: TextStyle(fontSize: 13, color: fg))),
      ]),
    );
  }
}

/* ---------- seg / tabs / chips ---------- */
typedef Opt = (String, String);

class Seg extends StatelessWidget {
  const Seg(this.value, this.opts, this.onChanged, {super.key, this.margin = const EdgeInsets.only(bottom: 12)});
  final String value;
  final List<Opt> opts;
  final ValueChanged<String> onChanged;
  final EdgeInsets margin;
  @override
  Widget build(BuildContext context) => Container(
        margin: margin,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: C.graySoft, borderRadius: BorderRadius.circular(8)),
        child: Row(children: [
          for (final o in opts)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(o.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                  decoration: BoxDecoration(
                    color: value == o.$1 ? C.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                    boxShadow: value == o.$1 ? const [BoxShadow(color: Color(0x1F172033), blurRadius: 2, offset: Offset(0, 1))] : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(tr(o.$2), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: value == o.$1 ? FontWeight.w600 : FontWeight.w500, color: value == o.$1 ? C.ink : C.ink2)),
                ),
              ),
            ),
        ]),
      );
}

class TabsBar extends StatelessWidget {
  const TabsBar(this.value, this.opts, this.onChanged, {super.key});
  final String value;
  final List<(String, String, int?)> opts;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(color: C.bg, border: Border(bottom: BorderSide(color: C.line2))),
        height: 42,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          children: [
            for (final o in opts)
              InkWell(
                onTap: () => onChanged(o.$1),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: value == o.$1 ? C.pri : Colors.transparent, width: 2))),
                  alignment: Alignment.center,
                  child: Row(children: [
                    Text(tr(o.$2), style: TextStyle(fontSize: 13.5, fontWeight: value == o.$1 ? FontWeight.w600 : FontWeight.w500, color: value == o.$1 ? C.ink : C.ink3)),
                    if (o.$3 != null && o.$3! > 0)
                      Container(
                        margin: const EdgeInsets.only(left: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(color: value == o.$1 ? C.ink : C.graySoft, borderRadius: BorderRadius.circular(4)),
                        child: Text('${o.$3}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: value == o.$1 ? Colors.white : C.ink2)),
                      ),
                  ]),
                ),
              ),
          ],
        ),
      );
}

class ChipX extends StatelessWidget {
  const ChipX(this.label, this.on, this.onTap, {super.key});
  final String label;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(color: on ? C.priSoft : C.chip, border: Border.all(color: on ? const Color(0xFFA9D2E4) : Colors.transparent), borderRadius: BorderRadius.circular(6)),
          child: Text(tr(label), style: TextStyle(fontSize: 12.5, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? C.boxInk : C.ink2)),
        ),
      );
}

class ChipsBar extends StatelessWidget {
  const ChipsBar(this.value, this.opts, this.onChanged, {super.key, this.wrap = false});
  final String value;
  final List<Opt> opts;
  final ValueChanged<String> onChanged;
  final bool wrap;
  @override
  Widget build(BuildContext context) {
    final items = [for (final o in opts) ChipX(o.$2, value == o.$1, () => onChanged(o.$1))];
    if (wrap) return Padding(padding: const EdgeInsets.only(bottom: 10), child: Wrap(spacing: 6, runSpacing: 6, children: items));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [for (final w in items) Padding(padding: const EdgeInsets.only(right: 6), child: w)]),
      ),
    );
  }
}

/* ---------- toggle / checkbox ---------- */
class Toggle extends StatelessWidget {
  const Toggle(this.on, this.onChanged, {super.key});
  final bool on;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onChanged == null ? null : () => onChanged!(!on),
        child: Opacity(
          opacity: onChanged == null ? .45 : 1,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 40,
            height: 23,
            padding: const EdgeInsets.all(2),
            alignment: on ? Alignment.centerRight : Alignment.centerLeft,
            decoration: BoxDecoration(color: on ? C.pri : C.line2, borderRadius: BorderRadius.circular(12)),
            child: Container(width: 19, height: 19, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 2, offset: Offset(0, 1))])),
          ),
        ),
      );
}

class Cb extends StatelessWidget {
  const Cb(this.on, {super.key});
  final bool on;
  @override
  Widget build(BuildContext context) => Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(color: on ? C.pri : C.surface, border: Border.all(color: on ? C.pri : C.line2, width: 1.5), borderRadius: BorderRadius.circular(4)),
        child: on ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
      );
}

/* ---------- action bar (chân trang) ---------- */
class ActionBar extends StatelessWidget {
  const ActionBar({super.key, this.info, this.infoB, required this.children});
  final String? info, infoB;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(color: C.surface, border: Border(top: BorderSide(color: C.line))),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          if (info != null || infoB != null)
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                if (info != null) Text(tr(info!), style: const TextStyle(fontSize: 12.5, color: C.ink3)),
                if (infoB != null) Text(tr(infoB!), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: C.ink)),
              ]),
            ),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0 || info != null || infoB != null) const SizedBox(width: 8),
            if (info == null && infoB == null) Expanded(child: children[i]) else children[i],
          ],
        ]),
      );
}

/* ---------- form ---------- */
class FormCtl extends ChangeNotifier {
  FormCtl([Map<String, dynamic>? init]) : f = {...?init};
  final Map<String, dynamic> f;
  Map<String, String> err = {};
  final Map<String, TextEditingController> _c = {};

  TextEditingController ctl(String k, {bool money = false}) => _c.putIfAbsent(k, () {
        final v = f[k];
        final c = TextEditingController(text: v == null || v == '' ? '' : (money ? fmtNum(v is String ? parseMoney(v) : v) : v.toString()));
        c.addListener(() {
          f[k] = c.text;
          if (err.containsKey(k)) {
            err.remove(k);
            notifyListeners();
          }
        });
        return c;
      });

  String s(String k) => (f[k] ?? '').toString().trim();
  int m(String k) => parseMoney(f[k]);
  void set(String k, dynamic v) {
    f[k] = v;
    err.remove(k);
    final c = _c[k];
    if (c != null && c.text != (v ?? '').toString()) c.text = (v ?? '').toString();
    notifyListeners();
  }

  void refresh() => notifyListeners();

  /// rules: (key, thông báo, kiểm tra tùy chọn)
  bool validate(List<(String, String, bool Function(dynamic v)?)> rules) {
    err = {};
    for (final r in rules) {
      final v = f[r.$1];
      final ok = r.$3 != null ? r.$3!(v) : (v != null && v.toString().trim().isNotEmpty);
      if (!ok) err[r.$1] = r.$2;
    }
    notifyListeners();
    if (err.isNotEmpty) toast('Vui lòng kiểm tra các trường được đánh dấu', 'alert');
    return err.isEmpty;
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }
}

class _MoneyFmt extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue o, TextEditingValue n) {
    final digits = n.text.replaceAll(RegExp(r'[^\d]'), '');
    final t = digits.isEmpty ? '' : fmtNum(int.parse(digits));
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}

class Field extends StatelessWidget {
  const Field({super.key, this.label, required this.child, this.err, this.req = false, this.hint});
  final String? label, err, hint;
  final Widget child;
  final bool req;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (label != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text.rich(TextSpan(text: tr(label!), style: tLabel, children: [if (req) const TextSpan(text: ' *', style: TextStyle(color: C.red))])),
            ),
          child,
          if (hint != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(tr(hint!), style: const TextStyle(fontSize: 12, color: C.ink3))),
          if (err != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(tr(err!), style: const TextStyle(fontSize: 12, color: C.red))),
        ]),
      );
}

class FText extends StatelessWidget {
  const FText(this.fm, this.k, this.label, {super.key, this.ph, this.req = false, this.hint, this.money = false, this.suf, this.number = false, this.phone = false, this.obscure = false, this.lines = 1, this.ro = false, this.onChanged, this.maxLen});
  final FormCtl fm;
  final String k;
  final String? label, ph, hint, suf;
  final bool req, money, number, phone, obscure, ro;
  final int lines;
  final int? maxLen;
  final ValueChanged<String>? onChanged;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: fm,
        builder: (_, _) {
          final e = fm.err[k];
          return Field(
            label: label,
            req: req,
            hint: hint,
            err: e,
            child: TextField(
              controller: fm.ctl(k, money: money),
              readOnly: ro,
              obscureText: obscure,
              maxLines: obscure ? 1 : (lines == 1 ? 1 : null),
              minLines: lines == 1 ? 1 : lines,
              maxLength: maxLen,
              onChanged: onChanged,
              keyboardType: money || number ? TextInputType.number : phone ? TextInputType.phone : (lines > 1 ? TextInputType.multiline : TextInputType.text),
              inputFormatters: money ? [_MoneyFmt()] : (number || phone ? [FilteringTextInputFormatter.digitsOnly] : null),
              style: const TextStyle(fontSize: 14, color: C.ink),
              decoration: InputDecoration(
                hintText: trN(ph) ?? (money ? '0' : null),
                counterText: '',
                errorText: e == null ? null : '',
                errorStyle: const TextStyle(height: 0, fontSize: 0),
                suffixText: suf ?? (money ? 'đ' : null),
                fillColor: e != null ? const Color(0xFFFFFAFA) : (ro ? C.surface2 : C.surface),
              ),
            ),
          );
        },
      );
}

class FSelect extends StatelessWidget {
  const FSelect(this.fm, this.k, this.label, this.opts, {super.key, this.ph, this.req = false, this.hint, this.onChanged});
  final FormCtl fm;
  final String k;
  final String? label, ph, hint;
  final List<Opt> opts;
  final bool req;
  final ValueChanged<String?>? onChanged;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: fm,
        builder: (_, _) {
          final v = fm.f[k]?.toString();
          final has = opts.any((o) => o.$1 == v);
          return Field(
            label: label,
            req: req,
            hint: hint,
            err: fm.err[k],
            child: SelectBox(
              value: has ? v : null,
              opts: opts,
              ph: ph,
              err: fm.err[k] != null,
              onChanged: (x) {
                fm.set(k, x);
                onChanged?.call(x);
              },
            ),
          );
        },
      );
}

class SelectBox extends StatelessWidget {
  const SelectBox({super.key, required this.value, required this.opts, required this.onChanged, this.ph, this.err = false, this.sm = false});
  final String? value, ph;
  final List<Opt> opts;
  final ValueChanged<String?> onChanged;
  final bool err, sm;
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        key: ValueKey('${value}_${opts.length}'),
        initialValue: value,
        isExpanded: true,
        hint: ph == null ? null : Text(ph!, style: const TextStyle(color: C.ink3, fontSize: 14)),
        icon: const Icon(Icons.expand_more, color: C.ink3, size: 18),
        style: TextStyle(fontSize: sm ? 13 : 14, color: C.ink, fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily),
        decoration: InputDecoration(
          errorText: err ? '' : null,
          errorStyle: const TextStyle(height: 0, fontSize: 0),
          contentPadding: EdgeInsets.symmetric(horizontal: 11, vertical: sm ? 7 : 10),
        ),
        items: [for (final o in opts) DropdownMenuItem(value: o.$1, child: Text(o.$2, maxLines: 1, overflow: TextOverflow.ellipsis))],
        onChanged: onChanged,
      );
}

class FChips extends StatelessWidget {
  const FChips(this.fm, this.k, this.label, this.opts, {super.key, this.req = false, this.onChanged});
  final FormCtl fm;
  final String k;
  final String? label;
  final List<Opt> opts;
  final bool req;
  final ValueChanged<String>? onChanged;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: fm,
        builder: (_, _) => Field(
          label: label,
          req: req,
          err: fm.err[k],
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            for (final o in opts)
              ChipX(o.$2, fm.f[k]?.toString() == o.$1, () {
                fm.set(k, o.$1);
                onChanged?.call(o.$1);
              }),
          ]),
        ),
      );
}

/// Ô chọn ngày (lưu 'YYYY-MM-DD') hoặc ngày giờ ('YYYY-MM-DDTHH:MM').
class FDate extends StatelessWidget {
  const FDate(this.fm, this.k, this.label, {super.key, this.req = false, this.time = false, this.hint, this.first, this.onChanged});
  final FormCtl fm;
  final String k;
  final String? label, hint;
  final bool req, time;
  final DateTime? first;
  final ValueChanged<String>? onChanged;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: fm,
        builder: (ctx, _) {
          final v = fm.s(k);
          final e = fm.err[k];
          return Field(
            label: label,
            req: req,
            hint: hint,
            err: e,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () async {
                final r = await pickDateStr(ctx, v.isEmpty ? null : v, time: time, first: first);
                if (r != null) {
                  fm.set(k, r);
                  onChanged?.call(r);
                }
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 40),
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                decoration: BoxDecoration(color: e != null ? const Color(0xFFFFFAFA) : C.surface, border: Border.all(color: e != null ? C.red : C.line2), borderRadius: BorderRadius.circular(8)),
                child: Row(children: [
                  Expanded(child: Text(v.isEmpty ? (time ? 'dd/mm/yyyy --:--' : 'dd/mm/yyyy') : (time ? fmtDT(v) : fmtDate(v)), style: TextStyle(fontSize: 14, color: v.isEmpty ? C.ink3 : C.ink))),
                  Icon(time ? Icons.schedule : Icons.calendar_today_outlined, size: 16, color: C.ink3),
                ]),
              ),
            ),
          );
        },
      );
}

Future<String?> pickDateStr(BuildContext context, String? cur, {bool time = false, DateTime? first}) async {
  final init = cur != null && cur.length >= 10 ? parseD(cur) : DateTime.now();
  final d = await showDatePicker(
    context: context,
    initialDate: init,
    firstDate: first ?? DateTime(2020),
    lastDate: DateTime(2035),
    locale: const Locale('vi'),
  );
  if (d == null) return null;
  if (!time) return dstr(d);
  if (!context.mounted) return null;
  final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(init));
  if (t == null) return null;
  return dtstr(DateTime(d.year, d.month, d.day, t.hour, t.minute));
}

/// Chọn tháng 'YYYY-MM'.
Future<String?> pickMonth(BuildContext context, String cur, {String min = '2025-01', String? max}) async {
  max ??= curYM();
  final ms = monthsRange(min, max).reversed.toList();
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: SizedBox(
        height: 380,
        child: ListView(children: [
          for (final m in ms)
            ListTile(
              dense: true,
              title: Text(fmtYM(m), style: TextStyle(fontWeight: m == cur ? FontWeight.w700 : FontWeight.w400, color: m == cur ? C.pri : C.ink)),
              trailing: m == cur ? const Icon(Icons.check, color: C.pri, size: 18) : null,
              onTap: () => Navigator.pop(ctx, m),
            ),
        ]),
      ),
    ),
  );
}

class SearchBox extends StatelessWidget {
  const SearchBox(this.value, this.onChanged, {super.key, this.ph = 'Tìm kiếm'});
  final String value, ph;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextFormField(
          initialValue: value,
          onChanged: onChanged,
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(hintText: tr(ph), prefixIcon: const Icon(Icons.search, size: 18, color: C.ink3), prefixIconConstraints: const BoxConstraints(minWidth: 34)),
        ),
      );
}

/* ---------- sheet & dialog ---------- */
/// Mở bottom sheet. builder nhận (ctx, setS) để tự cập nhật.
Future<R?> openSheet<R>(BuildContext context, {required String title, required List<Widget> Function(BuildContext ctx, StateSetter setS) body, List<Widget> Function(BuildContext ctx, StateSetter setS)? footer}) {
  return showModalBottomSheet<R>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: C.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) {
        final ft = footer?.call(ctx, setS);
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .9),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 6, 4),
                child: Row(children: [
                  Expanded(child: Text(tr(title), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                  IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close, color: C.ink2), tooltip: 'Đóng'),
                ]),
              ),
              Flexible(
                child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 4, 16, 12), children: body(ctx, setS)),
              ),
              if (ft != null && ft.isNotEmpty)
                SafeArea(
                  top: false,
                  child: Container(
                    decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.line))),
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                    child: BtnRow(ft),
                  ),
                ),
            ]),
          ),
        );
      },
    ),
  );
}

Future<bool> confirmBox(BuildContext context, {required String title, required String msg, String ok = 'Xác nhận', String cancel = 'Hủy', bool danger = false, Widget? extra}) async {
  final r = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Text(tr(title), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(tr(msg), style: const TextStyle(fontSize: 13.5, color: C.ink2)),
        ?extra,
      ]),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        BtnRow([
          Btn(cancel, () => Navigator.pop(ctx, false)),
          Btn(ok, () => Navigator.pop(ctx, true), kind: danger ? BtnKind.dangerFill : BtnKind.pri),
        ]),
      ],
    ),
  );
  return r == true;
}

/* ---------- dòng thời gian ---------- */
class Timeline extends StatelessWidget {
  const Timeline(this.items, {super.key});
  final List<(String time, String text)> items;
  @override
  Widget build(BuildContext context) => CardBox(
        child: Column(children: [
          for (var i = 0; i < items.length; i++)
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Column(children: [
                  Container(margin: const EdgeInsets.only(top: 5), width: 9, height: 9, decoration: BoxDecoration(color: i == items.length - 1 ? C.pri : C.line2, shape: BoxShape.circle)),
                  if (i < items.length - 1) Expanded(child: Container(width: 1.5, color: C.line)),
                ]),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: i < items.length - 1 ? 12 : 0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(items[i].$2, style: const TextStyle(fontSize: 13.5)),
                      Text(fmtDT(items[i].$1), style: const TextStyle(fontSize: 11.5, color: C.ink3)),
                    ]),
                  ),
                ),
              ]),
            ),
        ]),
      );
}

/* ---------- nhãn tổng tiền ---------- */
class PillSum extends StatelessWidget {
  const PillSum(this.items, {super.key});
  final List<(String, String, Color?)> items;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(radius), boxShadow: C.shadow),
        child: Row(children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) Container(width: 1, height: 28, color: C.line, margin: const EdgeInsets.symmetric(horizontal: 10)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr(items[i].$1), style: const TextStyle(fontSize: 11.5, color: C.ink3)),
                Text(tr(items[i].$2), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: items[i].$3 ?? C.ink)),
              ]),
            ),
          ],
        ]),
      );
}

/// Danh sách lựa chọn propOpts / roomOpts như bản HTML.
List<Opt> propOpts([bool all = false]) => [if (all) ('all', 'Tất cả nhà'), for (final p in L('properties')) (p['id'] as String, p['name'] as String)];
List<Opt> roomOpts(String pid, [bool all = false]) => [
      if (all) ('all', 'Tất cả phòng'),
      for (final r in roomsOf(pid)) (r['id'] as String, '${pid == 'all' ? '${prop(r['propId'])!['short']} · ' : ''}${r['code']}'),
    ];

/// Nút chọn nhỏ (filters) – dùng như <select class="inp sm">.
class MiniSelect extends StatelessWidget {
  const MiniSelect(this.value, this.opts, this.onChanged, {super.key});
  final String value;
  final List<Opt> opts;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => SelectBox(value: opts.any((o) => o.$1 == value) ? value : null, opts: opts, sm: true, onChanged: (v) => v == null ? null : onChanged(v));
}

class Gap extends StatelessWidget {
  const Gap([this.h = 12]);
  final double h;
  @override
  Widget build(BuildContext context) => SizedBox(height: h, width: h);
}

class Legend extends StatelessWidget {
  const Legend(this.items, {super.key});
  final List<(String, Color)> items;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 2),
        child: Wrap(spacing: 12, runSpacing: 4, children: [
          for (final it in items)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: it.$2, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 5),
              Text(it.$1, style: const TextStyle(fontSize: 12, color: C.ink2)),
            ]),
        ]),
      );
}

/// Liên kết dạng chữ xanh.
class Lnk extends StatelessWidget {
  const Lnk(this.text, this.onTap, {super.key, this.color = C.pri});
  final String text;
  final VoidCallback onTap;
  final Color color;
  @override
  Widget build(BuildContext context) => GestureDetector(onTap: onTap, child: Text(tr(text), style: TextStyle(fontSize: 12.5, color: color, fontWeight: FontWeight.w600)));
}


/// Chữ tự dịch sang tiếng Anh khi khách chọn English.
class T extends StatelessWidget {
  const T(this.s, {super.key, this.style, this.maxLines, this.overflow, this.textAlign});
  final String s;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;
  @override
  Widget build(BuildContext context) => Text(tr(s), style: style, maxLines: maxLines, overflow: overflow, textAlign: textAlign);
}

/// Nút chọn tháng/năm dạng cuộn (19_wheel.js). Giá trị 'YYYY-MM' hoặc 'all'.
class MonthPick extends StatelessWidget {
  const MonthPick(this.value, this.onChanged, {super.key, this.min = '2025-01', this.max, this.allLabel, this.pre = ''});
  final String value;
  final ValueChanged<String> onChanged;
  final String min;
  final String? max, allLabel;
  final String pre;
  @override
  Widget build(BuildContext context) {
    final label = value == 'all' ? (allLabel ?? 'Tất cả') : '$pre${fmtYM(value)}';
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () async {
        final r = await showMonthWheel(context, value, min: min, max: max ?? curYM(), allLabel: allLabel);
        if (r != null) onChanged(r);
      },
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(color: C.surface, border: Border.all(color: C.line2), borderRadius: BorderRadius.circular(8)),
        child: Row(children: [
          Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
          const Icon(Icons.unfold_more, size: 16, color: C.ink3),
        ]),
      ),
    );
  }
}

Future<String?> showMonthWheel(BuildContext context, String cur, {String min = '2025-01', String? max, String? allLabel}) {
  max ??= curYM();
  final y0 = int.parse(min.substring(0, 4)), y1 = int.parse(max.substring(0, 4));
  final years = [for (var y = y0; y <= y1; y++) y];
  var sel = cur == 'all' ? max : cur;
  var y = int.parse(sel.substring(0, 4)), m = int.parse(sel.substring(5));
  final yc = FixedExtentScrollController(initialItem: years.indexOf(y).clamp(0, years.length - 1));
  final mc = FixedExtentScrollController(initialItem: m - 1);
  String clamp(int yy, int mm) {
    var v = '$yy-${pad(mm)}';
    if (v.compareTo(min) < 0) v = min;
    if (v.compareTo(max!) > 0) v = max;
    return v;
  }

  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const Expanded(child: Text('Chọn tháng', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
              if (allLabel != null) TextButton(onPressed: () => Navigator.pop(ctx, 'all'), child: Text(allLabel)),
            ]),
            SizedBox(
              height: 176,
              child: Stack(children: [
                Center(child: Container(height: 44, decoration: BoxDecoration(color: C.priSoft, borderRadius: BorderRadius.circular(8)))),
                Row(children: [
                  Expanded(
                    child: ListWheelScrollView.useDelegate(
                      controller: mc,
                      itemExtent: 44,
                      physics: const FixedExtentScrollPhysics(),
                      onSelectedItemChanged: (i) => setS(() => m = i + 1),
                      childDelegate: ListWheelChildBuilderDelegate(childCount: 12, builder: (_, i) => Center(child: Text('Tháng ${i + 1}', style: TextStyle(fontSize: 16, fontWeight: m == i + 1 ? FontWeight.w700 : FontWeight.w400, color: m == i + 1 ? C.pri : C.ink2)))),
                    ),
                  ),
                  Expanded(
                    child: ListWheelScrollView.useDelegate(
                      controller: yc,
                      itemExtent: 44,
                      physics: const FixedExtentScrollPhysics(),
                      onSelectedItemChanged: (i) => setS(() => y = years[i]),
                      childDelegate: ListWheelChildBuilderDelegate(childCount: years.length, builder: (_, i) => Center(child: Text('${years[i]}', style: TextStyle(fontSize: 16, fontWeight: y == years[i] ? FontWeight.w700 : FontWeight.w400, color: y == years[i] ? C.pri : C.ink2)))),
                    ),
                  ),
                ]),
              ]),
            ),
            const SizedBox(height: 10),
            BtnRow([Btn('Hủy', () => Navigator.pop(ctx)), Btn.pri('Chọn ${fmtYM(clamp(y, m))}', () => Navigator.pop(ctx, clamp(y, m)))]),
          ]),
        ),
      ),
    ),
  );
}
