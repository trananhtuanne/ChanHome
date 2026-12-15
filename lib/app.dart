// Khung ứng dụng: mỗi tab có ngăn xếp màn hình riêng + thanh điều hướng dưới có huy hiệu.
import 'package:material_ui/material_ui.dart';

import 'core/i18n.dart';
import 'data/store.dart';
import 'screens/auth.dart';
import 'screens/owner_expenses.dart';
import 'screens/owner_invoices.dart';
import 'screens/owner_maint.dart';
import 'screens/owner_overview.dart';
import 'screens/owner_tenants.dart';
import 'screens/tenant.dart';
import 'ui/images.dart' show lightboxDelete;
import 'screens/storage.dart' show mediaDelete;
import 'ui/widgets.dart';

class TabDef {
  const TabDef(this.key, this.label, this.icon, this.root);
  final String key, label, icon;
  final Widget Function() root;
}

final ownerTabs = <TabDef>[
  TabDef('o_overview', 'Tổng quan', 'home', () => const OverviewScreen()),
  TabDef('o_tenants', 'Khách', 'users', () => const TenantsScreen()),
  TabDef('o_invoices', 'Hóa đơn', 'receipt', () => const InvoicesScreen()),
  TabDef('o_expenses', 'Chi phí', 'wallet', () => const ExpensesScreen()),
  TabDef('o_maint', 'Bảo trì', 'wrench', () => const MaintScreen()),
];
final tenantTabs = <TabDef>[
  TabDef('t_notifs', 'Thông báo', 'bell', () => const TNotifsScreen()),
  TabDef('t_invoices', 'Hóa đơn', 'receipt', () => const TInvoicesScreen()),
  TabDef('t_chat', 'Chat', 'chat', () => const TChatScreen()),
  TabDef('t_requests', 'Yêu cầu', 'clipboard', () => const TRequestsScreen()),
  TabDef('t_profile', 'Cá nhân', 'user', () => const TProfileScreen()),
];

/// Khách đang đăng nhập (vai trò tenant).
J? me() => Store.i.session?['role'] == 'tenant' ? tenant(Store.i.session!['id']) : null;

/// Mở màn hình mới trong tab hiện tại.
/// Ở bố cục laptop, màn mở từ danh sách bên trái hiện ở cột chi tiết bên phải.
Future<R?> nav<R>(BuildContext context, Widget w) {
  final left = context.findAncestorWidgetOfExactType<_PaneLeft>();
  if (left != null) {
    final n = left.right.currentState;
    if (n != null) {
      n.popUntil((r) => r.isFirst);
      return n.push<R>(MaterialPageRoute(builder: (_) => w));
    }
  }
  return Navigator.of(context).push<R>(MaterialPageRoute(builder: (_) => w));
}

/// Màn rộng (laptop) ≥ 1100px → menu trái + danh sách | chi tiết.
const wideMin = 1100.0;
const splitTabs = ['o_tenants', 'o_invoices', 'o_expenses', 'o_maint'];
bool isWide(BuildContext context) => Store.i.viewPref != 'phone' && MediaQuery.sizeOf(context).width >= wideMin;

class _PaneLeft extends StatelessWidget {
  const _PaneLeft({required this.right, required this.child});
  final GlobalKey<NavigatorState> right;
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

/// Chuyển tab (tùy chọn mở thêm 1 màn hình trên gốc tab).
void goTab(String key, {Widget? w, bool reset = false}) => _ShellState.cur?.goTab(key, w: w, reset: reset);

class RootGate extends StatefulWidget {
  const RootGate({super.key});
  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> with Watch {
  @override
  Widget build(BuildContext context) {
    final s = Store.i.session;
    if (s == null) {
      I18n.tenantSide = true;
      return const AuthScreen();
    }
    if (s['role'] == 'tenant') {
      final t = tenant(s['id']);
      final ok = t != null && t['status'] == 'active' && (s['v'] == null || s['v'] == t['account']?['codeVer']);
      if (!ok) {
        // khách bị xóa hoặc mật khẩu vừa được đặt lại (bằng mã) trên thiết bị khác → kết thúc phiên
        final reissued = t != null && t['status'] == 'active';
        Store.i.authMsg = reissued ? 'Mật khẩu tài khoản của bạn vừa được đặt lại trên thiết bị khác. Vui lòng đăng nhập lại bằng mật khẩu mới.' : 'Hồ sơ của bạn đã bị chủ nhà xóa khỏi hệ thống nên phiên đăng nhập đã kết thúc. Vui lòng liên hệ chủ nhà nếu có nhầm lẫn.';
        Store.i.authMsgType = reissued ? 'info' : 'err';
        WidgetsBinding.instance.addPostFrameCallback((_) => Store.i.setSession(null));
        I18n.tenantSide = true;
        return const AuthScreen();
      }
    }
    return Shell(key: ValueKey('${s['role']}:${s['id']}'), owner: s['role'] == 'owner');
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.owner});
  final bool owner;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with Watch {
  static _ShellState? cur;
  int index = 0;
  late final List<TabDef> tabs = widget.owner ? ownerTabs : tenantTabs;
  late final keys = [for (final _ in tabs) GlobalKey<NavigatorState>()];
  late final rightKeys = [for (final _ in tabs) GlobalKey<NavigatorState>()];
  final built = <int>{0};

  @override
  void initState() {
    super.initState();
    cur = this;
    lightboxDelete = widget.owner ? mediaDelete : null;
    I18n.tenantSide = !widget.owner;
  }

  @override
  void dispose() {
    if (cur == this) cur = null;
    super.dispose();
  }

  void goTab(String key, {Widget? w, bool reset = false}) {
    final i = tabs.indexWhere((t) => t.key == key);
    if (i < 0) return;
    setState(() {
      index = i;
      built.add(i);
    });
    if (w != null || reset) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final n = keys[i].currentState;
        if (n == null) return;
        n.popUntil((r) => r.isFirst);
        if (w != null) n.push(MaterialPageRoute(builder: (_) => w));
      });
    }
  }

  int badge(String k) {
    if (k == 'o_overview') return opsTasks().length + unresolvedMaint().length + ownerUnread();
    if (k == 'o_maint') return unresolvedMaint().length;
    final t = me();
    if (t == null) return 0;
    if (k == 't_notifs') return L('tnotifs').where((n) => n['tenantId'] == t['id'] && n['read'] != true).length;
    if (k == 't_invoices') return L('invoices').where((x) => x['tenantId'] == t['id'] && x['status'] == 'sent').length;
    return 0;
  }

  Widget _tabBody(int i, bool wide) {
    if (!built.contains(i)) return const SizedBox();
    if (wide && splitTabs.contains(tabs[i].key)) {
      return Row(children: [
        SizedBox(
          width: 440,
          child: _PaneLeft(
            right: rightKeys[i],
            child: Navigator(key: keys[i], onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => tabs[i].root())),
          ),
        ),
        const VerticalDivider(width: 1, color: C.line),
        Expanded(
          child: Navigator(
            key: rightKeys[i],
            onGenerateRoute: (_) => MaterialPageRoute(
              builder: (_) => const ColoredBox(
                color: C.bg,
                child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.description_outlined, size: 40, color: C.line2),
                    SizedBox(height: 8),
                    Text('Chọn một mục ở danh sách bên trái', style: TextStyle(fontWeight: FontWeight.w700, color: C.ink2)),
                    Text('Chi tiết sẽ hiện ở đây.', style: tS),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ]);
    }
    return Navigator(key: keys[i], onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => tabs[i].root()));
  }

  void _select(int i) {
    if (i == index) {
      keys[i].currentState?.popUntil((r) => r.isFirst);
      rightKeys[i].currentState?.popUntil((r) => r.isFirst);
    } else {
      setState(() {
        index = i;
        built.add(i);
      });
    }
  }

  Widget _sideNav() => Container(
        width: 220,
        decoration: const BoxDecoration(color: C.surface, border: Border(right: BorderSide(color: C.line))),
        child: SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.all(12), child: ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset(logoLock, height: 70, fit: BoxFit.cover))),
            for (var i = 0; i < tabs.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                child: Material(
                  color: i == index ? C.priSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _select(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(children: [
                        Icon(ic(tabs[i].icon), size: 20, color: i == index ? C.pri : C.ink2),
                        const SizedBox(width: 10),
                        Expanded(child: Text(tr(tabs[i].label), style: TextStyle(fontWeight: i == index ? FontWeight.w600 : FontWeight.w500, color: i == index ? C.pri : C.ink2))),
                        if (badge(tabs[i].key) > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(color: C.red, borderRadius: BorderRadius.circular(8)),
                            child: Text(badge(tabs[i].key) > 99 ? '99+' : '${badge(tabs[i].key)}', style: const TextStyle(fontSize: 10.5, color: Colors.white, fontWeight: FontWeight.w600)),
                          ),
                      ]),
                    ),
                  ),
                ),
              ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
              child: Text.rich(TextSpan(style: tS, children: [
                const TextSpan(text: 'Đang dùng: '),
                TextSpan(text: widget.owner ? 'Chủ nhà' : (me()?['name'] ?? ''), style: const TextStyle(color: C.ink, fontWeight: FontWeight.w600)),
              ])),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
              child: Btn('Xem dạng điện thoại', () => Store.i.setViewPref('phone'), icon: 'phone', block: true, sm: true),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    if (wide) {
      return Scaffold(
        backgroundColor: C.bg,
        body: Row(children: [
          _sideNav(),
          Expanded(child: IndexedStack(index: index, children: [for (var i = 0; i < tabs.length; i++) _tabBody(i, true)])),
        ]),
      );
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final n = keys[index].currentState;
        if (n != null && n.canPop()) {
          n.pop();
        } else if (index != 0) {
          setState(() => index = 0);
        }
      },
      child: Scaffold(
        backgroundColor: C.bg,
        body: IndexedStack(index: index, children: [for (var i = 0; i < tabs.length; i++) _tabBody(i, false)]),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(color: C.surface, border: Border(top: BorderSide(color: C.line))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
              child: Row(children: [
                for (var i = 0; i < tabs.length; i++)
                  Expanded(
                    child: InkWell(
                      onTap: () => _select(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Badge(
                            isLabelVisible: badge(tabs[i].key) > 0,
                            backgroundColor: C.red,
                            label: Text(badge(tabs[i].key) > 99 ? '99+' : '${badge(tabs[i].key)}', style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600)),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              width: 56,
                              height: 28,
                              decoration: BoxDecoration(color: i == index ? C.priSoft : Colors.transparent, borderRadius: BorderRadius.circular(14)),
                              child: Icon(ic(tabs[i].icon), size: 20, color: i == index ? C.pri : C.ink3),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(tr(tabs[i].label), style: TextStyle(fontSize: 11, fontWeight: i == index ? FontWeight.w600 : FontWeight.w500, color: i == index ? C.pri : C.ink3)),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Đăng xuất (dùng cho cả hai vai trò).
Future<void> confirmLogout(BuildContext context) async {
  if (await confirmBox(context, title: 'Đăng xuất?', msg: 'Bạn sẽ quay lại màn hình đăng nhập.', ok: 'Đăng xuất', danger: true)) logout();
}
