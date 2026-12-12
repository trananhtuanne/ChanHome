// Tải ảnh CCCD / hộ chiếu (.zip) – chuyển từ 21_cccdzip.js (ChanHome v7).
// Chọn nhà (một/nhiều), quốc tịch; mỗi nhà một thư mục, tên ảnh = phòng_tên_số giấy tờ_mặt, kèm danh sách Excel.
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart' show Excel, TextCellValue;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../app.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../ui/images.dart';
import '../ui/widgets.dart';
import 'owner_tenants.dart';
import 'properties.dart' show swRow;
import 'storage.dart' show dataBytes, fmtBytes;

List<J> cccdScope(List<String> props, String nat) {
  final ps = props.isNotEmpty ? props : [for (final p in L('properties')) p['id'] as String];
  return L('tenants').where((t) => t['status'] == 'active' && ps.contains(t['propId']) && (nat == 'all' || (t['nationality'] ?? 'vn') == nat)).toList()
    ..sort((a, b) => '${a['propId']}${unitFull(a['roomId'], a['box'])}'.compareTo('${b['propId']}${unitFull(b['roomId'], b['box'])}'));
}

List<String> cccdImgsOf(J t) {
  final c = (t['cccdImgs'] as Map?) ?? {};
  return [for (final s in const ['front', 'back']) if (c[s] != null) '${c[s]}'];
}

String safeName(String s) => unaccent(s).replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_').replaceAll(RegExp(r'_+'), '_').replaceAll(RegExp(r'^_|_$'), '');

Future<void> cccdZipSheet(BuildContext context) async {
  var props = <String>[];
  var nat = 'all';
  var xl = true;
  var busy = false;
  await openSheet(
    context,
    title: 'Tải CCCD (.zip)',
    body: (ctx, setS) {
      final list = cccdScope(props, nat);
      final has = list.where((t) => cccdImgsOf(t).isNotEmpty).toList();
      final miss = list.where((t) => cccdImgsOf(t).isEmpty).toList();
      final imgs = [for (final t in has) ...cccdImgsOf(t)];
      final bytes = imgs.fold<int>(0, (s, x) => s + dataBytes(x));
      return [
        Field(
          label: 'Nhà',
          hint: 'Chọn được nhiều nhà.',
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            ChipX('Tất cả nhà', props.isEmpty, () => setS(() => props = [])),
            for (final p in L('properties'))
              ChipX(p['name'], props.contains(p['id']), () => setS(() {
                    props.contains(p['id']) ? props.remove(p['id']) : props.add(p['id']);
                    if (props.length == L('properties').length) props = [];
                  })),
          ]),
        ),
        Field(
          label: 'Quốc tịch',
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            for (final o in const [('all', 'Tất cả'), ('vn', 'Khách Việt Nam (CCCD)'), ('foreign', 'Khách nước ngoài (hộ chiếu)')]) ChipX(o.$2, nat == o.$1, () => setS(() => nat = o.$1)),
          ]),
        ),
        swRow('Kèm danh sách Excel', 'Họ tên, phòng, số giấy tờ, SĐT… để đối chiếu', xl, (v) => setS(() => xl = v)),
        CardBox(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('${has.length} khách · ${imgs.length} ảnh', style: const TextStyle(fontWeight: FontWeight.w700))),
              Text('≈ ${fmtBytes(bytes)}', style: tS),
            ]),
            const Gap(4),
            const Text('Khách đang ở. Mỗi nhà một thư mục, ảnh đặt tên theo phòng, tên khách và số giấy tờ.', style: tS),
          ]),
        ),
        if (miss.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: C.amberSoft, borderRadius: BorderRadius.circular(8), border: const Border(left: BorderSide(color: C.amber, width: 3))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${miss.length} khách chưa có ảnh giấy tờ — bấm tên để mở hồ sơ bổ sung:', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              const Gap(6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final t in miss)
                  ChipX('${unitFull(t['roomId'], t['box'])} · ${t['name']}', false, () {
                    Navigator.pop(ctx);
                    nav(context, TenantDetailScreen(t['id']));
                  }),
              ]),
            ]),
          ),
        if (busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator(color: C.pri)),
      ];
    },
    footer: (ctx, setS) {
      final n = cccdScope(props, nat).where((t) => cccdImgsOf(t).isNotEmpty).length;
      return [
        Btn('Hủy', () => Navigator.pop(ctx)),
        Btn.pri('Tải về', n == 0 || busy
            ? null
            : () async {
                setS(() => busy = true);
                try {
                  final (data, nImg, nT) = await _buildZip(props, nat, xl);
                  final name = 'ChanHome_CCCD_${today()}.zip';
                  await SharePlus.instance.share(ShareParams(files: [XFile.fromData(data, mimeType: 'application/zip', name: name)], fileNameOverrides: [name], subject: 'Ảnh CCCD khách thuê'));
                  if (ctx.mounted) Navigator.pop(ctx);
                  toast('Đã tải $nImg ảnh của $nT khách');
                } catch (e) {
                  toast('Không tạo được file: $e', 'alert');
                  setS(() => busy = false);
                }
              }, icon: 'download'),
      ];
    },
  );
}

Future<(Uint8List, int, int)> _buildZip(List<String> props, String nat, bool xl) async {
  final list = cccdScope(props, nat).where((t) => cccdImgsOf(t).isNotEmpty).toList();
  final arc = Archive();
  final used = <String>{};
  final byT = <String, List<String>>{};
  var nImg = 0;
  for (final t in list) {
    final fg = isForeign(t);
    final c = (t['cccdImgs'] as Map?) ?? {};
    final base = '${safeName(propName(t['propId']))}/${safeName('${room(t['roomId'])?['code'] ?? ''}${(t['box'] ?? '') != '' ? '-${t['box']}' : ''}_${t['name']}_${t['cccd'] ?? ''}')}';
    for (final s in [('front', fg ? 'trang-thong-tin' : 'truoc'), ('back', fg ? 'thi-thuc' : 'sau')]) {
      if (c[s.$1] == null) continue;
      final img = await imageBytes('${c[s.$1]}');
      if (img == null) continue;
      var n = '${base}_${s.$2}.${img.$2}';
      var k = 2;
      while (used.contains(n)) {
        n = '${base}_${s.$2}(${k++}).${img.$2}';
      }
      used.add(n);
      (byT[t['id']] ??= []).add(n.split('/').last);
      arc.addFile(ArchiveFile(n, img.$1.length, img.$1));
      nImg++;
    }
  }
  if (xl) {
    const head = ['Nhà', 'Phòng', 'Box', 'Họ tên', 'Quốc tịch', 'Số CCCD / Hộ chiếu', 'Số điện thoại', 'Email', 'Biển số xe', 'Ngày vào ở', 'Ngày hết hạn', 'Tên ảnh'];
    final ex = Excel.createExcel();
    final sh = ex['CCCD'];
    ex.setDefaultSheet('CCCD');
    for (final n in ex.tables.keys.toList()) {
      if (n != 'CCCD') ex.delete(n);
    }
    sh.appendRow([for (final h in head) TextCellValue(h)]);
    for (final t in cccdScope(props, nat)) {
      sh.appendRow([
        for (final v in [
          propName(t['propId']), room(t['roomId'])?['code'] ?? '', t['box'] ?? '', t['name'], isForeign(t) ? ((t['country'] ?? '') != '' ? t['country'] : 'Nước ngoài') : 'Việt Nam',
          t['cccd'] ?? '', t['phone'] ?? '', t['email'] ?? '', t['plate'] ?? '', fmtDate(t['moveIn']), fmtDate(contractEnd(t)), byT[t['id']]?.join(', ') ?? 'Chưa có ảnh',
        ])
          TextCellValue('$v'),
      ]);
    }
    const widths = [22, 7, 7, 22, 12, 16, 13, 24, 12, 11, 11, 60];
    for (var i = 0; i < widths.length; i++) {
      sh.setColumnWidth(i, widths[i].toDouble());
    }
    final b = ex.encode()!;
    arc.addFile(ArchiveFile('danh_sach.xlsx', b.length, b));
  }
  final data = ZipEncoder().encode(arc)!;
  return (Uint8List.fromList(data), nImg, list.length);
}
