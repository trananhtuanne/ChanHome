import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/store.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.i.load();
  Store.i.onToast = (m) => toast(m);
  runApp(const ChanHomeRoot());
}

class ChanHomeApp extends StatelessWidget {
  const ChanHomeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ChanHome – Quản lý nhà cho thuê',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: messengerKey,
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: buildTheme(),
        // Trên web/desktop: giới hạn bề rộng như điện thoại.
        builder: (context, child) {
          final w = MediaQuery.sizeOf(context).width;
          if (w <= 600 || (w >= 1100 && Store.i.viewPref != 'phone' && Store.i.session != null)) return child!;
          return ColoredBox(
            color: const Color(0xFFD6D6D6),
            child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 430), child: ClipRect(child: child))),
          );
        },
        home: const RootGate(),
      );
}

/// Dựng lại khi đổi chế độ xem / đăng nhập.
class ChanHomeRoot extends StatelessWidget {
  const ChanHomeRoot({super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: Store.i, builder: (_, _) => ChanHomeApp()); // ignore: prefer_const_constructors
}
