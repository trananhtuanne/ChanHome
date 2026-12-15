// Đăng nhập ChanHome.
// Bước 1: nhập SĐT hoặc Gmail → app tự chọn bước tiếp:
//   • chủ nhà → nhập mật khẩu
//   • khách đã có mật khẩu → nhập mật khẩu ("Quên mật khẩu?" → nhập mã do chủ nhà cấp → đặt mật khẩu mới)
//   • khách lần đầu → nhập mã do chủ nhà cấp → tạo mật khẩu
// Mã cấp chỉ dùng 1 lần: dùng xong app tự đổi sang mã mới (chủ nhà xem trong hồ sơ khách).
// Sai mật khẩu / mã 5 lần → khóa 15 phút. Khách mất mã → gửi yêu cầu chủ nhà cấp lại.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/build_flags.dart';
import '../core/i18n.dart';
import '../core/util.dart';
import '../data/sheets_sync.dart';
import '../data/store.dart';
import '../ui/widgets.dart';

/// Trước khi kiểm tra mã / mật khẩu: gửi thay đổi đang chờ rồi tải bản mới nhất từ Google Sheets
/// (mã chủ nhà vừa cấp dùng được ngay; máy khách không dùng dữ liệu cũ ghi đè lên Sheet).
/// Mất mạng / chưa kết nối Sheets → dùng dữ liệu trên máy.
Future<void> refreshForLogin({Duration timeout = const Duration(seconds: 8)}) async {
  final s = SheetsSync.i;
  if (!s.configured) return;
  for (var i = 0; i < 20 && s.busy; i++) {
    await Future.delayed(const Duration(milliseconds: 250)); // chờ lượt đồng bộ định kỳ đang chạy
  }
  try {
    await s.sync(silent: true).timeout(timeout);
  } catch (_) {}
}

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
  /// Bước của màn đăng nhập: id | opw (chủ nhà) | tpw (khách nhập mật khẩu) | code (nhập mã cấp) | newpw (tạo mật khẩu)
  String lstep = 'id';
  String? tgId, usedCode;
  bool resetMode = false;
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
      lstep = 'id';
      tgId = null;
      usedCode = null;
      resetMode = false;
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

  bool checking = false;

  Future<void> _submit() async {
    if (checking) return;
    setState(() => checking = true);
    await refreshForLogin();
    if (!mounted) return;
    setState(() => checking = false);
    switch (lstep) {
      case 'opw':
        ownerLogin();
      case 'tpw':
        tenantPwLogin();
      case 'code':
        codeNext();
      case 'newpw':
        newPwDone();
      default:
        loginNext();
    }
  }

  String _bl(String label) => checking ? 'Đang kiểm tra…' : label;

  void _toStep(String s, {bool reset = false, bool keepMsg = false}) => setState(() {
        lstep = s;
        resetMode = reset;
        if (!keepMsg) msg = null;
        fm.err = {};
        for (final k in ['pw', 'code', 'np1', 'np2']) {
          fm.set(k, '');
        }
        if (s == 'id') {
          tgId = null;
          usedCode = null;
        }
        fm.refresh();
      });

  /// Khách đang đăng nhập (lấy lại mỗi lần vì dữ liệu có thể vừa đồng bộ từ Google Sheets).
  J? _cur() {
    final t = tgId == null ? null : tenant(tgId);
    if (t == null || t['status'] != 'active') {
      _toStep('id');
      _msg('Không tìm thấy hồ sơ. Vui lòng nhập lại số điện thoại / Gmail.');
      return null;
    }
    return t;
  }

  bool _locked(Map acc) {
    if (acc['lockUntil'] != null && sLt(nowStr(), acc['lockUntil'])) {
      _msg('Bạn đã nhập sai quá 5 lần. Vui lòng thử lại sau ${'${acc['lockUntil']}'.substring(11, 16)} hoặc liên hệ chủ nhà.');
      return true;
    }
    return false;
  }

  void _fail(Map acc, String what) {
    acc['fails'] = toNum(acc['fails']).toInt() + 1;
    if (acc['fails'] >= 5) {
      acc['lockUntil'] = dtstr(DateTime.now().add(const Duration(minutes: 15)));
      acc['fails'] = 0;
      _msg('Sai 5 lần liên tiếp. Tạm khóa đăng nhập 15 phút.');
    } else {
      _msg('$what không đúng. Còn ${5 - acc['fails']} lần thử.');
    }
    commit();
  }

  /// Bước 1: SĐT / Gmail.
  void loginNext() {
    msg = null;
    final id = fm.s('id');
    if (id.isEmpty) {
      _errs({'id': 'Vui lòng nhập số điện thoại hoặc Gmail'});
      return;
    }
    if (isOwnerLoginId(id)) {
      _toStep('opw');
      return;
    }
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
    tgId = t['id'];
    _toStep(tenantHasPw(t) ? 'tpw' : 'code');
  }

  void ownerLogin() {
    final pw = '${fm.f['pw'] ?? ''}';
    if (pw.isEmpty) {
      _errs({'pw': 'Vui lòng nhập mật khẩu chủ nhà'});
      return;
    }
    final owner = db['owner'];
    if (pw == owner['password']) {
      loginAs('owner', null, remember);
      toast('Xin chào, ${(owner['name'] as String).split(' ').last}');
      return;
    }
    _msg('Mật khẩu không đúng. Vui lòng thử lại.');
  }

  void tenantPwLogin() {
    final t = _cur();
    if (t == null) return;
    final acc = t['account'] as Map;
    if (_locked(acc)) return;
    final pw = '${fm.f['pw'] ?? ''}';
    if (pw.isEmpty) {
      _errs({'pw': 'Vui lòng nhập mật khẩu'});
      return;
    }
    if (!checkTenantPw(t, pw)) {
      _fail(acc, 'Mật khẩu');
      return;
    }
    acc['fails'] = 0;
    acc['lockUntil'] = null;
    acc['lastLogin'] = nowStr();
    commit();
    loginAs('tenant', t['id'], remember);
    toast('Xin chào, ${(t['name'] as String).split(' ').last}');
  }

  /// Nhập mã chủ nhà cấp (lần đầu hoặc quên mật khẩu).
  void codeNext() {
    final t = _cur();
    if (t == null) return;
    final acc = t['account'] as Map;
    if (_locked(acc)) return;
    final code = '${fm.f['code'] ?? ''}'.replaceAll(RegExp(r'\D'), '');
    if (code.length != 6) {
      _errs({'code': 'Mã gồm 6 chữ số'});
      return;
    }
    if (code != '${acc['code']}') {
      _fail(acc, 'Mã');
      return;
    }
    acc['fails'] = 0;
    usedCode = code;
    _toStep('newpw', reset: resetMode);
  }

  /// Tạo mật khẩu mới sau khi nhập đúng mã → mã cũ hết hiệu lực, đổi sang mã mới, vào app.
  void newPwDone() {
    final t = _cur();
    if (t == null) return;
    final p1 = '${fm.f['np1'] ?? ''}', p2 = '${fm.f['np2'] ?? ''}';
    final e = <String, String>{};
    if (p1.length < 6) {
      e['np1'] = 'Mật khẩu tối thiểu 6 ký tự';
    } else if (p1 != p2) {
      e['np2'] = 'Mật khẩu nhập lại không khớp';
    }
    if (_errs(e)) return;
    if (usedCode == null || '${t['account']['code']}' != usedCode) {
      _toStep('code', reset: resetMode, keepMsg: true);
      _msg('Mã vừa được chủ nhà đổi. Vui lòng nhập mã mới.');
      return;
    }
    setTenantPwWithCode(t, p1);
    commit();
    final first = !resetMode;
    loginAs('tenant', t['id'], remember);
    toast(first ? 'Đã tạo mật khẩu. Xin chào, ${(t['name'] as String).split(' ').last}' : 'Đã đặt lại mật khẩu');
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
    notify('tenant', 'Khách cần mã đăng nhập', '${t['name']} (${placeLabel(t['roomId'], t['box'])}) ${tenantHasPw(t) ? 'quên mật khẩu' : 'chưa có mã kích hoạt'} và cần chủ nhà gửi mã.', {'kind': 'tenant', 'id': t['id']}, t['propId'], t['id']);
    commit();
    setState(() {
      sent = true;
      msgType = 'ok';
      msg = 'Đã gửi yêu cầu tới chủ nhà. Khi nhận được mã qua Zalo/SMS, quay lại đăng nhập và nhập mã.';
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
            onSubmitted: (_) => _submit(),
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

  Widget _bar(int cur, int n) => Padding(
        padding: const EdgeInsets.only(bottom: 12, top: 2),
        child: Row(children: [
          for (var i = 1; i <= n; i++)
            Expanded(child: Container(height: 4, margin: const EdgeInsets.only(right: 6), decoration: BoxDecoration(color: cur >= i ? C.pri : C.line, borderRadius: BorderRadius.circular(2)))),
        ]),
      );

  /// Ô hiện tài khoản đang đăng nhập + nút đổi.
  Widget _who() {
    final t = tgId == null ? null : tenant(tgId);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(10), boxShadow: C.shadow),
      child: Row(children: [
        const Icon(Icons.person_outline, size: 18, color: C.ink3),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(fm.s('id'), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
            if (t != null) Text(t['name'], style: const TextStyle(fontSize: 12, color: C.ink3)) else if (lstep == 'opw') Text(tr('Chủ nhà'), style: const TextStyle(fontSize: 12, color: C.ink3)),
          ]),
        ),
        TextButton(onPressed: () => _toStep('id'), child: Text(tr('Đổi'), style: const TextStyle(fontWeight: FontWeight.w600))),
      ]),
    );
  }

  Widget _remember(Widget link) => Row(children: [
        Expanded(
          child: GestureDetector(
            onTap: () => setState(() => remember = !remember),
            child: Row(children: [Cb(remember), const SizedBox(width: 8), Flexible(child: Text(tr('Ghi nhớ đăng nhập'), overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)))]),
          ),
        ),
        link,
      ]);

  List<Widget> _login() {
    final head = <Widget>[Align(alignment: Alignment.centerLeft, child: langSwitch())];
    final alert = <Widget>[if (msg != null) AlertBox(msg!, kind: msgType ?? 'err')];
    switch (lstep) {
      case 'opw':
      case 'tpw':
        final owner = lstep == 'opw';
        return [
          ...head,
          Text(tr('Nhập mật khẩu'), style: _h1),
          const SizedBox(height: 14),
          _who(),
          ...alert,
          pw('pw', owner ? 'Mật khẩu chủ nhà' : 'Mật khẩu', ph: 'Nhập mật khẩu'),
          _remember(owner ? Lnk('Quên mật khẩu?', () => go('forgot')) : Lnk('Quên mật khẩu?', () => _toStep('code', reset: true))),
          const SizedBox(height: 16),
          Btn.pri(_bl('Đăng nhập'), _submit, block: true),
        ];
      case 'code':
        return [
          ...head,
          Text(tr(resetMode ? 'Đặt lại mật khẩu' : 'Kích hoạt tài khoản'), style: _h1),
          _bar(1, 2),
          Text(tr(resetMode ? 'Nhập mã 6 số chủ nhà cấp để đặt lại mật khẩu. Mỗi mã chỉ dùng được 1 lần.' : 'Lần đầu đăng nhập: nhập mã 6 số chủ nhà đã gửi cho bạn, sau đó tạo mật khẩu riêng. Mỗi mã chỉ dùng được 1 lần.'), style: _lead),
          const SizedBox(height: 14),
          _who(),
          ...alert,
          FText(fm, 'code', 'Mã do chủ nhà cấp', ph: '• • • • • •', number: true, maxLen: 6),
          Align(alignment: Alignment.centerRight, child: Lnk('Chưa có mã / mất mã?', () => go('lostcode', f: {'id': fm.s('id')}))),
          const SizedBox(height: 12),
          Btn.pri(_bl('Xác nhận mã'), _submit, block: true),
          if (resetMode) ...[const SizedBox(height: 8), Btn('Quay lại nhập mật khẩu', () => _toStep('tpw'), block: true)],
        ];
      case 'newpw':
        return [
          ...head,
          Text(tr(resetMode ? 'Đặt mật khẩu mới' : 'Tạo mật khẩu'), style: _h1),
          _bar(2, 2),
          Text(tr('Từ lần sau bạn đăng nhập bằng số điện thoại / Gmail và mật khẩu này. Mã vừa dùng sẽ hết hiệu lực.'), style: _lead),
          const SizedBox(height: 14),
          _who(),
          ...alert,
          pw('np1', 'Mật khẩu mới', ph: 'Tối thiểu 6 ký tự'),
          pw('np2', 'Nhập lại mật khẩu mới'),
          _remember(const SizedBox()),
          const SizedBox(height: 16),
          Btn.pri(_bl('Lưu mật khẩu & đăng nhập'), _submit, block: true),
        ];
    }
    return [
      ...head,
      Text(tr('Đăng nhập'), style: _h1),
      const SizedBox(height: 4),
      Text(tr('Nhập số điện thoại hoặc Gmail của bạn.'), style: _lead),
      const SizedBox(height: 20),
      ...alert,
      FText(fm, 'id', 'Số điện thoại hoặc Gmail', ph: 'VD: 0909 123 456 hoặc ten@gmail.com'),
      const SizedBox(height: 6),
      Btn.pri(_bl('Tiếp tục'), _submit, block: true),
      const SizedBox(height: 14),
      Text(tr('ChanHome không mở đăng ký công khai. Lần đầu đăng nhập, bạn dùng mã chủ nhà cấp để tạo mật khẩu.'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: C.ink3)),
      const SizedBox(height: 16),
      if (kDemoMode) _demoBox(),
    ];
  }

  Widget _demoBox() {
    final tuan = L('tenants').cast<J?>().firstWhere((x) => x!['phone'] == '0938214567', orElse: () => null);
    final khoa = L('tenants').cast<J?>().firstWhere((x) => x!['phone'] == '0907556812', orElse: () => null);
    return CardBox(
      pad: false,
      color: C.surface2,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 10, 12, 4), child: Text(tr('Tài khoản dùng thử (bấm để điền)'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600))),
        _demo('Chủ nhà', 'Nguyễn Văn Chánh', '0909123456 · mật khẩu chanhome', () => _fill('0909123456', pw: 'chanhome')),
        if (tenantHasPw(tuan)) ...[
          _demo('Khách', 'đã có mật khẩu · Box 102B', '0938214567 · mật khẩu $demoTenantPw', () => _fill('0938214567', pw: demoTenantPw)),
          _demo('Khách', 'cùng khách, bằng Gmail', 'leminhtuan.dev@gmail.com · mật khẩu $demoTenantPw', () => _fill('leminhtuan.dev@gmail.com', pw: demoTenantPw)),
        ],
        if (khoa != null)
          tenantHasPw(khoa)
              ? _demo('Khách', 'Trọ Bình Thạnh P201', '0907556812 · đã tạo mật khẩu (quên thì dùng mã ${khoa['account']['code']})', () => _fill('0907556812'))
              : _demo('Khách', 'lần đầu · Trọ Bình Thạnh P201', '0907556812 · mã kích hoạt ${khoa['account']['code']}', () => _fill('0907556812', code: '${khoa['account']['code']}')),
        const SizedBox(height: 6),
      ]),
    );
  }

  void _fill(String id, {String? pw, String? code}) {
    _toStep('id');
    fm.set('id', id);
    loginNext();
    if (pw != null && (lstep == 'opw' || lstep == 'tpw')) fm.set('pw', pw);
    if (code != null && lstep == 'code') fm.set('code', code);
    fm.refresh();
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
        Text(tr('Chưa có mã / mất mã'), style: _h1),
        const SizedBox(height: 4),
        Text(tr('Mã kích hoạt / đặt lại mật khẩu do chủ nhà cấp. Gửi yêu cầu để chủ nhà gửi mã cho bạn qua Zalo/SMS.'), style: _lead),
        const SizedBox(height: 16),
        if (msg != null) AlertBox(msg!, kind: msgType ?? 'err'),
        if (!sent) FText(fm, 'id', 'Số điện thoại hoặc Gmail trong hồ sơ', ph: 'VD: 0909 123 456'),
        sent ? Btn.pri('Về màn hình đăng nhập', () => go('login'), block: true) : Btn.pri('Gửi yêu cầu cho chủ nhà', lostCodeSend, block: true),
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
