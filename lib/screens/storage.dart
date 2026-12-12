// Dung lượng bộ nhớ · ảnh & video – chuyển từ 18_storage.js (ChanHome v7).
import 'package:material_ui/material_ui.dart' hide Thumb;

import '../app.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../ui/images.dart';
import '../ui/widgets.dart';

const storageQuota = 500 * 1024 * 1024; // gói lưu trữ giả lập 500 MB
const mediaCats = {
  'profile': 'Hồ sơ khách (CCCD, hợp đồng)',
  'maint': 'Bảo trì & sửa chữa',
  'request': 'Phản ánh của khách',
  'expense': 'Chứng từ chi phí',
  'anon': 'Nhắc nhở ẩn danh',
  'video': 'Video',
};
const mediaColors = {
  'profile': Color(0xFF0B6E99),
  'maint': Color(0xFF22A06B),
  'request': Color(0xFF9DB3C2),
  'expense': Color(0xFFD9A441),
  'anon': Color(0xFFB57EDC),
  'video': Color(0xFFE25563),
};
const otherColor = Color(0xFF6B7684);

bool isForeign(J t) => t['nationality'] == 'foreign';

/// Ước lượng dung lượng ảnh (byte).
int dataBytes(dynamic src) {
  if (src is! String || src.isEmpty) return 0;
  if (src.startsWith('data:')) {
    final i = src.indexOf(',');
    return ((src.length - i - 1) * 0.75).round();
  }
  if (src.startsWith('sample:')) return src.contains('cccd') ? 62000 : 48000; // ảnh mẫu
  if (src.startsWith('gdrive:')) return 180000; // ảnh đã lên Drive (ước lượng)
  return 0;
}

String fmtBytes(num b) {
  if (b >= 1073741824) return '${(b / 1073741824).toStringAsFixed(2).replaceAll('.', ',')} GB';
  if (b >= 1048576) return '${(b / 1048576).toStringAsFixed(1).replaceAll('.', ',')} MB';
  if (b >= 1024) return '${(b / 1024).round()} KB';
  return '$b B';
}

class MediaItem {
  MediaItem({required this.kind, this.src, this.name, required this.bytes, required this.date, required this.cat, required this.label, required this.remove});
  final String kind, cat, label, date;
  final String? src, name;
  final int bytes;
  final VoidCallback remove;
}

List<MediaItem> mediaIndex() {
  final out = <MediaItem>[];
  void arr(List? list, String date, String cat, String label) {
    for (final src in List.of(list ?? const [])) {
      if (src == null) continue;
      out.add(MediaItem(kind: 'img', src: '$src', bytes: dataBytes(src), date: date, cat: cat, label: label, remove: () => list!.remove(src)));
    }
  }

  for (final t in L('tenants')) {
    final c = (t['cccdImgs'] as Map?) ?? {};
    for (final s in const ['front', 'back']) {
      if (c[s] != null) {
        out.add(MediaItem(kind: 'img', src: c[s], bytes: dataBytes(c[s]), date: t['moveIn'] ?? '', cat: 'profile', label: '${isForeign(t) ? 'Hộ chiếu' : 'CCCD'} · ${t['name']}', remove: () => c[s] = null));
      }
    }
    arr(t['contractImgs'], t['moveIn'] ?? '', 'profile', 'Hợp đồng · ${t['name']}');
  }
  for (final m in L('maint')) {
    final lab = '${room(m['roomId'])?['code'] ?? 'Khu chung'} · ${m['content']}';
    arr(m['images'], m['date'], 'maint', 'Báo hỏng · $lab');
    if (m['resolution'] != null) arr(m['resolution']['images'], m['resolution']['date'] ?? m['date'], 'maint', 'Sau sửa chữa · $lab');
    if (m['videoName'] != null) {
      out.add(MediaItem(kind: 'video', name: m['videoName'], bytes: toNum(m['videoSize']).toInt(), date: '${m['videoAt'] ?? m['date']}'.substring(0, 10), cat: 'video', label: 'Video · $lab', remove: () {
        m['videoName'] = null;
        m['videoSize'] = null;
      }));
    }
  }
  for (final c in L('complaints')) {
    arr(c['images'], c['date'], 'request', 'Phản ánh · ${c['content']}');
  }
  for (final e in L('varExp')) {
    final r = e['receipt'];
    if (r is List) {
      arr(r, e['date'], 'expense', 'Chứng từ · ${e['type']} ${e['equip']}');
    } else if (r != null) {
      out.add(MediaItem(kind: 'img', src: '$r', bytes: dataBytes(r), date: e['date'], cat: 'expense', label: 'Chứng từ · ${e['type']}', remove: () => e['receipt'] = null));
    }
  }
  final fx = (db['fixed'] as Map?) ?? {};
  for (final pid in fx.keys) {
    for (final ym in (fx[pid] as Map).keys) {
      final pr = (fx[pid][ym]['proof'] as Map?) ?? {};
      for (final k in pr.keys) {
        arr(pr[k]['imgs'], '$ym-28', 'expense', 'Chi phí cố định · $k ${fmtYM(ym)}');
      }
    }
  }
  for (final a in L('anon')) {
    arr(a['imgs'], '${a['time']}'.substring(0, 10), 'anon', 'Nhắc nhở ẩn danh');
    if (a['report'] != null) arr(a['report']['imgs'], '${a['report']['time']}'.substring(0, 10), 'anon', 'Báo cáo nhắc nhở');
  }
  return out;
}

class StorageStats {
  StorageStats(this.items, this.by, this.otherB);
  final List<MediaItem> items;
  final Map<String, (int, int)> by; // n, bytes
  final int otherB;
  int get used => items.fold(0, (s, m) => s + m.bytes) + otherB;
  int get free => (storageQuota - used).clamp(0, storageQuota);
}

StorageStats storageStats() {
  final items = mediaIndex();
  final by = {for (final k in mediaCats.keys) k: (0, 0)};
  for (final m in items) {
    final v = by[m.cat]!;
    by[m.cat] = (v.$1 + 1, v.$2 + m.bytes);
  }
  // dữ liệu chữ (hóa đơn, tin nhắn…) ~ 1 KB / bản ghi
  var n = 0;
  for (final k in const ['tenants', 'invoices', 'messages', 'notifs', 'tnotifs', 'varExp', 'maint', 'batches', 'broadcasts', 'rooms']) {
    n += ((db[k] as List?) ?? const []).length;
  }
  return StorageStats(items, by, n * 1024 + 2 * 1048576);
}

List<MediaItem> oldMedia(int months) {
  final cut = addMonths(today(), -months);
  return mediaIndex().where((m) => m.cat != 'profile' && m.date.isNotEmpty && sLt(m.date, cut)).toList();
}

class StorageBar extends StatelessWidget {
  const StorageBar(this.st, {super.key, this.big = false});
  final StorageStats st;
  final bool big;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: Container(
          height: big ? 14 : 10,
          color: C.graySoft,
          child: LayoutBuilder(
            builder: (_, c) => Row(children: [
              for (final k in mediaCats.keys)
                if (st.by[k]!.$2 > 0) Container(width: c.maxWidth * (st.by[k]!.$2 / storageQuota).clamp(.006, 1.0), color: mediaColors[k]),
              if (st.otherB > 0) Container(width: c.maxWidth * (st.otherB / storageQuota).clamp(.004, 1.0), color: otherColor),
            ]),
          ),
        ),
      );
}

/// Thẻ bộ nhớ ở Tổng quan › Tài khoản.
class StorageCard extends StatelessWidget {
  const StorageCard({super.key});
  @override
  Widget build(BuildContext context) {
    final st = storageStats();
    return Material(
      color: C.surface,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        borderRadius: BorderRadius.circular(radius),
        onTap: () => nav(context, const StorageScreen()),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), boxShadow: C.shadow),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(child: Text('Dung lượng bộ nhớ', style: TextStyle(fontWeight: FontWeight.w700))),
              Text('${fmtBytes(st.used)} / ${fmtBytes(storageQuota)}', style: tS),
            ]),
            const Gap(8),
            StorageBar(st),
            const Gap(6),
            Row(children: [
              Expanded(child: Text.rich(TextSpan(style: const TextStyle(fontSize: 12.5), children: [const TextSpan(text: 'Đã dùng '), TextSpan(text: '${(st.used / storageQuota * 100).toStringAsFixed(1).replaceAll('.', ',')}%', style: const TextStyle(fontWeight: FontWeight.w700))]))),
              Text.rich(TextSpan(style: const TextStyle(fontSize: 12.5), children: [const TextSpan(text: 'Còn trống '), TextSpan(text: fmtBytes(st.free), style: const TextStyle(fontWeight: FontWeight.w700))])),
            ]),
            const Gap(8),
            const Text('Quản lý & xóa ảnh/video cũ ›', style: TextStyle(fontSize: 12.5, color: C.pri, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}

class StorageScreen extends StatefulWidget {
  const StorageScreen({super.key});
  @override
  State<StorageScreen> createState() => _StorageState();
}

class _StorageState extends State<StorageScreen> with Watch {
  final fm = FormCtl({'months': '6'});
  @override
  void dispose() {
    fm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: fm,
        builder: (_, _) {
          final st = storageStats();
          final n = int.tryParse(fm.s('months')) ?? 0;
          final ok = n >= 1 && n <= 120;
          final old = ok ? (oldMedia(n)..sort((a, b) => a.date.compareTo(b.date))) : <MediaItem>[];
          final oldB = old.fold<int>(0, (s, m) => s + m.bytes);
          final byOld = <String, (int, int)>{};
          for (final m in old) {
            final v = byOld[m.cat] ?? (0, 0);
            byOld[m.cat] = (v.$1 + 1, v.$2 + m.bytes);
          }
          return Scr(
            title: 'Dung lượng bộ nhớ',
            body: [
              CardBox(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Đã dùng', style: tS), Text(fmtBytes(st.used), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))])),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [const Text('Còn trống', style: tS), Text(fmtBytes(st.free), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: C.green))]),
                  ]),
                  const Gap(10),
                  StorageBar(st, big: true),
                  const Gap(4),
                  const Text('Gói lưu trữ 500 MB (giả lập)', style: tS),
                  const Gap(10),
                  for (final k in mediaCats.keys)
                    _legend(mediaColors[k]!, mediaCats[k]!, st.by[k]!.$1 > 0 ? '${st.by[k]!.$1} · ${fmtBytes(st.by[k]!.$2)}' : '—'),
                  _legend(otherColor, 'Dữ liệu khác (hóa đơn, tin nhắn…)', fmtBytes(st.otherB)),
                ]),
              ),
              const Sec('Xóa ảnh & video cũ'),
              CardBox(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FText(fm, 'months', 'Xóa ảnh & video cũ hơn', number: true, suf: 'tháng', ph: 'VD: 6', onChanged: (_) => fm.refresh(), hint: 'Trước ngày ${ok ? fmtDate(addMonths(today(), -n)) : '…'}. Không xóa ảnh trong hồ sơ khách (CCCD/hộ chiếu, hợp đồng).'),
                  Wrap(spacing: 6, children: [for (final m in const [3, 6, 12, 24]) ChipX('$m tháng', fm.s('months') == '$m', () => fm.set('months', '$m'))]),
                  const Gap(12),
                  if (!ok)
                    const Text('Nhập số tháng từ 1 đến 120', style: TextStyle(fontSize: 12.5, color: C.red))
                  else if (old.isNotEmpty) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: C.redSoft, borderRadius: BorderRadius.circular(8)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Có thể xóa', style: tS),
                        Text(fmtBytes(oldB), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                        Text('${old.length} mục · ${old.where((m) => m.kind == 'video').length} video · ${old.where((m) => m.kind == 'img').length} ảnh', style: const TextStyle(fontSize: 12.5)),
                      ]),
                    ),
                    const Gap(10),
                    KVList([for (final e in byOld.entries) KVRow(mediaCats[e.key]!, '${e.value.$1} · ${fmtBytes(e.value.$2)}')]),
                  ] else
                    Note('Không có ảnh/video nào cũ hơn $n tháng.'),
                ]),
              ),
              if (ok && old.isNotEmpty) ...[
                Sec('Sẽ bị xóa · ${old.length}'),
                ListBox([
                  for (final m in old.take(40))
                    RowItem(
                      leading: m.kind == 'img' ? Thumb(m.src!, w: 56, h: 40) : const CodeChip('VIDEO'),
                      title: m.label,
                      sub: '${fmtDate(m.date)} · ${fmtBytes(m.bytes)}',
                    ),
                  if (old.length > 40) RowItem(title: '… và ${old.length - 40} mục khác'),
                ]),
              ],
            ],
            footer: old.isNotEmpty
                ? ActionBar(children: [
                    Btn('Xóa ${old.length} mục · ${fmtBytes(oldB)}', () async {
                      if (!await confirmBox(context, title: 'Xóa ảnh & video cũ?', msg: 'Xóa vĩnh viễn ${old.length} ảnh/video cũ hơn $n tháng (${fmtBytes(oldB)}). Ảnh trong hồ sơ khách được giữ nguyên. Không thể hoàn tác.', ok: 'Xóa vĩnh viễn', danger: true)) return;
                      for (final m in old) {
                        m.remove();
                      }
                      notify('system', 'Dọn bộ nhớ', 'Đã xóa ${old.length} ảnh/video cũ hơn $n tháng, giải phóng ${fmtBytes(oldB)}.');
                      commit();
                      toast('Đã giải phóng ${fmtBytes(oldB)}');
                    }, kind: BtnKind.danger, block: true),
                  ])
                : null,
          );
        },
      );

  Widget _legend(Color c, String l, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          Expanded(child: Text(l, style: const TextStyle(fontSize: 12.5, color: C.ink2))),
          Text(v, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
        ]),
      );
}

/// Xóa riêng một ảnh (chủ nhà, từ khung xem ảnh).
Future<void> mediaDelete(BuildContext context, String src) async {
  final hits = mediaIndex().where((m) => m.src == src).toList();
  if (!await confirmBox(context, title: 'Xóa ảnh này?', msg: hits.isNotEmpty ? 'Ảnh sẽ bị xóa vĩnh viễn khỏi: ${hits.first.label}${hits.length > 1 ? ' và ${hits.length - 1} chỗ khác' : ''}.' : 'Ảnh sẽ bị xóa vĩnh viễn.', ok: 'Xóa ảnh', danger: true)) return;
  for (final m in hits) {
    m.remove();
  }
  commit();
  toast('Đã xóa ảnh');
}

/// Thẻ video đính kèm (chủ nhà xóa được).
Widget videoChip(BuildContext context, J m, {bool owner = false}) {
  if (m['videoName'] == null) return const SizedBox();
  return Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(children: [
      const CodeChip('VIDEO'),
      const SizedBox(width: 8),
      Expanded(child: Text('${m['videoName']}${toNum(m['videoSize']) > 0 ? ' · ${fmtBytes(toNum(m['videoSize']))}' : ''}', style: const TextStyle(fontSize: 12.5))),
      if (owner)
        Lnk('Xóa', () async {
          if (!await confirmBox(context, title: 'Xóa video này?', msg: '${m['videoName']}${toNum(m['videoSize']) > 0 ? ' · ${fmtBytes(toNum(m['videoSize']))}' : ''} sẽ bị xóa vĩnh viễn.', ok: 'Xóa video', danger: true)) return;
          m['videoName'] = null;
          m['videoSize'] = null;
          commit();
          toast('Đã xóa video');
        }, color: C.red),
    ]),
  );
}

/// Xóa khách → xóa toàn bộ ảnh hồ sơ.
void purgeTenantMedia(J t) {
  t['cccdImgs'] = {'front': null, 'back': null};
  t['contractImgs'] = <dynamic>[];
  t['avatar'] = null;
}

/// Dữ liệu mẫu: vài video cũ để thử dọn bộ nhớ.
void seedVideos() {
  if (db['videoSeeded'] == true) return;
  db['videoSeeded'] = true;
  final done = L('maint').where((m) => m['status'] == 'done').toList()..sort((a, b) => (a['date'] as String).compareTo(b['date']));
  const seed = [(0, 'may_lanh_chay_nuoc.mp4', 38.4, 15), (1, 'bon_cau_ro_ri.mp4', 21.7, 11), (2, 'o_dien_chap_chon.mp4', 12.9, 8), (3, 'cua_cuon_ket.mp4', 17.3, 4)];
  for (final s in seed) {
    if (s.$1 < done.length) {
      final m = done[s.$1];
      m['videoName'] = s.$2;
      m['videoSize'] = (s.$3 * 1048576).round();
      m['videoAt'] = '${addMonths(today(), -s.$4)}T10:00';
    }
  }
  final open = L('maint').cast<J?>().firstWhere((m) => m!['status'] != 'done' && m['tenantId'] != null, orElse: () => null);
  if (open != null) {
    open['videoName'] = 'den_hanh_lang_nhap_nhay.mp4';
    open['videoSize'] = (9.2 * 1048576).round();
    open['videoAt'] = '${open['date']}T10:00';
  }
}
