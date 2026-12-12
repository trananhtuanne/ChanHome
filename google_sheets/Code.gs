/**
 * ChanHome – Cơ sở dữ liệu Google Sheets (Apps Script Web App).
 *
 * Mỗi bộ dữ liệu của app nằm trên 1 trang tính, ví dụ "Khách thuê (tenants)", "Hóa đơn (invoices)".
 * - Hàng 1 là tiêu đề dạng "Tên tiếng Việt · tên_trường". Có thể đổi phần tiếng Việt, GIỮ phần sau dấu "·".
 * - Tên trang có thể đổi phần tiếng Việt, GIỮ phần trong ngoặc, ví dụ "(tenants)".
 * - Cột cuối "_json" giữ bản ghi đầy đủ (đúng kiểu dữ liệu). Không xóa / sửa cột này.
 *   Sửa một ô ở cột dễ đọc → lần tải về sau app nhận giá trị mới (giữ đúng kiểu số/chữ).
 * - Ảnh (CCCD, hợp đồng, chứng từ, ảnh bảo trì) lưu trong thư mục Drive riêng tư "ChanHome – Ảnh",
 *   trong dữ liệu chỉ lưu mã "gdrive:<id>".
 *
 * Cài đặt: xem HUONG_DAN.md. Bắt buộc đặt Script Property TOKEN, rồi chạy hàm setup() 1 lần.
 */

/* Lược đồ CSDL: tên bảng → [tên trang, mô tả, loại (list/map/meta), {trường: nhãn}].
   Trường mới mà app gửi lên nhưng chưa có ở đây sẽ tự thêm cột. */
var SCHEMA = /*SCHEMA*/{
  "properties": ["Nhà", "Các căn nhà / tòa nhà cho thuê", "list", {
    "id": "Mã nhà", "name": "Tên nhà", "short": "Tên ngắn", "type": "Loại hình", "address": "Địa chỉ",
    "anonEnabled": "Cho nhắc ẩn danh", "fees": "Phí mặc định", "elecPrice": "Giá điện", "createdAt": "Ngày tạo"}],
  "rooms": ["Phòng", "Phòng / box trong từng nhà", "list", {
    "id": "Mã phòng", "propId": "Mã nhà", "code": "Số phòng", "floor": "Tầng", "price": "Giá thuê",
    "boxes": "Các box", "anon": "Nhắc ẩn danh", "createdAt": "Ngày tạo"}],
  "tenants": ["Khách thuê", "Hồ sơ khách thuê, hợp đồng, mã đăng nhập, phí riêng", "list", {
    "id": "Mã khách", "name": "Họ tên", "phone": "Số điện thoại", "email": "Gmail", "propId": "Mã nhà",
    "roomId": "Mã phòng", "box": "Box", "status": "Trạng thái", "nationality": "Quốc tịch", "country": "Quốc gia",
    "cccd": "Số CCCD / hộ chiếu", "plate": "Biển số xe", "people": "Số người ở", "moveIn": "Ngày vào ở",
    "months": "Thời hạn (tháng)", "endDate": "Ngày hết hạn", "price": "Giá thuê", "deposit": "Tiền cọc",
    "fees": "Phí riêng", "lang": "Ngôn ngữ", "emergency": "Liên hệ khẩn cấp", "note": "Ghi chú",
    "account": "Tài khoản đăng nhập", "renewal": "Gia hạn", "cccdImgs": "Ảnh CCCD / hộ chiếu",
    "contractImgs": "Ảnh hợp đồng", "createdAt": "Ngày tạo"}],
  "invoices": ["Hóa đơn", "Hóa đơn tiền phòng hằng tháng", "list", {
    "id": "Mã", "code": "Số hóa đơn", "period": "Kỳ", "tenantId": "Mã khách", "propId": "Mã nhà",
    "roomId": "Mã phòng", "box": "Box", "status": "Trạng thái", "rent": "Tiền phòng", "elecMode": "Cách tính điện",
    "elecFlat": "Điện trọn gói", "elecPrice": "Giá điện", "elecOld": "Số điện cũ", "elecNew": "Số điện mới",
    "water": "Nước", "wifi": "Wifi", "others": "Phí khác", "discount": "Giảm giá", "discountNote": "Lý do giảm",
    "note": "Ghi chú", "due": "Hạn thanh toán", "payContent": "Nội dung chuyển khoản", "batchId": "Đợt gửi",
    "createdAt": "Ngày tạo", "sentAt": "Ngày gửi", "viewedAt": "Khách xem lúc", "paidAt": "Ngày thanh toán",
    "method": "Hình thức", "bankId": "Tài khoản nhận"}],
  "batches": ["Đợt gửi hóa đơn", "Các đợt gửi hóa đơn hàng loạt", "list", {
    "id": "Mã đợt", "name": "Tên đợt", "status": "Trạng thái", "createdAt": "Ngày tạo",
    "scheduledAt": "Hẹn gửi", "sentAt": "Đã gửi lúc", "invoiceIds": "Các hóa đơn"}],
  "meters": ["Chỉ số điện nước", "Chỉ số công tơ theo tháng (mỗi dòng 1 tháng)", "map", {}],
  "fixed": ["Chi phí cố định", "Chi phí cố định theo nhà và tháng (điện, nước, internet, ảnh chứng từ…)", "map", {}],
  "varExp": ["Chi phí lưu động", "Chi phí phát sinh: sửa chữa, mua sắm thiết bị…", "list", {
    "id": "Mã", "date": "Ngày", "propId": "Mã nhà", "roomId": "Mã phòng", "type": "Loại", "equip": "Thiết bị",
    "amount": "Số tiền", "note": "Ghi chú", "receipt": "Ảnh chứng từ", "maintId": "Từ yêu cầu bảo trì"}],
  "maint": ["Bảo trì – sự cố", "Yêu cầu sửa chữa / sự cố", "list", {
    "id": "Mã", "date": "Ngày", "propId": "Mã nhà", "roomId": "Mã phòng", "box": "Box", "tenantId": "Mã khách",
    "category": "Hạng mục", "content": "Nội dung", "detail": "Chi tiết", "priority": "Mức ưu tiên",
    "status": "Trạng thái", "source": "Nguồn", "reporter": "Người báo", "resolution": "Cách xử lý",
    "note": "Ghi chú", "images": "Ảnh", "resImgs": "Ảnh sau sửa", "videoName": "Video", "videoSize": "Dung lượng video",
    "videoAt": "Video lúc", "history": "Lịch sử"}],
  "pm": ["Bảo trì định kỳ", "Lịch bảo trì định kỳ (vệ sinh máy lạnh, PCCC…)", "list", {
    "id": "Mã", "propId": "Mã nhà", "roomId": "Mã phòng", "equip": "Thiết bị", "mode": "Kiểu lặp",
    "cycle": "Chu kỳ", "unit": "Đơn vị", "lastDate": "Lần gần nhất", "nextDate": "Lần tới", "active": "Đang bật",
    "remindedFor": "Đã nhắc cho", "note": "Ghi chú", "history": "Lịch sử", "createdAt": "Ngày tạo"}],
  "complaints": ["Khiếu nại", "Khiếu nại / góp ý của khách", "list", {
    "id": "Mã", "date": "Ngày", "tenantId": "Mã khách", "content": "Nội dung", "detail": "Chi tiết",
    "priority": "Mức ưu tiên", "status": "Trạng thái", "resolution": "Cách xử lý"}],
  "inventory": ["Kho đồ", "Đồ dùng / thiết bị trong kho", "list", {
    "id": "Mã", "name": "Tên", "qty": "Số lượng", "condition": "Tình trạng", "location": "Vị trí", "note": "Ghi chú"}],
  "notifs": ["Thông báo chủ nhà", "Thông báo gửi cho chủ nhà", "list", {
    "id": "Mã", "time": "Thời gian", "type": "Loại", "title": "Tiêu đề", "text": "Nội dung", "propId": "Mã nhà",
    "tenantId": "Mã khách", "ref": "Liên kết", "read": "Đã đọc"}],
  "tnotifs": ["Thông báo khách", "Thông báo gửi cho từng khách", "list", {
    "id": "Mã", "tenantId": "Mã khách", "time": "Thời gian", "type": "Loại", "title": "Tiêu đề",
    "content": "Nội dung", "ref": "Liên kết", "read": "Đã đọc"}],
  "broadcasts": ["Thông báo chung", "Thông báo gửi hàng loạt", "list", {
    "id": "Mã", "title": "Tiêu đề", "content": "Nội dung", "target": "Gửi tới", "recipients": "Người nhận",
    "status": "Trạng thái", "createdAt": "Ngày tạo", "scheduledAt": "Hẹn gửi", "sentAt": "Đã gửi lúc"}],
  "messages": ["Tin nhắn", "Tin nhắn giữa chủ nhà và khách", "list", {
    "id": "Mã", "tenantId": "Mã khách", "from": "Người gửi", "text": "Nội dung", "time": "Thời gian", "images": "Ảnh"}],
  "anon": ["Nhắc nhở ẩn danh", "Nhắc nhở ẩn danh giữa các khách", "list", {
    "id": "Mã", "propId": "Mã nhà", "roomId": "Mã phòng", "fromTenantId": "Người gửi", "toTenantId": "Người nhận",
    "content": "Nội dung", "images": "Ảnh", "time": "Thời gian", "report": "Báo cáo"}],
  "violations": ["Vi phạm nội quy", "Ghi nhận vi phạm nội quy", "list", {
    "id": "Mã", "tenantId": "Mã khách", "date": "Ngày", "content": "Nội dung", "handling": "Cách xử lý", "note": "Ghi chú"}],
  "banks": ["Tài khoản ngân hàng", "Tài khoản nhận tiền và cú pháp nội dung chuyển khoản", "list", {
    "id": "Mã", "bank": "Ngân hàng", "holder": "Chủ tài khoản", "number": "Số tài khoản", "scope": "Phạm vi",
    "propId": "Mã nhà", "roomId": "Mã phòng", "isDefault": "Mặc định", "syntax": "Cú pháp nội dung"}],
  "reminders": ["Nhắc nợ", "Lịch sử các lần nhắc nợ", "list", {"id": "Mã", "time": "Thời gian", "items": "Danh sách"}],
  "residence": ["Tạm trú", "Yêu cầu đăng ký tạm trú", "list", {
    "id": "Mã", "tenantId": "Mã khách", "status": "Trạng thái", "requestedAt": "Ngày yêu cầu",
    "doneAt": "Ngày xong", "note": "Ghi chú"}],
  "hist": ["Lịch sử tháng", "Số liệu tổng hợp các tháng trước (doanh thu, lấp đầy…)", "map", {}],
  "_meta": ["Cấu hình", "Thông tin chủ nhà, bộ đếm số hóa đơn, phiên bản dữ liệu, cờ hệ thống", "meta", {}]
}/*END*/;

var IMG_FOLDER = 'ChanHome – Ảnh';
var INDEX_SHEET = 'Mục lục';
var HEAD_BG = '#DFEFF6', HEAD_INK = '#0A5C80';

function doGet() {
  return json_({ ok: true, app: 'ChanHome', hint: 'Dùng POST' });
}

function doPost(e) {
  var req;
  try { req = JSON.parse(e.postData.contents); } catch (err) { return json_({ ok: false, error: 'Dữ liệu gửi lên không hợp lệ' }); }
  var token = PropertiesService.getScriptProperties().getProperty('TOKEN');
  if (!token) return json_({ ok: false, error: 'Chưa đặt TOKEN trong Script Properties' });
  if (req.token !== token) return json_({ ok: false, error: 'Sai mã bảo mật (token)' });
  try {
    switch (req.action) {
      case 'ping': return json_({ ok: true, sheet: SpreadsheetApp.getActive().getName(), url: SpreadsheetApp.getActive().getUrl() });
      case 'pull': return json_({ ok: true, db: pull_() });
      case 'push': return json_(withLock_(function () { return push_(req.ops || {}); }));
      case 'upload': return json_({ ok: true, id: upload_(req.data, req.name) });
      case 'image': return json_({ ok: true, data: image_(req.id) });
      default: return json_({ ok: false, error: 'Không rõ thao tác: ' + req.action });
    }
  } catch (err) {
    return json_({ ok: false, error: String(err && err.message || err) });
  }
}

function json_(o) {
  return ContentService.createTextOutput(JSON.stringify(o)).setMimeType(ContentService.MimeType.JSON);
}

function withLock_(fn) {
  var lock = LockService.getScriptLock();
  lock.waitLock(30000);
  try { return fn(); } finally { lock.releaseLock(); }
}

/* ---------- trang tính & tiêu đề ---------- */
function kind_(name) { return SCHEMA[name] ? SCHEMA[name][2] : null; }
function isMapLike_(name) { var k = kind_(name); return k === 'map' || k === 'meta'; }
function tabName_(name) { return SCHEMA[name][0] + ' (' + name + ')'; }
function label_(name, field) {
  var f = SCHEMA[name] && SCHEMA[name][3];
  return f && f[field] ? f[field] + ' · ' + field : field;
}
/** "Họ tên · name" → "name" */
function headKey_(h) {
  h = String(h || '');
  var i = h.lastIndexOf('·');
  return (i >= 0 ? h.substring(i + 1) : h).trim();
}

/** Tìm trang của bảng: theo "(tên)" ở cuối, hoặc đúng tên bảng (bản cũ). */
function findSheet_(name) {
  var ss = SpreadsheetApp.getActive();
  var exact = ss.getSheetByName(name);
  if (exact) return exact;
  var suffix = '(' + name + ')';
  var all = ss.getSheets();
  for (var i = 0; i < all.length; i++) {
    var n = all[i].getName();
    if (n.length >= suffix.length && n.substring(n.length - suffix.length) === suffix) return all[i];
  }
  return null;
}

function styleHead_(sh) {
  var lc = Math.max(1, sh.getLastColumn());
  sh.getRange(1, 1, 1, lc).setFontWeight('bold').setBackground(HEAD_BG).setFontColor(HEAD_INK).setWrap(true).setVerticalAlignment('middle');
  sh.setFrozenRows(1);
  sh.setFrozenColumns(1);
  var jc = sh.getRange(1, 1, 1, lc).getValues()[0].map(headKey_).indexOf('_json');
  if (jc >= 0) sh.getRange(1, jc + 1).setBackground('#E6EAF1').setFontColor('#475569').setNote('Bản ghi đầy đủ cho app. Không xóa / sửa cột này.');
}

function sheet_(name) {
  var sh = findSheet_(name);
  if (sh) return sh;
  sh = SpreadsheetApp.getActive().insertSheet(tabName_(name));
  var head;
  if (isMapLike_(name)) {
    head = [name === '_meta' ? 'Khóa · key' : 'Tháng / khóa · key', '_json'];
  } else {
    var fields = Object.keys(SCHEMA[name][3]);
    if (fields.indexOf('id') < 0) fields.unshift('id');
    head = fields.map(function (f) { return label_(name, f); }).concat(['_json']);
  }
  sh.getRange(1, 1, 1, head.length).setNumberFormat('@').setValues([head]);
  styleHead_(sh);
  sh.setColumnWidths(1, head.length, 130);
  sh.setColumnWidth(head.length, 260);
  return sh;
}

/* ---------- đọc ---------- */
function cellToValue_(cell, orig) {
  if (orig === undefined || orig === null) return cell === '' ? null : cell;
  if (typeof orig === 'object') {
    try { return JSON.parse(cell); } catch (e) { return orig; }
  }
  if (typeof orig === 'number') {
    // nhận "3.100.000", "3,100,000 đ", "2.5"
    var s = String(cell).replace(/[^\d.,-]/g, '');
    s = /^-?\d{1,3}([.,]\d{3})+$/.test(s) ? s.replace(/[.,]/g, '') : s.replace(',', '.');
    var n = Number(s);
    return s === '' || isNaN(n) ? orig : n;
  }
  if (typeof orig === 'boolean') return String(cell).toUpperCase() === 'TRUE';
  return String(cell);
}

function display_(v) {
  if (v === null || v === undefined) return '';
  if (typeof v === 'object') return JSON.stringify(v);
  return String(v);
}

function readSheet_(name) {
  var sh = findSheet_(name);
  if (!sh || sh.getLastRow() < 2) return [];
  var vals = sh.getRange(1, 1, sh.getLastRow(), sh.getLastColumn()).getDisplayValues();
  var head = vals[0].map(headKey_);
  var jc = head.indexOf('_json');
  var mapLike = isMapLike_(name);
  var out = [];
  for (var r = 1; r < vals.length; r++) {
    var row = vals[r];
    if (!row[0]) continue;
    var rec = {};
    try { rec = jc >= 0 && row[jc] ? JSON.parse(row[jc]) : {}; } catch (e) { rec = {}; }
    if (!mapLike) {
      for (var c = 0; c < head.length; c++) {
        var k = head[c];
        if (!k || c === jc) continue;
        var orig = rec[k];
        if (orig === undefined && row[c] === '') continue; // cột trống của trường bản ghi không có
        if (display_(orig) !== row[c]) rec[k] = cellToValue_(row[c], orig);
      }
    }
    out.push({ key: row[0], rec: rec });
  }
  return out;
}

function pull_() {
  var db = { version: 3 };
  Object.keys(SCHEMA).forEach(function (n) {
    var k = kind_(n);
    if (k === 'list') db[n] = readSheet_(n).map(function (x) { return x.rec; });
    else if (k === 'map') {
      var m = {};
      readSheet_(n).forEach(function (x) { m[x.key] = x.rec; });
      db[n] = m;
    }
  });
  readSheet_('_meta').forEach(function (x) { db[x.key] = x.rec; });
  return db;
}

/* ---------- ghi ---------- */
// ops = { tenants: { upsert: [ {key, rec} ], del: [key] }, ... }
function push_(ops) {
  var counts = {};
  Object.keys(ops).forEach(function (name) {
    if (!SCHEMA[name]) return;
    var op = ops[name];
    var sh = sheet_(name);
    var mapLike = isMapLike_(name);
    var lastCol = Math.max(2, sh.getLastColumn());
    var head = sh.getRange(1, 1, 1, lastCol).getValues()[0].map(headKey_);
    var jc = head.indexOf('_json');
    // thêm cột cho trường mới (bảng danh sách), chèn trước cột _json
    if (!mapLike) {
      var add = [];
      (op.upsert || []).forEach(function (u) {
        Object.keys(u.rec).forEach(function (k) { if (head.indexOf(k) < 0 && add.indexOf(k) < 0) add.push(k); });
      });
      if (add.length) {
        sh.insertColumnsBefore(jc + 1, add.length);
        sh.getRange(1, jc + 1, 1, add.length).setValues([add.map(function (k) { return label_(name, k); })]);
        styleHead_(sh);
        head = sh.getRange(1, 1, 1, sh.getLastColumn()).getValues()[0].map(headKey_);
        jc = head.indexOf('_json');
      }
    }
    var n = sh.getLastRow();
    var keys = n >= 2 ? sh.getRange(2, 1, n - 1, 1).getDisplayValues().map(function (r) { return r[0]; }) : [];
    var index = {};
    keys.forEach(function (k, i) { index[k] = i + 2; });
    var appendRows = [];
    (op.upsert || []).forEach(function (u) {
      var row = head.map(function (h, c) {
        if (c === 0) return String(u.key);
        if (c === jc) return JSON.stringify(u.rec);
        return mapLike ? '' : display_(u.rec[h]);
      });
      if (index[u.key]) {
        sh.getRange(index[u.key], 1, 1, row.length).setNumberFormat('@').setValues([row]);
      } else {
        appendRows.push(row);
      }
    });
    if (appendRows.length) {
      var start = sh.getLastRow() + 1;
      sh.getRange(start, 1, appendRows.length, head.length).setNumberFormat('@').setValues(appendRows);
    }
    var del = (op.del || []).map(function (k) { return index[k]; }).filter(Boolean).sort(function (a, b) { return b - a; });
    del.forEach(function (r) { sh.deleteRow(r); });
    counts[name] = { upsert: (op.upsert || []).length, del: del.length };
  });
  try { refreshIndex_(); } catch (e) {}
  return { ok: true, counts: counts };
}

/* ---------- mục lục ---------- */
function refreshIndex_() {
  var ss = SpreadsheetApp.getActive();
  var sh = ss.getSheetByName(INDEX_SHEET) || ss.insertSheet(INDEX_SHEET, 0);
  var rows = [['Trang tính', 'Bảng (app)', 'Nội dung', 'Số dòng']];
  Object.keys(SCHEMA).forEach(function (n) {
    var s = findSheet_(n);
    rows.push([s ? s.getName() : tabName_(n), n, SCHEMA[n][1], s ? Math.max(0, s.getLastRow() - 1) : 0]);
  });
  sh.clearContents();
  sh.getRange(1, 1, rows.length, 4).setValues(rows);
  sh.getRange(1, 1, 1, 4).setFontWeight('bold').setBackground(HEAD_BG).setFontColor(HEAD_INK);
  sh.setFrozenRows(1);
  sh.setColumnWidth(1, 220); sh.setColumnWidth(2, 110); sh.setColumnWidth(3, 460); sh.setColumnWidth(4, 80);
  var note = rows.length + 2;
  sh.getRange(note, 1, 4, 1).setValues([
    ['Ghi chú:'],
    ['• Cột "_json" ở cuối mỗi trang là bản ghi đầy đủ cho app — không xóa / sửa.'],
    ['• Đổi tên trang/tiêu đề được, nhưng giữ phần "(tên bảng)" và phần sau dấu "·".'],
    ['• Ảnh lưu trong thư mục Drive riêng tư "' + IMG_FOLDER + '".']
  ]);
  sh.getRange(note, 1).setFontWeight('bold');
}

/* ---------- ảnh ---------- */
function folder_() {
  var it = DriveApp.getFoldersByName(IMG_FOLDER);
  return it.hasNext() ? it.next() : DriveApp.createFolder(IMG_FOLDER);
}

function upload_(dataUri, name) {
  var m = /^data:([^;]+);base64,(.*)$/.exec(dataUri || '');
  if (!m) throw new Error('Ảnh không hợp lệ');
  var blob = Utilities.newBlob(Utilities.base64Decode(m[2]), m[1], name || ('anh_' + Date.now() + '.jpg'));
  return folder_().createFile(blob).getId();
}

function image_(id) {
  var b = DriveApp.getFileById(id).getBlob();
  return 'data:' + b.getContentType() + ';base64,' + Utilities.base64Encode(b.getBytes());
}

/**
 * Chạy 1 lần trong trình soạn thảo: cấp quyền Drive/Sheets, tạo đủ các trang + Mục lục + thư mục ảnh.
 * Chạy lại cũng an toàn (không xóa dữ liệu).
 */
function setup() {
  Object.keys(SCHEMA).forEach(function (n) { sheet_(n); });
  refreshIndex_();
  // bỏ trang trống mặc định
  var ss = SpreadsheetApp.getActive();
  ['Sheet1', 'Trang tính1', 'Trang tính 1'].forEach(function (n) {
    var s = ss.getSheetByName(n);
    if (s && s.getLastRow() === 0 && ss.getSheets().length > 1) ss.deleteSheet(s);
  });
  ss.setActiveSheet(ss.getSheetByName(INDEX_SHEET));
  folder_();
  var hasToken = !!PropertiesService.getScriptProperties().getProperty('TOKEN');
  Logger.log('OK – đã tạo ' + Object.keys(SCHEMA).length + ' trang dữ liệu, Mục lục và thư mục ảnh.' +
    (hasToken ? '' : ' CHÚ Ý: chưa đặt Script Property TOKEN.'));
}
