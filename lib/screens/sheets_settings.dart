// Cài đặt lưu trữ Google Sheets.
import 'package:material_ui/material_ui.dart';

import '../core/util.dart';
import '../data/sheets_sync.dart';
import '../ui/widgets.dart';

class SheetsSettingsScreen extends StatefulWidget {
  const SheetsSettingsScreen({super.key});
  @override
  State<SheetsSettingsScreen> createState() => _SheetsSettingsState();
}

class _SheetsSettingsState extends State<SheetsSettingsScreen> {
  final s = SheetsSync.i;
  late final fm = FormCtl({'url': s.url, 'token': s.token});
  late bool auto = s.auto;
  String? msg, msgKind;

  @override
  void initState() {
    super.initState();
    s.addListener(_l);
  }

  void _l() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    s.removeListener(_l);
    fm.dispose();
    super.dispose();
  }

  bool _save() {
    if (!fm.validate([
      ('url', 'Dán đường dẫn Web App (https://script.google.com/macros/s/…/exec)', (v) => RegExp(r'^https://script\.google(usercontent)?\.com/.+').hasMatch((v ?? '').toString().trim())),
      ('token', 'Nhập mã bảo mật (TOKEN) đã đặt trong Apps Script', (v) => (v ?? '').toString().trim().length >= 6),
    ])) {
      return false;
    }
    s.setConfig(fm.s('url'), fm.s('token'), auto);
    return true;
  }

  Future<void> _run(String label, Future<String> Function() f) async {
    if (!_save()) return;
    setState(() {
      msg = '$label…';
      msgKind = 'info';
    });
    try {
      final r = await f();
      setState(() {
        msg = r;
        msgKind = 'ok';
      });
      toast(r);
    } catch (e) {
      setState(() {
        msg = '$e'.replaceFirst('Exception: ', '');
        msgKind = 'err';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scr(
      title: 'Lưu trữ Google Sheets',
      sub: s.configured ? (s.lastSync != null ? 'Đồng bộ lần cuối ${fmtDT(s.lastSync)}' : 'Đã cấu hình, chưa đồng bộ') : 'Chưa kết nối — dữ liệu chỉ lưu trên máy này',
      body: [
        const Note('Dữ liệu (khách, phòng, hóa đơn, chi phí, bảo trì, tin nhắn…) được lưu vào Google Sheet của bạn qua Apps Script. Ảnh lưu trong thư mục Drive riêng tư. Máy vẫn giữ bản sao để dùng khi mất mạng. Hướng dẫn cài đặt: thư mục google_sheets/HUONG_DAN.md.'),
        if (msg != null) AlertBox(msg!, kind: msgKind ?? 'info'),
        if (s.lastError != null && msg == null) AlertBox('Lỗi đồng bộ gần nhất: ${s.lastError}', kind: 'warn'),
        FText(fm, 'url', 'Đường dẫn Web App', req: true, ph: 'https://script.google.com/macros/s/…/exec'),
        FText(fm, 'token', 'Mã bảo mật (TOKEN)', req: true, obscure: true),
        Row(children: [
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Tự động đồng bộ', style: tT),
              Text('Gửi thay đổi ngay khi lưu, tải bản mới mỗi phút', style: tS),
            ]),
          ),
          Toggle(auto, (v) => setState(() => auto = v)),
        ]),
        const Gap(14),
        Btn('Lưu & kiểm tra kết nối', () => _run('Đang kết nối', () async => 'Đã kết nối tới “${await s.ping()}”'), icon: 'link', block: true),
        const Sec('Lần đầu sử dụng'),
        Btn.pri('Đẩy toàn bộ dữ liệu trên máy lên Sheet', () async {
          if (!await confirmBox(context, title: 'Đẩy toàn bộ dữ liệu lên?', msg: 'Toàn bộ dữ liệu trên máy này (kể cả ảnh) sẽ được ghi lên Google Sheet. Dùng khi Sheet còn trống hoặc muốn dùng máy này làm bản chuẩn.', ok: 'Đẩy lên')) return;
          await _run('Đang tải lên (ảnh có thể mất vài phút)', () async => 'Đã gửi ${await s.push(all: true)} bản ghi lên Google Sheet');
        }, icon: 'send', block: true),
        const Gap(8),
        Btn('Tải dữ liệu từ Sheet về máy này', () async {
          if (!await confirmBox(context, title: 'Tải dữ liệu về?', msg: 'Dữ liệu trên máy này sẽ được thay bằng dữ liệu trên Google Sheet.', ok: 'Tải về', danger: true)) return;
          await _run('Đang tải về', () async {
            await s.pull();
            return 'Đã tải dữ liệu từ Google Sheet';
          });
        }, icon: 'download', block: true),
        const Sec('Hằng ngày'),
        Btn('Đồng bộ ngay', s.busy ? null : () => _run('Đang đồng bộ', () async {
              await s.sync();
              return 'Đã đồng bộ lúc ${fmtDT(nowStr())}';
            }), icon: 'refresh', block: true),
        if (s.busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator(color: C.pri)),
        const Gap(12),
        if (s.configured)
          Btn('Ngắt kết nối (chỉ lưu trên máy)', () {
            fm.set('url', '');
            fm.set('token', '');
            s.setConfig('', '', auto);
            setState(() => msg = null);
            toast('Đã ngắt kết nối Google Sheets');
          }, kind: BtnKind.danger, block: true),
      ],
    );
  }
}
