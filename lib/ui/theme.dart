// Màu & kiểu chữ – lấy từ styles.css của bản HTML.
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class C {
  // Ocean · Modern Blue (ChanHome v7)
  static const bg = Color(0xFFE4E4E4);
  static const surface = Colors.white;
  static const surface2 = Color(0xFFF7F8FB);
  static const line = Color(0xFFE3E7EF);
  static const line2 = Color(0xFFCBD3E1);
  static const ink = Color(0xFF172033);
  static const ink2 = Color(0xFF46526A);
  static const ink3 = Color(0xFF7B879D);
  static const slate = Color(0xFF475569);
  static const pri = Color(0xFF0B6E99);
  static const pri2 = Color(0xFF095A7D);
  static const priSoft = Color(0xFFE2F1F7);
  static const priInk = Color(0xFF08506F);
  static const priLine = Color(0xFFC9E2EE);
  static const deep = Color(0xFF0B2233);
  static const deepSub = Color(0xFF4A6577);
  static const green = Color(0xFF11845B);
  static const greenSoft = Color(0xFFE7F6EF);
  static const amber = Color(0xFFB45F06);
  static const amberSoft = Color(0xFFFEF1E2);
  static const red = Color(0xFFD1343F);
  static const redSoft = Color(0xFFFDECEE);
  static const blue = Color(0xFF0B6E99);
  static const blueSoft = Color(0xFFE2F1F7);
  static const violet = Color(0xFF5B4BD1);
  static const violetSoft = Color(0xFFEFEDFD);
  static const graySoft = Color(0xFFEEF1F6);
  static const chip = Color(0xFFE6EAF1);
  static const boxBg = Color(0xFFDFEFF6);
  static const boxInk = Color(0xFF0A5C80);
  // biểu đồ (giữ như bản HTML)
  static const rev = Color(0xFF11624F);
  static const cost = Color(0xFFD9A441);
  static const fixed = Color(0xFF8A6D3B);
  static const profit = Color(0xFF2459A8);
  // thanh tỉ lệ (meter) theo Ocean
  static const meterCost = Color(0xFF7CC0DD);
  static const meterFixed = Color(0xFF0B6E99);

  static const shadow = [BoxShadow(color: Color(0x0F172033), blurRadius: 2, offset: Offset(0, 1)), BoxShadow(color: Color(0x08172033), spreadRadius: 1)];

  static Color tone(String t) => switch (t) {
        'green' => green,
        'amber' => amber,
        'red' => red,
        'blue' => blue,
        'violet' => violet,
        _ => slate,
      };
  static Color toneSoft(String t) => switch (t) {
        'green' => greenSoft,
        'amber' => amberSoft,
        'red' => redSoft,
        'blue' => blueSoft,
        'violet' => violetSoft,
        _ => graySoft,
      };
}

const radius = 10.0;

/// Logo ChanHome (lấy từ bản v7).
const logoLock = 'assets/logo/logo_lock.jpg';
const logoHero = 'assets/logo/logo_hero.jpg';
const logoMark = 'assets/logo/logo_mark.png';

ThemeData buildTheme({bool webFont = true}) {
  final font = webFont ? GoogleFonts.firaSans().fontFamily : null;
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: font,
    colorScheme: ColorScheme.fromSeed(seedColor: C.pri, primary: C.pri, surface: C.surface),
    scaffoldBackgroundColor: C.bg,
    splashFactory: InkRipple.splashFactory,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: C.ink, displayColor: C.ink, fontFamily: font),
    dividerColor: C.line,
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: C.surface,
      hintStyle: const TextStyle(color: C.ink3, fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: C.line2)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: C.line2)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: C.pri, width: 1.6)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: C.red)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: C.red, width: 1.4)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: C.surface, surfaceTintColor: Colors.transparent),
    dialogTheme: const DialogThemeData(backgroundColor: C.surface, surfaceTintColor: Colors.transparent),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: C.ink),
  );
}

const tT = TextStyle(fontWeight: FontWeight.w500, fontSize: 14, color: C.ink);
const tS = TextStyle(color: C.ink3, fontSize: 12.5);
const tAmt = TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: C.ink, fontFeatures: [FontFeature.tabularFigures()]);
const tLabel = TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: C.slate);
