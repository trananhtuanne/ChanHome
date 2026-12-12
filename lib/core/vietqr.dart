// Tạo chuỗi VietQR (chuẩn NAPAS EMVCo) – chuyển từ 01_core.js.
import 'util.dart';

class BankInfo {
  const BankInfo(this.code, this.name, this.bin);
  final String code, name, bin;
}

const banks = <BankInfo>[
  BankInfo('VCB', 'Vietcombank', '970436'),
  BankInfo('TCB', 'Techcombank', '970407'),
  BankInfo('MB', 'MB Bank', '970422'),
  BankInfo('ACB', 'ACB', '970416'),
  BankInfo('BIDV', 'BIDV', '970418'),
  BankInfo('CTG', 'VietinBank', '970415'),
  BankInfo('TPB', 'TPBank', '970423'),
  BankInfo('VPB', 'VPBank', '970432'),
  BankInfo('STB', 'Sacombank', '970403'),
  BankInfo('VBA', 'Agribank', '970405'),
];

BankInfo bankBy(String? code) =>
    banks.firstWhere((b) => b.code == code, orElse: () => banks.first);

String _crc16(String s) {
  var crc = 0xFFFF;
  for (final c in s.codeUnits) {
    crc ^= c << 8;
    for (var j = 0; j < 8; j++) {
      crc = (crc & 0x8000) != 0
          ? ((crc << 1) ^ 0x1021) & 0xFFFF
          : (crc << 1) & 0xFFFF;
    }
  }
  return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
}

String _tlv(String id, String v) => '$id${pad(v.length)}$v';

String vietqrPayload(String bankCode, String acc, num amount, String content) {
  final bin = bankBy(bankCode).bin;
  final mai = _tlv('00', 'A000000727') +
      _tlv('01', _tlv('00', bin) + _tlv('01', acc)) +
      _tlv('02', 'QRIBFTTA');
  var p = _tlv('00', '01') +
      _tlv('01', amount > 0 ? '12' : '11') +
      _tlv('38', mai) +
      _tlv('53', '704');
  if (amount > 0) p += _tlv('54', amount.round().toString());
  p += _tlv('58', 'VN');
  if (content.isNotEmpty) {
    var c = unaccent(content).replaceAll(RegExp(r'[^A-Za-z0-9 ]'), '');
    if (c.length > 50) c = c.substring(0, 50);
    p += _tlv('62', _tlv('08', c));
  }
  p += '6304';
  return p + _crc16(p);
}
