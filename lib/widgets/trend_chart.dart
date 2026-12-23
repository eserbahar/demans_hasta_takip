import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../config/app_colors.dart';
import '../models/overview.dart';
import 'overview_sections.dart';

const _shortMonths = [
  'Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara',
];

String shortDate(DateTime date) => '${date.day} ${_shortMonths[date.month - 1]}';

/// One mark of a chart. [x] runs from 0 (start of the first day) to the number
/// of days. A null [value] marks a day with entries but without an amount.
class TrendMark {
  final double x;
  final double? value;
  final double? second;

  const TrendMark(this.x, this.value, [this.second]);
}

/// Daily bars, or measurements joined by a line. Tapping or dragging selects
/// the nearest mark.
class TrendChart extends StatelessWidget {
  final DateTime start;
  final int days;
  final OverviewSection section;
  final int? selected;
  final ValueChanged<int> onSelect;

  const TrendChart({
    super.key,
    required this.start,
    required this.days,
    required this.section,
    required this.onSelect,
    this.selected,
  });

  static const _left = 40.0;
  static const _right = 8.0;

  void _selectAt(double dx, double width) {
    final x = (dx - _left) / (width - _left - _right) * days;
    var nearest = 0;
    for (var i = 1; i < section.marks.length; i++) {
      if ((section.marks[i].x - x).abs() < (section.marks[nearest].x - x).abs()) nearest = i;
    }
    onSelect(nearest);
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    return Semantics(
      label: '${section.title ?? ''} ${section.headline}. ${section.detail}',
      child: LayoutBuilder(
        builder: (context, constraints) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => _selectAt(details.localPosition.dx, constraints.maxWidth),
          onHorizontalDragUpdate: (details) =>
              _selectAt(details.localPosition.dx, constraints.maxWidth),
          child: CustomPaint(
            size: Size(constraints.maxWidth, section.isLine ? 130 : 110),
            painter: _TrendPainter(
              start: start,
              days: days,
              section: section,
              selected: selected,
              textStyle: DefaultTextStyle.of(context).style.copyWith(
                    fontSize: scaler.scale(11),
                    color: AppColors.bodyText,
                    fontWeight: FontWeight.normal,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The same chart as a PNG for the PDF. On white, because PDF viewers darken
/// the half-transparent edges of an image without a background.
Future<Uint8List> renderTrendChart({
  required Overview overview,
  required OverviewSection section,
  required Size size,
  required TextStyle textStyle,
}) async {
  const pixelRatio = 3.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..scale(pixelRatio)
    ..drawColor(Colors.white, BlendMode.src);
  _TrendPainter(
    start: overview.start,
    days: overview.length,
    section: section,
    textStyle: textStyle,
  ).paint(canvas, size);
  final image = await recorder
      .endRecording()
      .toImage((size.width * pixelRatio).round(), (size.height * pixelRatio).round());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// A round step (1, 2, 5, 10, ...) of at least [rough].
double _niceStep(double rough) {
  final magnitude = math.pow(10, (math.log(rough) / math.ln10).floor()).toDouble();
  for (final factor in [1, 2, 5]) {
    if (factor * magnitude >= rough * 0.999) return factor * magnitude;
  }
  return 10 * magnitude;
}

class _TrendPainter extends CustomPainter {
  final DateTime start;
  final int days;
  final OverviewSection section;
  final int? selected;
  final TextStyle textStyle;

  _TrendPainter({
    required this.start,
    required this.days,
    required this.section,
    required this.textStyle,
    this.selected,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const left = TrendChart._left;
    final bottom = size.height - textStyle.fontSize! * 1.7;
    const topEdge = 8.0;
    final plotWidth = size.width - left - TrendChart._right;
    final slot = plotWidth / days;

    final values = [
      for (final mark in section.marks) ...[?mark.value, ?mark.second],
    ];
    double low = 0;
    double high;
    double step;
    if (section.isLine) {
      low = values.reduce(math.min);
      high = values.reduce(math.max);
      final missing = section.minSpan - (high - low);
      if (missing > 0) {
        low -= missing / 2;
        high += missing / 2;
      }
      step = _niceStep((high - low) / 3);
      low = (low / step).floor() * step;
      high = (high / step).ceil() * step;
    } else {
      final largest = values.isEmpty ? 1.0 : math.max(1.0, values.reduce(math.max));
      high = section.top ?? largest;
      step = math.max(1, _niceStep(high / 2));
      high = (high / step).ceil() * step;
    }
    double yOf(double value) => bottom - (value - low) / (high - low) * (bottom - topEdge);
    double xOf(double x) => left + x * slot;

    final grid = Paint()
      ..color = AppColors.cardBorder
      ..strokeWidth = 1;
    for (var i = 0; low + i * step <= high + step / 100; i++) {
      final value = low + i * step;
      final y = yOf(value);
      canvas.drawLine(Offset(left, y), Offset(size.width - TrendChart._right, y), grid);
      final label = _text(formatNumber(value, decimals: step < 1 ? 1 : 0));
      label.paint(canvas, Offset(left - 6 - label.width, y - label.height / 2));
    }

    for (final day in {0, days ~/ 2, days - 1}) {
      final date = DateTime(start.year, start.month, start.day + day);
      final label = _text(shortDate(date));
      final x = (xOf(day + 0.5) - label.width / 2).clamp(left, size.width - label.width);
      label.paint(canvas, Offset(x.toDouble(), size.height - label.height));
    }

    section.isLine ? _paintLine(canvas, xOf, yOf, topEdge, bottom) : _paintBars(canvas, slot, yOf, bottom);
  }

  void _paintBars(Canvas canvas, double slot, double Function(double) yOf, double bottom) {
    final width = math.min(24.0, slot > 6 ? slot - math.max(2, slot * 0.3) : slot - 1);
    for (final (i, mark) in section.marks.indexed) {
      final center = TrendChart._left + mark.x * slot;
      final faded = selected != null && selected != i;
      final value = mark.value;
      final paint = Paint()
        ..color = value == null
            ? AppColors.mutedText.withValues(alpha: faded ? 0.4 : 1)
            : section.color.withValues(alpha: faded ? 0.4 : 1);
      final top = value == null || value == 0 ? bottom - 3 : math.min(yOf(value), bottom - 3);
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          center - width / 2,
          top,
          center + width / 2,
          bottom,
          topLeft: Radius.circular(math.min(4, width / 2)),
          topRight: Radius.circular(math.min(4, width / 2)),
        ),
        paint,
      );
    }
  }

  void _paintLine(
    Canvas canvas,
    double Function(double) xOf,
    double Function(double) yOf,
    double top,
    double bottom,
  ) {
    if (selected case final index?) {
      final x = xOf(section.marks[index].x);
      canvas.drawLine(
        Offset(x, top),
        Offset(x, bottom),
        Paint()
          ..color = AppColors.mutedText
          ..strokeWidth = 1,
      );
    }
    final radius = section.marks.length > 40 ? 2.5 : 4.0;
    void series(Color color, double? Function(TrendMark) valueOf) {
      final points = [
        for (final mark in section.marks)
          if (valueOf(mark) case final value?) Offset(xOf(mark.x), yOf(value)),
      ];
      final path = Path()..addPolygon(points, false);
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 2,
      );
      for (final (i, point) in points.indexed) {
        final r = i == selected ? radius + 2 : radius;
        canvas.drawCircle(point, r + 1.5, Paint()..color = Colors.white);
        canvas.drawCircle(point, r, Paint()..color = color);
      }
    }

    series(section.color, (mark) => mark.value);
    if (section.secondColor case final color?) series(color, (mark) => mark.second);
  }

  TextPainter _text(String text) => TextPainter(
        text: TextSpan(text: text, style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();

  @override
  bool shouldRepaint(_TrendPainter oldDelegate) =>
      oldDelegate.section != section ||
      oldDelegate.selected != selected ||
      oldDelegate.textStyle != textStyle;
}
