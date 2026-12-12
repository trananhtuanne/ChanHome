// Biểu đồ cột nhóm + đường – chuyển từ barChart() trong 04_ui.js.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/util.dart';
import 'widgets.dart';

class ChartGroup {
  ChartGroup(this.label, {this.sub, this.long});
  final String label;
  final String? sub, long;
}

class ChartSeries {
  ChartSeries(this.name, this.color, this.values, {this.negColor});
  final String name;
  final Color color;
  final Color? negColor;
  final List<num> values;
}

double niceMax(double v) {
  if (v <= 0) return 1;
  final e = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
  final n = v / e;
  return (n <= 1 ? 1 : n <= 2 ? 2 : n <= 2.5 ? 2.5 : n <= 5 ? 5 : 10) * e;
}

class BarChart extends StatelessWidget {
  const BarChart({super.key, required this.groups, required this.series, this.line, this.height = 190, this.max, this.fmt, this.onTap, this.hint = true});
  final List<ChartGroup> groups;
  final List<ChartSeries> series;
  final ChartSeries? line;
  final double height;
  final double? max;
  final String Function(num)? fmt;
  final void Function(int i)? onTap;
  final bool hint;

  @override
  Widget build(BuildContext context) {
    final n = groups.length;
    final gw = (282 / math.max(1, n)).clamp(24.0, 64.0);
    final w = math.max(330.0, 40 + n * gw + 8);
    final leg = [...series, ?line];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (leg.length > 1) Legend([for (final s in leg) (s.name, s.color)]),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: GestureDetector(
          onTapUp: onTap == null
              ? null
              : (d) {
                  final i = ((d.localPosition.dx - 40) / gw).floor();
                  if (i >= 0 && i < n) onTap!(i);
                },
          child: CustomPaint(size: Size(w, height), painter: _BarPainter(this, gw)),
        ),
      ),
      if (hint && onTap != null)
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Row(children: [
            Icon(Icons.info_outline, size: 13, color: C.ink3),
            SizedBox(width: 4),
            Text('Chạm vào cột để xem báo cáo chi tiết', style: TextStyle(fontSize: 11.5, color: C.ink3)),
          ]),
        ),
    ]);
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.o, this.gw);
  final BarChart o;
  final double gw;

  void _t(Canvas c, String s, double x, double y, {TextAlign a = TextAlign.center, Color col = C.ink3}) {
    final tp = TextPainter(text: TextSpan(text: s, style: TextStyle(fontSize: 10, color: col)), textDirection: TextDirection.ltr)..layout();
    final dx = a == TextAlign.center ? x - tp.width / 2 : (a == TextAlign.right ? x - tp.width : x);
    tp.paint(c, Offset(dx, y - tp.height + 2));
  }

  @override
  void paint(Canvas c, Size size) {
    final h = o.height, padL = 40.0, padT = 12.0;
    final padB = o.groups.any((g) => g.sub != null) ? 34.0 : 22.0;
    final all = [for (final s in o.series) ...s.values, ...?o.line?.values].map((e) => e.toDouble()).toList();
    final rawMax = math.max(all.fold<double>(0, math.max), 0.0);
    final rawMin = math.min(0.0, all.fold<double>(0, math.min));
    final step = o.max != null ? o.max! / 4 : niceMax((rawMax - rawMin) / 4 == 0 ? 1 : (rawMax - rawMin) / 4);
    final vmax = o.max ?? math.max(step, (rawMax / step).ceil() * step);
    final vmin = (rawMin / step).floor() * step;
    final range = (vmax - vmin) == 0 ? 1 : vmax - vmin;
    final nT = (range / step).round();
    double y(double v) => padT + (h - padT - padB) * (1 - (v - vmin) / range);
    final fmt = o.fmt ?? moneyShort;
    for (var i = 0; i <= nT; i++) {
      final v = vmin + step * i, yy = y(v);
      c.drawLine(Offset(padL, yy), Offset(size.width - 4, yy), Paint()..color = v.abs() < 1e-9 ? const Color(0xFFC9CFC7) : const Color(0xFFECEEE9));
      _t(c, fmt(v.round()), padL - 6, yy + 4, a: TextAlign.right);
    }
    final bw = ((gw - 8) / math.max(1, o.series.length)).clamp(5.0, 20.0);
    for (var gi = 0; gi < o.groups.length; gi++) {
      final x0 = padL + gi * gw;
      var bx = x0 + (gw - o.series.length * bw) / 2;
      for (final s in o.series) {
        final v = s.values[gi].toDouble();
        final y1 = y(math.max(0, v)), y2 = y(math.min(0, v));
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(bx, y1, bw - 1.5, math.max(1, y2 - y1)), const Radius.circular(2)), Paint()..color = v < 0 && s.negColor != null ? s.negColor! : s.color);
        bx += bw;
      }
      final g = o.groups[gi];
      _t(c, g.label, x0 + gw / 2, h - padB + 13, col: C.ink2);
      if (g.sub != null) _t(c, g.sub!, x0 + gw / 2, h - padB + 25);
    }
    final ln = o.line;
    if (ln != null) {
      final pts = [for (var i = 0; i < ln.values.length; i++) Offset(padL + i * gw + gw / 2, y(ln.values[i].toDouble()))];
      final path = Path();
      for (var i = 0; i < pts.length; i++) {
        i == 0 ? path.moveTo(pts[i].dx, pts[i].dy) : path.lineTo(pts[i].dx, pts[i].dy);
      }
      c.drawPath(path, Paint()
        ..color = ln.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
      for (final p in pts) {
        c.drawCircle(p, 3, Paint()..color = Colors.white);
        c.drawCircle(p, 3, Paint()
          ..color = ln.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
