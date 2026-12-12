# Dùng Google Sheets làm nơi lưu dữ liệu ChanHome

App ChanHome đã có sẵn phần đồng bộ. Bạn chỉ cần tạo 1 Google Sheet + dán đoạn mã Apps Script (khoảng 10 phút, làm 1 lần).

## Cách hoạt động

```
App ChanHome (điện thoại chủ nhà, khách)  ⇄  Apps Script Web App  ⇄  Google Sheet + thư mục Drive "ChanHome – Ảnh"
```

- Mỗi loại dữ liệu là 1 trang tính, tên tiếng Việt kèm tên bảng trong ngoặc: `Khách thuê (tenants)`, `Hóa đơn (invoices)`, `Bảo trì định kỳ (pm)`, `Cấu hình (_meta)`… Trang **Mục lục** đầu tiên liệt kê 23 bảng, nội dung và số dòng của từng bảng.
- Tiêu đề cột dạng `Họ tên · name`: đổi phần tiếng Việt thoải mái, **giữ phần sau dấu `·`**. Đổi tên trang cũng được, **giữ phần trong ngoặc**.
- Cột cuối `_json` là bản đầy đủ cho app — **không xóa/sửa cột này**.
- Sửa một ô ở cột dễ đọc (ví dụ đổi số điện thoại, giá thuê) → lần đồng bộ sau app sẽ nhận giá trị mới.
- Ảnh CCCD, hợp đồng, chứng từ lưu trong thư mục Drive **riêng tư** của bạn, app tải ảnh qua Apps Script (không công khai link).
- App vẫn giữ bản sao trên máy → mất mạng vẫn dùng được, có mạng lại sẽ tự gửi.
- Mỗi lần lưu, app chỉ gửi những bản ghi thay đổi → chủ nhà và khách dùng cùng lúc không ghi đè lẫn nhau. Mỗi phút app tự tải bản mới.

## Bước 1 — Mở Sheet và dán mã

File **ChanHome DB** đã được tạo sẵn trong thư mục Drive **CHAN HOME**, chứa toàn bộ dữ liệu hiện có của app (24 trang):
<https://docs.google.com/spreadsheets/d/10IrEhG0ev3plGLiN2ZgWPmZo0nf9oZzC380tkpr0wE4/edit>

> Muốn tạo lại từ đầu: tải `ChanHome_DB.xlsx` trong thư mục này lên Drive rồi mở bằng Google Trang tính, hoặc tạo Sheet trống (<https://sheets.new>) và chạy `setup` ở Bước 3 để tạo đủ các trang trống.

1. Mở file trên → menu **Tiện ích mở rộng → Apps Script**.
2. Xóa nội dung `Code.gs` mặc định, dán toàn bộ nội dung file [`Code.gs`](Code.gs) trong thư mục này → bấm 💾 Lưu.

## Bước 2 — Đặt mã bảo mật (TOKEN)

1. Trong Apps Script: biểu tượng ⚙️ **Cài đặt dự án** → kéo xuống **Thuộc tính tập lệnh** → **Thêm thuộc tính tập lệnh**.
2. Thuộc tính: `TOKEN` — Giá trị: một chuỗi dài khó đoán, ví dụ `chanhome-7f3k9q2m-2026` (tối thiểu 6 ký tự). Lưu lại.

## Bước 3 — Cấp quyền

1. Quay lại **Trình chỉnh sửa**, chọn hàm `setup` ở thanh trên → **Chạy**.
2. Google hỏi quyền → chọn tài khoản → *Nâng cao* → *Đi tới … (không an toàn)* → **Cho phép**. (Đây là mã của chính bạn nên Google cảnh báo như vậy.)
3. Thấy log “OK – đã tạo 23 trang dữ liệu, Mục lục và thư mục ảnh.” là xong. Chạy lại `setup` lúc nào cũng an toàn, không mất dữ liệu.

## Bước 4 — Triển khai Web App

1. **Triển khai → Tùy chọn triển khai mới** → biểu tượng ⚙️ chọn **Ứng dụng web**.
2. *Thực thi dưới dạng*: **Tôi** — *Người có quyền truy cập*: **Bất kỳ ai**.
3. **Triển khai** → sao chép **URL ứng dụng web** (dạng `https://script.google.com/macros/s/AKfy…/exec`).

> Sau này sửa `Code.gs` thì vào **Triển khai → Quản lý triển khai → ✏️ → Phiên bản: Phiên bản mới → Triển khai** (URL giữ nguyên).

## Bước 5 — Kết nối trong app

1. Đăng nhập chủ nhà → **Tổng quan → Tài khoản → Lưu trữ dữ liệu → Google Sheets**.
2. Dán **Đường dẫn Web App** và **TOKEN** → **Lưu & kiểm tra kết nối**.
3. Lần đầu:
   - Máy chủ nhà đang dùng (dữ liệu trên máy là bản đúng nhất) → bấm **Đẩy toàn bộ dữ liệu trên máy lên Sheet**. Bản ghi trùng mã sẽ được ghi đè bằng dữ liệu trên máy.
   - Máy thứ 2 trở đi → bấm **Tải dữ liệu từ Sheet về máy này**.
4. Bật **Tự động đồng bộ** (mặc định đã bật).

## Build bản release (APK phát cho chủ nhà và khách)

Khách không vào được phần cài đặt của chủ nhà, nên bản phát cho khách phải gắn sẵn URL + TOKEN. Dùng 2 script trong thư mục `scripts` (mở PowerShell tại thư mục project):

1. **Tạo khóa ký — chỉ làm 1 lần:**
   ```powershell
   .\scripts\tao_khoa_ky.ps1
   ```
   Tự đặt mật khẩu (từ 8 ký tự, chữ không dấu + số). Script tạo `android\chanhome-release.keystore` và `android\key.properties`.
   **Sao lưu 2 file này và mật khẩu** (USB / Drive riêng). Mất khóa thì không phát được bản cập nhật — khách phải gỡ app cài lại.
2. **Build:**
   ```powershell
   .\scripts\build_release.ps1
   ```
   Nhập TOKEN khi được hỏi (không hiện trên màn hình). Script kiểm tra kết nối Sheet rồi build ra `dist\ChanHome-<phiên bản>.apk`.
   Thêm `-Split` để có thêm 3 file nhỏ (~20 MB) theo từng loại máy.
3. Lần sau cập nhật app: tăng `version:` trong `pubspec.yaml` (ví dụ `1.0.1+2`), chạy lại bước 2. Khách cài đè lên bản cũ, dữ liệu giữ nguyên.

Bản release khác bản thử: không hiện "Tài khoản dùng thử", không có "Khôi phục dữ liệu mẫu", "Quên mật khẩu" chủ nhà không hiện mã trên màn hình (đặt lại mật khẩu bằng cách sửa `"password"` trong ô `_json` dòng `owner` ở trang **Cấu hình (_meta)**). Chủ nhà đổi mật khẩu trong app: **Tài khoản → Đổi mật khẩu chủ nhà** — nên đổi ngay vì mật khẩu mẫu `chanhome` ai cũng biết.

Máy mới cài: app tự tải dữ liệu từ Sheet; chưa tải được (mất mạng) thì app **không** tự đẩy dữ liệu trên máy lên, tránh ghi đè dữ liệu thật.

## Lưu ý bảo mật

- Ai có cả URL **và** TOKEN đều đọc/ghi được toàn bộ dữ liệu (kể cả ảnh CCCD). Không đăng 2 thông tin này công khai.
- TOKEN nằm trong app phát cho khách, nên một khách rành kỹ thuật có thể lấy ra được. Với nhà trọ quy mô nhỏ thì chấp nhận được; nếu cần chặt hơn (mỗi khách chỉ thấy dữ liệu của mình) thì nên chuyển sang Firebase/Supabase có đăng nhập phía máy chủ.
- Muốn đổi TOKEN: sửa Script Property, rồi cập nhật lại trong app (và build lại app cho khách).
- Giới hạn của Google (tài khoản thường): ~20.000 lần gọi/ngày, mỗi lần chạy tối đa 6 phút — dư cho vài chục phòng.
- **Khôi phục dữ liệu mẫu** trong app khi đang kết nối sẽ ghi đè dữ liệu trên Sheet. Nên sao lưu Sheet (Tệp → Tạo bản sao) trước khi thử.
