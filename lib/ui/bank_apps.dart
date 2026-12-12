// Mở app ngân hàng để thanh toán – dùng dịch vụ deeplink của VietQR (dl.vietqr.io).
// Danh sách app lấy trực tiếp từ api.vietqr.io; nếu mất mạng dùng danh sách dự phòng.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/util.dart';
import '../core/vietqr.dart';
import '../data/store.dart';
import 'widgets.dart';

class BankApp {
  BankApp(this.id, this.name, this.deeplink, {this.logo, this.autofill = true});
  final String id, name, deeplink;
  final String? logo;
  final bool autofill;
}

final _fallback = [
  for (final a in const [
    ('vcb', 'Vietcombank'), ('tcb', 'Techcombank'), ('mb', 'MB Bank'), ('acb', 'ACB ONE'), ('bidv', 'BIDV SmartBanking'),
    ('icb', 'VietinBank iPay'), ('tpb', 'TPBank'), ('vpb', 'VPBank NEO'), ('vba', 'Agribank'),
  ])
    BankApp(a.$1, a.$2, 'https://dl.vietqr.io/pay?app=${a.$1}'),
];

List<BankApp>? _cache;

Future<List<BankApp>> loadBankApps() async {
  if (_cache != null) return _cache!;
  final ios = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  try {
    final r = await http.get(Uri.parse('https://api.vietqr.io/v2/${ios ? 'ios' : 'android'}-app-deeplinks')).timeout(const Duration(seconds: 8));
    final apps = (jsonDecode(utf8.decode(r.bodyBytes))['apps'] as List)
        .map((a) => BankApp(a['appId'], a['appName'], a['deeplink'], logo: a['appLogo'], autofill: a['autofill'] == 1))
        .toList();
    if (apps.isNotEmpty) return _cache = apps;
  } catch (_) {}
  return _fallback;
}

/// Link mở app ngân hàng với số TK, số tiền, nội dung đã điền sẵn.
Uri bankPayUri(BankApp app, J x) {
  final b = invBank(x)!;
  final q = 'ba=${b['number']}@${bankBy(b['bank']).bin}&am=${invTotal(x).round()}&tn=${Uri.encodeQueryComponent(invContent(x))}';
  return Uri.parse('${app.deeplink}${app.deeplink.contains('?') ? '&' : '?'}$q');
}

Future<void> openBankAppSheet(BuildContext context, J x) async {
  if (invBank(x) == null) return toast('Chủ nhà chưa cài tài khoản ngân hàng', 'info');
  final appsF = loadBankApps();
  String q = '';
  await openSheet(
    context,
    title: 'Chọn app ngân hàng',
    body: (ctx, setS) => [
      Text('Chọn app bạn đang dùng — số tài khoản, số tiền ${money(invTotal(x))} và nội dung chuyển khoản được điền sẵn. Sau khi chuyển xong, quay lại và bấm “Tôi đã chuyển khoản”.', style: tS),
      const Gap(10),
      SearchBox(q, (v) => setS(() => q = v), ph: 'Tìm ngân hàng'),
      FutureBuilder<List<BankApp>>(
        future: appsF,
        builder: (_, snap) {
          if (!snap.hasData) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: C.pri)));
          final list = snap.data!.where((a) => matchQ(q, [a.name, a.id])).toList();
          return ListBox([
            for (final a in list)
              RowItem(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: a.logo != null ? Image.network(a.logo!, errorBuilder: (_, _, _) => const IconChip('bank', 'blue')) : const IconChip('bank', 'blue'),
                  ),
                ),
                title: a.name,
                sub: a.autofill ? 'Tự điền số tiền & nội dung' : 'Mở app, cần nhập tay thông tin',
                chev: true,
                onTap: () async {
                  final t = tenant(x['tenantId']);
                  if (t != null) {
                    t['payBank'] = a.id;
                    Store.i.saveNow();
                  }
                  final ok = await launchUrl(bankPayUri(a, x), mode: LaunchMode.externalApplication);
                  if (!ok) toast('Không mở được ${a.name}', 'alert');
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
          ]);
        },
      ),
    ],
  );
}
