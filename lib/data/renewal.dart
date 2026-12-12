// Gia hạn hợp đồng tự động – chuyển từ 15_renewal.js (ChanHome v7).
//   E = ngày hết hạn; R = ngày tự gia hạn = E − 1 tháng; N = ngày báo = R − 3 ngày.
//   Từ N đến trước R: thông báo đổi nội dung mỗi ngày. Đến R chưa chọn → tự gia hạn 6 tháng.
import '../core/util.dart';
import 'fees.dart';
import 'store.dart';

const renewMonths = 6, renewNoticeDays = 3;

String renewDate(String e) => addMonths(e, -1);
String renewNoticeDate(String e) => dstr(parseD(renewDate(e)).subtract(const Duration(days: renewNoticeDays)));
int renewDaysLeft(Map r) {
  final d = daysBetween(today(), renewDate(r['end']));
  return d < 0 ? 0 : d;
}

J? renewNotif(J t) {
  final id = t['renewal']?['notifId'];
  if (id == null) return null;
  return L('tnotifs').cast<J?>().firstWhere((n) => n!['id'] == id, orElse: () => null);
}

String renewContent(J t) {
  final r = t['renewal'];
  if (r == null) return '';
  return switch (r['status']) {
    'pending' => 'Hợp đồng của bạn sẽ hết hạn ngày ${fmtDate(r['end'])}. Hợp đồng của bạn sẽ tự động được gia hạn trong ${renewDaysLeft(r)} ngày tới.',
    'renewed' => 'Bạn đã chủ động gia hạn hợp đồng thêm $renewMonths tháng, đến ngày ${fmtDate(r['newEnd'])}.',
    'auto' => 'Hợp đồng của bạn đã tự động được gia hạn thêm $renewMonths tháng, đến ngày ${fmtDate(r['newEnd'])}.',
    'declined' => 'Bạn đã từ chối gia hạn. Hợp đồng kết thúc và bạn sẽ trả phòng ngày ${fmtDate(r['end'])}.',
    'owner' => 'Chủ nhà đã điều chỉnh hợp đồng của bạn, hạn mới: ${fmtDate(contractEnd(t))}.',
    _ => '',
  };
}

void renewSync(J t) {
  final n = renewNotif(t);
  if (n != null) n['content'] = renewContent(t);
}

List<(String, String)> renewalCosts(J t) {
  final rows = <(String, String)>[('Tiền thuê', '${money(t['price'])}/tháng')];
  for (final l in feeLines((t['fees'] as Map?) ?? legacyFees(t))) {
    rows.add((l.$1 == 'Điện' ? 'Tiền điện' : l.$1 == 'Nước' ? 'Tiền nước' : l.$1, l.$2));
  }
  if (toNum(t['deposit']) > 0) rows.add(('Tiền cọc (giữ nguyên)', money(t['deposit'])));
  return rows;
}

/// Chạy hằng ngày (cùng nhịp với tick).
bool renewTick() {
  var ch = false;
  final t0 = today();
  for (final t in activeTenants()) {
    final e = contractEnd(t);
    final r = t['renewal'] as Map?;
    if (r != null && r['status'] == 'pending' && r['end'] != e) {
      r['status'] = 'owner';
      r['decidedAt'] = nowStr();
      renewSync(t);
      ch = true;
      continue;
    }
    if (r != null && r['status'] == 'pending' && !sLt(t0, renewDate(r['end']))) {
      renewApply(t, 'auto');
      ch = true;
      continue;
    }
    if ((r == null || r['end'] != e) && !sLt(t0, renewNoticeDate(e)) && sLt(t0, renewDate(e))) {
      t['renewal'] = {'end': e, 'status': 'pending', 'noticeAt': nowStr(), 'notifId': null};
      tnotify(t['id'], 'renew', 'Hợp đồng sắp hết hạn', '', {'kind': 'renew', 'end': e});
      t['renewal']['notifId'] = L('tnotifs').first['id'];
      ch = true;
    }
    if (t['renewal']?['status'] == 'pending') {
      final before = renewNotif(t)?['content'];
      renewSync(t);
      if (renewNotif(t)?['content'] != before) ch = true;
    }
  }
  return ch;
}

void renewApply(J t, String how) {
  final r = t['renewal'] as Map;
  final place = placeLabel(t['roomId'], t['box']);
  if (how == 'declined') {
    r['status'] = 'declined';
    r['decidedAt'] = nowStr();
    t['moveOutDate'] = r['end'];
    sysMsg(t['id'], 'Khách đã từ chối gia hạn hợp đồng. Hợp đồng kết thúc ngày ${fmtDate(r['end'])}, khách sẽ trả phòng ngày ${fmtDate(r['end'])}.');
    notify('tenant', 'Khách từ chối gia hạn', '${t['name']} · $place đã từ chối gia hạn hợp đồng, sẽ trả phòng ngày ${fmtDate(r['end'])}.', {'kind': 'tenant', 'id': t['id']}, t['propId'], t['id']);
  } else {
    extendContract(t, renewMonths);
    r['status'] = how;
    r['decidedAt'] = nowStr();
    r['newEnd'] = contractEnd(t);
    t['moveOutDate'] = null;
    if (how == 'renewed') {
      sysMsg(t['id'], 'Khách đã chủ động gia hạn hợp đồng thêm $renewMonths tháng, đến ngày ${fmtDate(r['newEnd'])}.');
      notify('tenant', 'Khách chủ động gia hạn', '${t['name']} · $place đã chủ động gia hạn hợp đồng thêm $renewMonths tháng (đến ${fmtDate(r['newEnd'])}).', {'kind': 'tenant', 'id': t['id']}, t['propId'], t['id']);
    } else {
      sysMsg(t['id'], 'Hợp đồng đã tự động được gia hạn thêm $renewMonths tháng, đến ngày ${fmtDate(r['newEnd'])}.');
      tnotify(t['id'], 'renew', 'Hợp đồng đã tự động gia hạn', 'Hợp đồng của bạn đã tự động được gia hạn thêm $renewMonths tháng, đến ngày ${fmtDate(r['newEnd'])}.', {'kind': 'renew', 'end': r['end'], 'done': true});
      notify('tenant', 'Tự động gia hạn hợp đồng', 'Hợp đồng của ${t['name']} · $place đã tự động gia hạn thêm $renewMonths tháng (đến ${fmtDate(r['newEnd'])}) vì khách không chọn trong 3 ngày.', {'kind': 'tenant', 'id': t['id']}, t['propId'], t['id']);
    }
  }
  renewSync(t);
}

/// Bản mẫu: 1 khách có nhắc gia hạn bắt đầu từ hôm nay để thử ngay.
void seedRenewDemo() {
  if (db['renewDemoSeeded'] == true) return;
  db['renewDemoSeeded'] = true;
  final ts = activeTenants();
  if (ts.isEmpty) return;
  final t = ts.firstWhere((x) => x['phone'] == '0907556812', orElse: () => ts.first);
  final e = addMonths(dstr(DateTime.now().add(const Duration(days: renewNoticeDays))), 1);
  final m = (daysBetween(t['moveIn'], e) / 30.44).round().clamp(1, 1000);
  t['months'] = m;
  t['moveIn'] = addMonths(e, -m);
  t['endDate'] = null;
  t['renewal'] = null;
}
