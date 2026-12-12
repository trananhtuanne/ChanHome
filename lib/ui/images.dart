// Ảnh: ảnh mẫu (vẽ bằng code), ảnh tải lên (base64), xem phóng to, chọn ảnh, QR.
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../data/sheets_sync.dart';

import '../core/util.dart';
import 'widgets.dart';

final _memCache = <String, Uint8List>{};

/// Hiển thị một ảnh theo chuỗi nguồn (sample:… hoặc data:…base64).
class AppImage extends StatelessWidget {
  const AppImage(this.src, {super.key, this.fit = BoxFit.cover});
  final String src;
  final BoxFit fit;
  @override
  Widget build(BuildContext context) {
    if (src.startsWith('sample:')) {
      final p = src.split(':');
      final kind = p[1], arg = p[2], name = p.sublist(3).join(':');
      return FittedBox(
        fit: fit,
        clipBehavior: Clip.hardEdge,
        child: kind == 'cccd'
            ? SizedBox(width: 480, height: 304, child: CustomPaint(painter: _CccdPainter(name, arg == 'front')))
            : SizedBox(width: 400, height: 520, child: CustomPaint(painter: _ContractPainter(name, arg))),
      );
    }
    if (src.startsWith('gdrive:')) {
      return FutureBuilder<String?>(
        future: SheetsSync.i.image(src),
        builder: (_, s) => s.data != null
            ? AppImage(s.data!, fit: fit)
            : Container(color: C.surface2, child: Center(child: s.connectionState == ConnectionState.done ? const Icon(Icons.cloud_off_outlined, color: C.ink3) : const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: C.pri)))),
      );
    }
    if (src.startsWith('data:')) {
      final bytes = _memCache.putIfAbsent(src, () => base64Decode(src.substring(src.indexOf(',') + 1)));
      return Image.memory(bytes, fit: fit, gaplessPlayback: true);
    }
    return Container(color: C.surface2, child: const Icon(Icons.image_outlined, color: C.ink3));
  }
}

void _txt(Canvas c, String s, Offset o, double size, Color color, {bool bold = false, bool center = false, double maxW = 440}) {
  final tp = TextPainter(
    text: TextSpan(text: s, style: TextStyle(fontSize: size, color: color, fontWeight: bold ? FontWeight.w700 : FontWeight.w400)),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxW);
  tp.paint(c, center ? Offset(o.dx - tp.width / 2, o.dy - tp.height) : Offset(o.dx, o.dy - tp.height));
}

void _rr(Canvas c, double x, double y, double w, double h, double r, Color col) =>
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)), Paint()..color = col);

class _CccdPainter extends CustomPainter {
  _CccdPainter(this.name, this.front);
  final String name;
  final bool front;
  @override
  void paint(Canvas c, Size s) {
    _rr(c, 0, 0, 480, 304, 18, front ? const Color(0xFFE9EFE9) : const Color(0xFFE8ECF2));
    final dash = Paint()
      ..color = const Color(0xFFB9C4BC)
      ..style = PaintingStyle.stroke;
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(14, 14, 452, 276), const Radius.circular(12)), dash);
    if (front) {
      _rr(c, 34, 78, 110, 140, 8, const Color(0xFFCFD8D1));
      c.drawCircle(const Offset(89, 128), 26, Paint()..color = const Color(0xFFB4C0B7));
      _rr(c, 56, 164, 66, 40, 18, const Color(0xFFB4C0B7));
      _rr(c, 166, 86, 220, 12, 6, const Color(0xFFBFC9C1));
      _rr(c, 166, 112, 180, 10, 5, const Color(0xFFCFD8D1));
      _rr(c, 166, 134, 240, 10, 5, const Color(0xFFCFD8D1));
      _rr(c, 166, 156, 160, 10, 5, const Color(0xFFCFD8D1));
    } else {
      _rr(c, 34, 60, 300, 10, 5, const Color(0xFFC9D1DC));
      _rr(c, 34, 82, 240, 10, 5, const Color(0xFFC9D1DC));
      _rr(c, 360, 52, 86, 86, 6, const Color(0xFFC9D1DC));
      for (final y in [200.0, 220.0, 240.0]) {
        _rr(c, 34, y, 412, 10, 5, const Color(0xFFD5DBE4));
      }
    }
    _txt(c, 'ẢNH MẪU · ${front ? 'MẶT TRƯỚC' : 'MẶT SAU'} CCCD', const Offset(240, 46), 17, const Color(0xFF5B6A60), bold: true, center: true);
    _txt(c, unaccent(name).toUpperCase(), Offset(front ? 166 : 34, front ? 254 : 174), 15, const Color(0xFF5B6A60), maxW: 290);
  }

  @override
  bool shouldRepaint(covariant _CccdPainter o) => o.name != name || o.front != front;
}

class _ContractPainter extends CustomPainter {
  _ContractPainter(this.name, this.page);
  final String name, page;
  @override
  void paint(Canvas c, Size s) {
    c.drawRect(const Rect.fromLTWH(0, 0, 400, 520), Paint()..color = const Color(0xFFFBFBF8));
    c.drawRect(const Rect.fromLTWH(.5, .5, 399, 519), Paint()
      ..color = const Color(0xFFD3D8D0)
      ..style = PaintingStyle.stroke);
    _txt(c, 'HỢP ĐỒNG THUÊ PHÒNG', const Offset(200, 62), 17, const Color(0xFF33403A), bold: true, center: true);
    _txt(c, 'Trang $page · $name · ảnh mẫu', const Offset(200, 86), 12, const Color(0xFF7A857F), center: true, maxW: 360);
    for (var i = 0; i < 14; i++) {
      _rr(c, 40, 110.0 + i * 22, i % 4 == 3 ? 180 : 320, 8, 4, const Color(0xFFD8DDD6));
    }
    final st = Paint()
      ..color = const Color(0xFFC6CCC4)
      ..style = PaintingStyle.stroke;
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(40, 440, 120, 44), const Radius.circular(4)), st);
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(240, 440, 120, 44), const Radius.circular(4)), st);
  }

  @override
  bool shouldRepaint(covariant _ContractPainter o) => o.name != name || o.page != page;
}

/// Chủ nhà được xóa ảnh từ khung xem ảnh (gán khi đăng nhập chủ nhà).
Future<void> Function(BuildContext context, String src)? lightboxDelete;

/// Xem ảnh toàn màn hình.
void showLightbox(BuildContext context, String src) {
  showDialog(
    context: context,
    useRootNavigator: true,
    barrierColor: const Color(0xE6000000),
    builder: (ctx) => GestureDetector(
      onTap: () => Navigator.pop(ctx),
      child: Stack(children: [
        Positioned.fill(child: InteractiveViewer(child: Center(child: AppImage(src, fit: BoxFit.contain)))),
        Positioned(top: 24, right: 12, child: IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close, color: Colors.white))),
        Positioned(
          left: 0,
          right: 0,
          bottom: 24,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (lightboxDelete != null && !src.startsWith('sample:'))
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Btn('Xóa ảnh này', () {
                  Navigator.pop(ctx);
                  lightboxDelete!(context, src);
                }, kind: BtnKind.danger, sm: true),
              ),
            Btn('Đóng', () => Navigator.pop(ctx), sm: true),
          ]),
        ),
      ]),
    ),
  );
}

/// Ảnh thu nhỏ 96×64, chạm để phóng to, có nút xóa tùy chọn.
class Thumb extends StatelessWidget {
  const Thumb(this.src, {super.key, this.onRemove, this.w = 96, this.h = 64});
  final String src;
  final VoidCallback? onRemove;
  final double w, h;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => showLightbox(context, src),
        child: Container(
          width: w,
          height: h,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: C.surface2, border: Border.all(color: C.line), borderRadius: BorderRadius.circular(8)),
          child: Stack(fit: StackFit.expand, children: [
            AppImage(src),
            if (onRemove != null)
              Positioned(
                top: 3,
                right: 3,
                child: GestureDetector(
                  onTap: onRemove,
                  child: Container(width: 22, height: 22, decoration: const BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle), child: const Icon(Icons.close, size: 13, color: Colors.white)),
                ),
              ),
          ]),
        ),
      );
}

class ThumbRow extends StatelessWidget {
  const ThumbRow(this.srcs, {super.key, this.onRemove, this.onAdd, this.addLabel = 'Thêm ảnh'});
  final List srcs;
  final void Function(int i)? onRemove;
  final VoidCallback? onAdd;
  final String addLabel;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (var i = 0; i < srcs.length; i++) Thumb(srcs[i].toString(), onRemove: onRemove == null ? null : () => onRemove!(i)),
        if (onAdd != null)
          GestureDetector(
            onTap: onAdd,
            child: Container(
              width: 96,
              height: 64,
              decoration: BoxDecoration(color: C.surface2, border: Border.all(color: C.line2), borderRadius: BorderRadius.circular(8)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.add_a_photo_outlined, size: 18, color: C.ink3),
                const SizedBox(height: 2),
                Text(addLabel, style: const TextStyle(fontSize: 11, color: C.ink3)),
              ]),
            ),
          ),
      ]);
}

/// Chọn ảnh (chụp/thư viện) → chuỗi data:image/jpeg;base64.
Future<List<String>> pickImages(BuildContext context, {bool multi = true, bool hq = false}) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.photo_camera_outlined, color: C.pri), title: const Text('Chụp ảnh'), onTap: () => Navigator.pop(ctx, ImageSource.camera)),
        ListTile(leading: const Icon(Icons.photo_library_outlined, color: C.pri), title: const Text('Chọn từ thư viện'), onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (source == null) return [];
  try {
    final picker = ImagePicker();
    final files = <XFile>[];
    if (source == ImageSource.gallery && multi) {
      files.addAll(await picker.pickMultiImage(maxWidth: hq ? 2400 : 1280, maxHeight: hq ? 2400 : 1280, imageQuality: hq ? 92 : 72));
    } else {
      final f = await picker.pickImage(source: source, maxWidth: hq ? 2400 : 1280, maxHeight: hq ? 2400 : 1280, imageQuality: hq ? 92 : 72);
      if (f != null) files.add(f);
    }
    final out = <String>[];
    for (final f in files) {
      final b = await f.readAsBytes();
      final mime = (f.mimeType ?? 'image/jpeg');
      out.add('data:${mime.startsWith('image/') ? mime : 'image/jpeg'};base64,${base64Encode(b)}');
    }
    return out;
  } catch (e) {
    toast('Không mở được ảnh', 'info');
    return [];
  }
}

/// Hai ô ảnh CCCD mặt trước / mặt sau.
class CccdSlots extends StatelessWidget {
  const CccdSlots({super.key, required this.imgs, required this.onChanged, this.err, this.readOnly = false, this.foreign = false});
  final bool foreign;
  final Map imgs; // {front, back}
  final ValueChanged<Map> onChanged;
  final String? err;
  final bool readOnly;

  Future<void> _pick(BuildContext context, String? slot) async {
    final got = await pickImages(context, multi: slot == null, hq: true);
    if (got.isEmpty) return;
    final c = {'front': imgs['front'], 'back': imgs['back']};
    if (slot != null) {
      c[slot] = got.first;
    } else if (got.length >= 2) {
      c['front'] = got[0];
      c['back'] = got[1];
    } else if (c['front'] == null) {
      c['front'] = got[0];
    } else if (c['back'] == null) {
      c['back'] = got[0];
    } else {
      c['front'] = got[0];
    }
    onChanged(c);
  }

  Widget _slot(BuildContext context, String k, String label) {
    final src = imgs[k] as String?;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: C.surface2, border: Border.all(color: err != null && src == null ? C.red : C.line), borderRadius: BorderRadius.circular(9)),
      child: Column(children: [
        AspectRatio(
          aspectRatio: 1.58,
          child: src != null
              ? GestureDetector(onTap: () => showLightbox(context, src), child: AppImage(src))
              : InkWell(
                  onTap: readOnly ? null : () => _pick(context, k),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.add_a_photo_outlined, color: C.ink3, size: 20),
                    const SizedBox(height: 4),
                    Text(readOnly ? 'Chưa có ảnh' : 'Chạm để tải $label', style: const TextStyle(fontSize: 12, color: C.ink3)),
                  ]),
                ),
        ),
        Container(
          decoration: const BoxDecoration(color: C.surface, border: Border(top: BorderSide(color: C.line))),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(children: [
            Expanded(child: Text(capFirst(label), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: C.ink2))),
            if (!readOnly && src != null) ...[
              GestureDetector(onTap: () => _pick(context, k), child: const Text('Đổi', style: TextStyle(fontSize: 11.5, color: C.pri, fontWeight: FontWeight.w600))),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => onChanged({...imgs, k: null}),
                child: const Text('Xóa', style: TextStyle(fontSize: 11.5, color: C.red, fontWeight: FontWeight.w600)),
              ),
            ],
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _slot(context, 'front', foreign ? 'trang thông tin' : 'mặt trước')),
          const SizedBox(width: 8),
          Expanded(child: _slot(context, 'back', foreign ? 'thị thực / tạm trú' : 'mặt sau')),
        ]),
        if (!readOnly)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: GestureDetector(
              onTap: () => _pick(context, null),
              child: Text(foreign ? 'Tải lên hộ chiếu — trang thông tin & thị thực (chọn cùng lúc 2 ảnh)' : 'Tải lên CCCD — chọn cùng lúc 2 ảnh: mặt trước, mặt sau', style: const TextStyle(fontSize: 12, color: C.pri, fontWeight: FontWeight.w600)),
            ),
          ),
        if (err != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(err!, style: const TextStyle(fontSize: 12, color: C.red))),
      ]);
}

/// Mã QR VietQR.
class QrBox extends StatelessWidget {
  const QrBox(this.data, {super.key, this.size = 132});
  final String data;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: C.line), borderRadius: BorderRadius.circular(8)),
        child: data.isEmpty
            ? const Center(child: Text('Chưa có tài khoản', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: C.ink3)))
            : QrImageView(data: data, padding: EdgeInsets.zero, backgroundColor: Colors.white, errorCorrectionLevel: QrErrorCorrectLevel.M),
      );
}


/// Vẽ ảnh mẫu (sample:…) ra PNG để đóng gói khi tải về.
Future<Uint8List?> sampleToPng(String src) async {
  if (!src.startsWith('sample:')) return null;
  final p = src.split(':');
  final kind = p[1], arg = p[2], name = p.sublist(3).join(':');
  final w = kind == 'cccd' ? 480.0 : 400.0, h = kind == 'cccd' ? 304.0 : 520.0;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  (kind == 'cccd' ? _CccdPainter(name, arg == 'front') as CustomPainter : _ContractPainter(name, arg)).paint(c, Size(w, h));
  final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
  final bd = await img.toByteData(format: ui.ImageByteFormat.png);
  return bd?.buffer.asUint8List();
}

/// Lấy byte của một ảnh bất kỳ trong app (data:, sample:, gdrive:).
Future<(Uint8List, String)?> imageBytes(String src) async {
  if (src.startsWith('data:')) {
    final m = RegExp(r'^data:image/(\w+);base64,').firstMatch(src);
    final ext = m == null ? 'jpg' : (m[1] == 'jpeg' ? 'jpg' : m[1]!);
    return (base64Decode(src.substring(src.indexOf(',') + 1)), ext);
  }
  if (src.startsWith('sample:')) {
    final b = await sampleToPng(src);
    return b == null ? null : (b, 'png');
  }
  if (src.startsWith('gdrive:')) {
    final d = await SheetsSync.i.image(src);
    return d == null ? null : imageBytes(d);
  }
  return null;
}
