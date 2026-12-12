/// Bản dùng thử (debug) hiện tài khoản mẫu, mã xác nhận ngay trên màn hình, nút khôi phục dữ liệu mẫu.
/// Bản release (bản chính thức phát cho khách) tắt hết những thứ đó.
/// Ép bật lại khi build: --dart-define=DEMO=true
const bool kDemoMode = bool.fromEnvironment('DEMO', defaultValue: !bool.fromEnvironment('dart.vm.product'));
