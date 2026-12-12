// Khung chat dùng chung chủ nhà & khách – chuyển từ chatView()/composer() trong 07_owner_tenants.js.
import 'package:material_ui/material_ui.dart';

import '../core/i18n.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../ui/images.dart';
import '../ui/widgets.dart';
import 'owner_overview.dart' show AnonReportBlock;

const emojis = ['😀', '😂', '😊', '🙏', '👍', '👌', '❤️', '😅', '😢', '😡', '🎉', '🔥', '✅', '⚠️', '💧', '⚡', '🔧', '🏠', '💰', '📄', '⏰', '🙂', '😴', '🤝'];

class ChatPane extends StatefulWidget {
  const ChatPane({super.key, required this.tid, required this.viewer, this.header});
  final String tid, viewer; // viewer: 'owner' | 'tenant'
  final Widget? header;
  @override
  State<ChatPane> createState() => _ChatPaneState();
}

class _ChatPaneState extends State<ChatPane> with Watch {
  final ctl = TextEditingController();
  final scroll = ScrollController();
  bool emoji = false;
  int _lastCount = -1;

  @override
  void dispose() {
    ctl.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _jump() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
      });

  void send() {
    final text = ctl.text.trim();
    if (text.isEmpty) {
      toast('Nhập nội dung tin nhắn', 'info');
      return;
    }
    (db['messages'] as List).add({'id': uid('ms'), 'tenantId': widget.tid, 'from': widget.viewer, 'text': text, 'time': nowStr()});
    if (widget.viewer == 'owner') tnotify(widget.tid, 'chat', 'Tin nhắn từ chủ nhà', text, {'kind': 'chat'});
    ctl.clear();
    emoji = false;
    commit();
  }

  @override
  Widget build(BuildContext context) {
    final tid = widget.tid, viewer = widget.viewer;
    final t = tenant(tid);
    final items = <(String, J?, J?)>[
      for (final m in L('messages').where((m) => m['tenantId'] == tid)) (m['time'] as String, m, null),
      if (viewer == 'owner')
        for (final a in L('anon').where((a) => a['toTenantId'] == tid || a['fromTenantId'] == tid)) (a['time'] as String, null, a),
    ]..sort((x, y) => x.$1.compareTo(y.$1));
    if (items.length != _lastCount) {
      _lastCount = items.length;
      _jump();
    }
    final children = <Widget>[];
    if (viewer == 'owner') {
      children.add(const Padding(
        padding: EdgeInsets.only(bottom: 4),
        child: Center(
          child: Legend([('Chủ nhà', C.pri), ('Tin nhắn khách', Color(0xFFFFFFFF)), ('Phản ánh ẩn danh', C.violetSoft), ('Hệ thống', C.graySoft)]),
        ),
      ));
    }
    var last = '';
    for (final it in items) {
      final d = it.$1.substring(0, 10);
      if (d != last) {
        children.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Center(child: Text(d == today() ? tr('Hôm nay') : fmtDate(d), style: const TextStyle(fontSize: 11.5, color: C.ink3, fontWeight: FontWeight.w600))),
        ));
        last = d;
      }
      final hm = it.$1.substring(11, 16);
      if (it.$3 != null) {
        final a = it.$3!;
        final toMe = a['toTenantId'] == tid;
        final from = tenant(a['fromTenantId']);
        children.add(Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(color: C.violetSoft, border: Border.all(color: const Color(0xFFC9B8EE)), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.theater_comedy_outlined, size: 13, color: C.violet),
              const SizedBox(width: 5),
              Expanded(child: Text(toMe ? 'Nhắc nhở ẩn danh khách này nhận được' : 'Khách này đã gửi nhắc nhở ẩn danh', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: C.violet))),
            ]),
            const SizedBox(height: 3),
            Text(a['content'], style: const TextStyle(fontSize: 13.5)),
            if (((a['imgs'] as List?) ?? const []).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: ThumbRow(a['imgs'])),
            AnonReportBlock(a, forOwner: true),
            if (a['report'] != null && a['report']['seenAt'] == null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Btn('Đánh dấu đã xem báo cáo', () {
                  a['report']['seenAt'] = nowStr();
                  commit();
                  toast('Đã đánh dấu đã xem');
                }, sm: true),
              ),
            const SizedBox(height: 3),
            Text('$hm · ${toMe ? 'Người gửi: ${tenantName(a['fromTenantId'])} (${from == null ? '—' : unitCode(from['roomId'], from['box'])})' : 'Người nhận: ${tenantName(a['toTenantId'])}'} — chỉ chủ nhà thấy danh tính', style: const TextStyle(fontSize: 10.5, color: C.ink3)),
          ]),
        ));
        continue;
      }
      final m = it.$2!;
      if (m['from'] == 'system') {
        children.add(Center(
          child: Container(
            margin: const EdgeInsets.only(bottom: 6),
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .8),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(color: C.graySoft, borderRadius: BorderRadius.circular(8)),
            child: Column(children: [
              Text(m['text'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: C.ink2)),
              Text(hm, style: const TextStyle(fontSize: 10.5, color: C.ink3)),
            ]),
          ),
        ));
        continue;
      }
      final mine = m['from'] == viewer;
      children.add(Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 6),
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .72),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            color: mine ? C.priSoft : C.surface,
            border: Border.all(color: mine ? C.priLine : C.line),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(12),
              topRight: const Radius.circular(12),
              bottomLeft: Radius.circular(mine ? 12 : 4),
              bottomRight: Radius.circular(mine ? 4 : 12),
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m['text'], style: TextStyle(fontSize: 13.5, color: mine ? C.deep : C.ink, height: 1.35)),
            const SizedBox(height: 3),
            Text('$hm${mine ? '' : ' · ${m['from'] == 'owner' ? 'Chủ nhà' : (t?['name'] ?? '')}'}', style: TextStyle(fontSize: 10.5, color: mine ? C.deepSub : C.ink3)),
          ]),
        ),
      ));
    }
    if (items.isEmpty) {
      children.add(Empty('chat', 'Chưa có tin nhắn', viewer == 'owner' ? 'Bắt đầu trò chuyện với ${t?['name'] ?? ''}' : 'Gửi tin nhắn cho chủ nhà'));
    }
    return Column(children: [
      ?widget.header,
      Expanded(child: ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(14, 10, 14, 10), children: children)),
      if (emoji)
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 10),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: C.surface, border: Border.all(color: C.line), borderRadius: BorderRadius.circular(12), boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 24, offset: Offset(0, 8))]),
          child: GridView.count(
            crossAxisCount: 8,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final e in emojis)
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => setState(() {
                    ctl.text += e;
                    ctl.selection = TextSelection.collapsed(offset: ctl.text.length);
                    emoji = false;
                  }),
                  child: Center(child: Text(e, style: const TextStyle(fontSize: 20))),
                ),
            ],
          ),
        ),
      Container(
        decoration: const BoxDecoration(color: C.surface, border: Border(top: BorderSide(color: C.line))),
        padding: const EdgeInsets.fromLTRB(6, 8, 10, 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          IconButton(tooltip: 'Biểu tượng cảm xúc', onPressed: () => setState(() => emoji = !emoji), icon: const Icon(Icons.emoji_emotions_outlined, color: C.ink2)),
          Expanded(
            child: TextField(
              controller: ctl,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => send(),
              decoration: InputDecoration(hintText: 'Nhập tin nhắn…', border: OutlineInputBorder(borderRadius: BorderRadius.circular(20)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: C.line2))),
            ),
          ),
          const SizedBox(width: 6),
          Material(
            color: C.pri,
            shape: const CircleBorder(),
            child: InkWell(customBorder: const CircleBorder(), onTap: send, child: const Padding(padding: EdgeInsets.all(10), child: Icon(Icons.send, size: 18, color: Colors.white))),
          ),
        ]),
      ),
    ]);
  }
}
