// Đăng nhập – chuyển từ 05_auth.js (ChanHome v7).
// Khách: số điện thoại hoặc Gmail + mã đăng nhập 6 số do chủ nhà cấp (dùng nhiều lần).
// Chủ nhà: mật khẩu. Sai mã 5 lần → khóa 15 phút. Khách quên mã → gửi yêu cầu cấp lại.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/build_flags.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import '../data/store.dart';
import '../ui/widgets.dart';

String normPhone(String? s) => (s ?? '').replaceAll(RegExp(r'[^\d]'), '').replaceFirst(RegExp(r'^84'), '0');
final _phoneRe = RegExp(r'^0\d{9}$');

void loginAs(String role, [String? id, bool remember = true]) {
  if (role == 'tenant') {
    final t = tenant(id);
    if (t != null) {
      if (Store.i.langTouched || t['lang'] == null) {
        t['lang'] = I18n.lang;
      } else {
        Store.i.setLang(t['lang']);
      }
    }
  }
  Store.i.setSession({'role': role, 'id': id, if (role == 'tenant') 'v': tenant(id)?['account']?['codeVer']}, remember: remember);
}

void logout() => Store.i.setSession(null);

bool isOwnerLoginId(String? v) {
  final id = (v ?? '').trim();
  return normPhone(id) == db['owner']['phone'] || id.toLowerCase() == 'chanhome' || id.toLowerCase() == '${db['owner']['email']}'.toLowerCase();
}

/// Tìm khách theo SĐT hoặc Gmail.
({J? t, bool draft, String? err}) findTenantLogin(String id) {
  if (id.contains('@')) {
    final m = id.toLowerCase();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(m)) return (t: null, draft: false, err: 'Gmail không hợp lệ');
    final all = L('tenants').where((x) => '${x['email'] ?? ''}'.toLowerCase() == m).toList();
    return (t: all.cast<J?>().firstWhere((x) => x!['status'] == 'active', orElse: () => null), draft: all.any((x) => x['status'] == 'draft'), err: null);
  }
  final ph = normPhone(id);
  if (!_phoneRe.hasMatch(ph)) return (t: null, draft: false, err: 'Số điện thoại phải có 10 chữ số, bắt đầu bằng 0');
  final all = L('tenants').where((x) => x['phone'] == ph).toList();
  return (t: all.cast<J?>().firstWhere((x) => x!['status'] == 'active', orElse: () => null), draft: all.any((x) => x['status'] == 'draft'), err: null);
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.msg, this.msgType});
  final String? msg, msgType;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with Watch {
  String view = 'login';
  int step = 1;
  bool show = false, remember = true, sent = false;
  String? msg, msgType, otp;
  FormCtl fm = FormCtl();

  @override
  void initState() {
    super.initState();
    msg = Store.i.authMsg ?? widget.msg;
    msgType = Store.i.authMsgType ?? widget.msgType;
    Store.i.authMsg = null;
    Store.i.authMsgType = null;
  }

  void go(String v, {Map<String, dynamic>? f, String? m, String? mt}) {
    setState(() {
      view = v;
      step = 1;
      sent = false;
      fm.dispose();
      fm = FormCtl(f);
      msg = m;
      msgType = mt;
    });
  }

  @override
  void dispose() {
    fm.dispose();
    super.dispose();
  }

  bool _errs(Map<String, String> e) {
    fm.err = e;
    fm.refresh();
    setState(() {});
    return e.isNotEmpty;
  }

  void _msg(String m, [String t = 'err']) => setState(() {
        msg = m;
        msgType = t;
      });

  void doLogin() {
    msg = null;
    final id = fm.s('id'), pw = '${fm.f['pw'] ?? ''}';
    if (id.isEmpty) {
      _errs({'id': 'Vui lòng nhập số điện thoại hoặc Gmail'});
      return;
    }
    final owner = db['owner'];
    if (isOwnerLoginId(id)) {
      if (pw.isEmpty) {
        _errs({'pw': 'Vui lòng nhập mật khẩu chủ nhà'});
        return;
      }
      if (pw == owner['password']) {
        loginAs('owner', null, remember);
        toast('Xin chào, ${(owner['name'] as String).split(' ').last}');
        return;
      }
      _msg('Mật khẩu không đúng. Vui lòng thử lại.');
      return;
    }
    final code = '${fm.f['code'] ?? ''}'.replaceAll(RegExp(r'\D'), '');
    final found = findTenantLogin(id);
    if (found.err != null) {
      _errs({'id': found.err!});
      return;
    }
    final t = found.t;
    if (t == null) {
      _msg(found.draft ? 'Hồ sơ của bạn đang được chủ nhà hoàn thiện, chưa thể đăng nhập.' : 'Số điện thoại / Gmail này chưa có trong hệ thống. Vui lòng liên hệ chủ nhà.');
      return;
    }
    final acc = t['account'] as Map;
    if (acc['lockUntil'] != null && sLt(nowStr(), acc['lockUntil'])) {
      _msg('Bạn đã nhập sai mã quá 5 lần. Vui lòng thử lại sau ${'${acc['lockUntil']}'.substring(11, 16)} hoặc bấm "Quên mã?" để xin mã mới.');
      return;
    }
    if (code.length != 6) {
      _errs({'code': 'Mã đăng nhập gồm 6 chữ số'});
      return;
    }
    if (code != acc['code']) {
      acc['fails'] = toNum(acc['fails']).toInt() + 1;
      if (acc['fails'] >= 5) {
        acc['lockUntil'] = dtstr(DateTime.now().add(const Duration(minutes: 15)));
        acc['fails'] = 0;
        _msg('Sai mã 5 lần liên tiếp. Tạm khóa đăng nhập 15 phút.');
      } else {
        _msg('Mã đăng nhập không đúng. Còn ${5 - acc['fails']} lần thử.');
      }
      commit();
      return;
    }
    acc.addAll({'fails': 0, 'lockUntil': null, 'lastLogin': nowStr(), 'resetReq': null});
    commit();
    loginAs('tenant', t['id'], remember);
    toast('Xin chào, ${(t['name'] as String).split(' ').last}');
  }

  void lostCodeSend() {
    final id = fm.s('id');
    if (id.isEmpty) {
      _errs({'id': 'Vui lòng nhập số điện thoại hoặc Gmail'});
      return;
    }
    final found = findTenantLogin(id);
    if (found.err != null) {
      _errs({'id': found.err!});
      return;
    }
    if (found.t == null) {
      _msg('Không tìm thấy hồ sơ với thông tin này. Vui lòng liên hệ chủ nhà.');
      return;
    }
    final t = found.t!;
    t['account']['resetReq'] = nowStr();
    notify('tenant', 'Yêu cầu cấp lại mã đăng nhập', '${t['name']} (${placeLabel(t['roomId'], t['box'])}) quên mã đăng nhập và cần được cấp mã mới.', {'kind': 'tenant', 'id': t['id']}, t['propId'], t['id']);
    commit();
    setState(() {
      sent = true;
      msgType = 'ok';
      msg = 'Đã gửi yêu cầu tới chủ nhà. Khi chủ nhà cấp mã mới, bạn sẽ nhận qua Zalo/SMS.';
    });
  }

  void forgotNext() {
    if (!kDemoMode) return;
    final ph = normPhone(fm.s('fphone'));
    if (!_phoneRe.hasMatch(ph)) {
      _errs({'fphone': 'Số điện thoại không hợp lệ'});
      return;
    }
    if (ph != db['owner']['phone']) {
      _errs({'fphone': 'Khách thuê đăng nhập bằng số điện thoại, không cần mật khẩu. Chức năng này dành cho chủ nhà.'});
      return;
    }
    setState(() {
      otp = '${100000 + math.Random().nextInt(899999)}';
      step = 2;
    });
  }

  void forgotDone() {
    final e = <String, String>{};
    if (fm.s('otp') != otp) e['otp'] = 'Mã xác nhận không đúng';
    final p1 = '${fm.f['np1'] ?? ''}', p2 = '${fm.f['np2'] ?? ''}';
    if (p1.length < 6) {
      e['np1'] = 'Mật khẩu tối thiểu 6 ký tự';
    } else if (p1 != p2) {
      e['np2'] = 'Mật khẩu nhập lại không khớp';
    }
    if (_errs(e)) return;
    db['owner']['password'] = p1;
    commit();
    go('login', f: {'id': fm.s('fphone')}, m: 'Đã đặt lại mật khẩu. Vui lòng đăng nhập bằng mật khẩu mới.', mt: 'ok');
  }

  Widget pw(String k, String label, {String? ph}) => ListenableBuilder(
        listenable: fm,
        builder: (_, _) => Field(
          label: label,
          err: fm.err[k],
          child: TextField(
            controller: fm.ctl(k),
            obscureText: !show,
            onSubmitted: (_) => doLogin(),
            decoration: InputDecoration(
              hintText: trN(ph),
              errorText: fm.err[k] == null ? null : '',
              errorStyle: const TextStyle(height: 0, fontSize: 0),
              suffixIcon: IconButton(
                tooltip: tr(show ? 'Ẩn mật khẩu' : 'Hiện mật khẩu'),
                icon: Icon(show ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18, color: C.ink3),
                onPressed: () => setState(() => show = !show),
              ),
            ),
          ),
        ),
      );

  Widget langSwitch() => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: C.graySoft, borderRadius: BorderRadius.circular(8)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final l in const [('vi', 'Tiếng Việt'), ('en', 'English')])
              GestureDetector(
                onTap: () {
                  Store.i.langTouched = true;
                  Store.i.setLang(l.$1);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: I18n.lang == l.$1 ? C.surface : Colors.transparent, borderRadius: BorderRadius.circular(6), boxShadow: I18n.lang == l.$1 ? C.shadow : null),
                  child: Text(l.$2, style: TextStyle(fontSize: 12.5, fontWeight: I18n.lang == l.$1 ? FontWeight.w600 : FontWeight.w500, color: I18n.lang == l.$1 ? C.pri : C.ink2)),
                ),
              ),
          ]),
        ),
      );

  Widget backLink() => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => go('login'),
          style: TextButton.styleFrom(padding: EdgeInsets.zero, foregroundColor: C.pri),
          icon: const Icon(Icons.arrow_back, size: 16),
          label: Text(tr('Quay lại đăng nhập'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
        ),
      );

  static const _h1 = TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -.3);
  static const _lead = TextStyle(color: C.ink3, fontSize: 13.5);

  List<Widget> _login() {
    final own = isOwnerLoginId(fm.s('id'));
    return [
      Align(alignment: Alignment.centerLeft, child: langSwitch()),
      Text(tr('Đăng nhập'), style: _h1),
      const SizedBox(height: 4),
      Text(tr(own ? 'Chủ nhà đăng nhập bằng mật khẩu.' : 'Nhập số điện thoại hoặc Gmail trong hồ sơ, kèm mã đăng nhập 6 số chủ nhà đã đưa.'), style: _lead),
      const SizedBox(height: 20),
      if (msg != null) AlertBox(msg!, kind: msgType ?? 'err'),
      FText(fm, 'id', 'Số điện thoại hoặc Gmail', ph: 'VD: 0909 123 456 hoặc ten@gmail.com', onChanged: (_) => setState(() {})),
      if (own)
        pw('pw', 'Mật khẩu chủ nhà', ph: 'Nhập mật khẩu')
      else
        FText(fm, 'code', 'Mã đăng nhập 6 số', ph: '• • • • • •', number: true, maxLen: 6),
      Row(children: [
        Expanded(
          child: GestureDetector(
            onTap: () => setState(() => remember = !remember),
            child: Row(children: [Cb(remember), const SizedBox(width: 8), Flexible(child: Text(tr('Ghi nhớ đăng nhập'), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)))]),
          ),
        ),
        own ? Lnk('Quên mật khẩu?', () => go('forgot')) : Lnk('Quên mã?', () => go('lostcode', f: {'id': fm.s('id')})),
      ]),
      const SizedBox(height: 16),
      Btn.pri('Đăng nhập', doLogin, block: true),
      const SizedBox(height: 14),
      Text(tr('ChanHome không mở đăng ký công khai. Mã đăng nhập do chủ nhà cấp khi tạo hồ sơ, dùng được nhiều lần cho đến khi chủ nhà cấp mã mới.'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: C.ink3)),
      const SizedBox(height: 16),
      if (kDemoMode)
      CardBox(
        pad: false,
        color: C.surface2,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 4), child: Text(tr('Tài khoản dùng thử (bấm để điền)'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
          _demo('Chủ nhà', 'Nguyễn Văn Chánh', '0909123456 / chanhome', () => _fill('0909123456', pw: 'chanhome')),
          _demo('Khách', 'Sleepbox Box 102B', '0938214567 / 482913', () => _fill('0938214567', code: '482913')),
          _demo('Khách', 'cùng khách, bằng Gmail', 'leminhtuan.dev@gmail.com', () => _fill('leminhtuan.dev@gmail.com', code: '482913')),
          _demo('Khách', 'Trọ Bình Thạnh P201', '0907556812 / 275046', () => _fill('0907556812', code: '275046')),
          _demo('Khách', 'Thủ Đức P103 (nợ quá hạn)', '0398627154 / 613580', () => _fill('0398627154', code: '613580')),
          const SizedBox(height: 6),
        ]),
      ),
    ];
  }

  void _fill(String id, {String? pw, String? code}) {
    fm.set('id', id);
    fm.set('pw', pw ?? '');
    fm.set('code', code ?? '');
    fm.err = {};
    setState(() => msg = null);
  }

  Widget _demo(String b, String s, String r, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [TextSpan(text: tr(b), style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: ' · ${tr(s)}')]), style: const TextStyle(fontSize: 13)),
            Text(r, style: const TextStyle(fontSize: 12, color: C.ink3)),
          ]),
        ),
      );

  List<Widget> _lostcode() => [
        backLink(),
        const SizedBox(height: 6),
        Align(alignment: Alignment.centerLeft, child: langSwitch()),
        Text(tr('Quên mã đăng nhập'), style: _h1),
        const SizedBox(height: 4),
        Text(tr('Mã do chủ nhà quản lý. Gửi yêu cầu để chủ nhà cấp lại mã mới cho bạn.'), style: _lead),
        const SizedBox(height: 16),
        if (msg != null) AlertBox(msg!, kind: msgType ?? 'err'),
        if (!sent) FText(fm, 'id', 'Số điện thoại hoặc Gmail trong hồ sơ', ph: 'VD: 0909 123 456'),
        sent ? Btn.pri('Về màn hình đăng nhập', () => go('login'), block: true) : Btn.pri('Gửi yêu cầu cấp lại mã', lostCodeSend, block: true),
        const SizedBox(height: 14),
        Note('${tr('Cách khác: xem lại tin nhắn Zalo/SMS chủ nhà đã gửi lúc nhận phòng, hoặc gọi trực tiếp chủ nhà')} ${db['owner']['name']} · ${db['owner']['phone']}.'),
      ];

  Widget steps(int n) => Padding(
        padding: const EdgeInsets.only(bottom: 14, top: 4),
        child: Row(children: [
          for (var i = 1; i <= n; i++)
            Expanded(child: Container(height: 4, margin: const EdgeInsets.only(right: 6), decoration: BoxDecoration(color: step >= i ? C.pri : C.line, borderRadius: BorderRadius.circular(2)))),
        ]),
      );

  List<Widget> _forgot() => [
        backLink(),
        const SizedBox(height: 6),
        Text(tr('Quên mật khẩu'), style: _h1),
        steps(2),
        if (!kDemoMode) ...[
          AlertBox(tr('Bản chính thức chưa có gửi mã qua SMS. Khi quên mật khẩu chủ nhà: mở Google Sheet "ChanHome DB" → trang "Cấu hình (_meta)" → dòng "owner" → trong ô _json sửa giá trị "password":"…" thành mật khẩu mới → mở lại app (đang kết nối mạng) và đăng nhập bằng mật khẩu mới.'), kind: 'info'),
        ] else if (step == 1) ...[
          Text(tr('Nhập số điện thoại đã đăng ký để nhận mã xác nhận.'), style: _lead),
          const SizedBox(height: 16),
          FText(fm, 'fphone', 'Số điện thoại', ph: '09xx xxx xxx', phone: true),
          Btn.pri('Gửi mã xác nhận', forgotNext, block: true),
        ] else ...[
          AlertBox('', child: Text.rich(TextSpan(style: const TextStyle(fontSize: 13, color: C.blue), children: [
            TextSpan(text: 'Đã gửi mã 6 số qua SMS tới ${fm.s('fphone')}. Bản mẫu: mã là '),
            TextSpan(text: otp, style: const TextStyle(fontWeight: FontWeight.w700)),
            const TextSpan(text: '.'),
          ]))),
          FText(fm, 'otp', 'Mã xác nhận', ph: '6 chữ số', number: true),
          pw('np1', 'Mật khẩu mới', ph: 'Tối thiểu 6 ký tự'),
          pw('np2', 'Nhập lại mật khẩu mới'),
          Btn.pri('Đặt lại mật khẩu', forgotDone, block: true),
        ],
      ];

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            children: [
              ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.asset(logoHero, fit: BoxFit.cover)),
              const SizedBox(height: 16),
              ...switch (view) { 'forgot' => _forgot(), 'lostcode' => _lostcode(), _ => _login() },
            ],
          ),
        ),
      );
}
