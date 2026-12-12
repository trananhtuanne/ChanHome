// Ngôn ngữ · Tiếng Việt / English – chuyển từ 16_i18n.js (ChanHome v7).
// Áp dụng cho màn hình đăng nhập và toàn bộ app khách thuê (khách nước ngoài).
// App chủ nhà giữ tiếng Việt. Nội dung do người dùng tự gõ (tin nhắn, mô tả) giữ nguyên.
import 'i18n_en.dart';

class I18n {
  static String lang = 'vi';
  /// true khi đang ở màn đăng nhập hoặc app khách thuê.
  static bool tenantSide = true;
  static bool get active => lang == 'en' && tenantSide;
}

String trEN(String s) {
  final k = s.trim();
  if (k.isEmpty) return s;
  final d = enDict[k];
  if (d != null) return s.replaceFirst(k, d);
  for (final r in enRx) {
    final m = r.$1.firstMatch(k);
    if (m != null) return s.replaceFirst(k, r.$2(m, trEN));
  }
  return s;
}

/// Dịch nếu đang bật tiếng Anh cho khách.
String tr(String s) => I18n.active ? trEN(s) : s;
String? trN(String? s) => s == null ? null : tr(s);
