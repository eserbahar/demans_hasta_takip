import 'package:flutter/material.dart';

import '../config/activity_categories.dart';
import '../models/overview.dart';
import 'trend_chart.dart';

const _diastolicColor = Color(0xFF3E7CB1);

/// One chart of the overview with its texts, shown on screen and in the PDF.
class OverviewSection {
  final String? title;
  final String headline;
  final String detail;
  final Color color;
  final Color? secondColor;
  final bool isLine;
  final double? top;
  final double minSpan;
  final List<TrendMark> marks;

  /// Date and value of a mark.
  final (String, String) Function(int index) describe;

  const OverviewSection({
    required this.headline,
    required this.detail,
    required this.color,
    required this.marks,
    required this.describe,
    this.title,
    this.secondColor,
    this.isLine = false,
    this.top,
    this.minSpan = 1,
  });
}

/// The charts of a category; empty when nothing was logged.
List<OverviewSection> overviewSections(Overview overview, ActivityCategoryDescriptor descriptor) {
  if (overview.trends[descriptor.id]!.isEmpty) return const [];
  return descriptor.id == ActivityCategoryId.vitals
      ? _vitalSections(overview, descriptor.color)
      : [_dailySection(overview, descriptor)];
}

OverviewSection _dailySection(Overview overview, ActivityCategoryDescriptor descriptor) {
  final trend = overview.trends[descriptor.id]!;
  final isPortion = descriptor.id == ActivityCategoryId.nutrition;
  final (unit, noAmount) = switch (descriptor.id) {
    ActivityCategoryId.medication => ('doz', ''),
    ActivityCategoryId.fluid || ActivityCategoryId.urine => ('ml', ''),
    ActivityCategoryId.bowel => ('kez', ''),
    ActivityCategoryId.nutrition => ('', 'porsiyon girilmemiş'),
    _ => ('dk', 'süre girilmemiş'),
  };
  String amount(double value, {int decimals = 0}) => isPortion
      ? 'porsiyon %${formatNumber(value)}'
      : '${formatNumber(value, decimals: decimals)} $unit';

  final totals = [for (final day in trend.days) ?day.total];
  final portions = [for (final day in trend.days) ?day.average];
  final lastDay = overview.dayAt(trend.days.lastIndexWhere((day) => day.entries > 0));
  final headline = totals.isEmpty
      ? '${noAmount[0].toUpperCase()}${noAmount.substring(1)}'
      : switch (descriptor.id) {
          ActivityCategoryId.nutrition =>
            'Ortalama ${amount(portions.reduce((a, b) => a + b) / portions.length)}',
          ActivityCategoryId.medication ||
          ActivityCategoryId.fluid ||
          ActivityCategoryId.urine =>
            'Günde ortalama ${amount(trend.dailyAverage!, decimals: unit == 'doz' ? 1 : 0)}',
          ActivityCategoryId.bowel =>
            'Toplam ${amount(totals.reduce((a, b) => a + b))}, son: ${shortDate(lastDay)}',
          _ => 'Toplam ${amount(totals.reduce((a, b) => a + b))}',
        };
  final rating = trend.averageRating;
  final logged = [
    for (final (index, day) in trend.days.indexed)
      if (day.entries > 0) (index, isPortion ? day.average : day.total),
  ];
  return OverviewSection(
    headline: headline,
    detail: [
      '${overview.length} günün ${trend.daysWithEntries} gününde kayıt var',
      if (rating != null) '${formatNumber(rating, decimals: 1)} yıldız',
    ].join(' · '),
    color: descriptor.color,
    top: isPortion ? 100 : null,
    marks: [for (final (index, value) in logged) TrendMark(index + 0.5, value)],
    describe: (i) {
      final (index, value) = logged[i];
      return (shortDate(overview.dayAt(index)), value == null ? noAmount : amount(value));
    },
  );
}

List<OverviewSection> _vitalSections(Overview overview, Color color) {
  OverviewSection section(
    List<VitalPoint> points, {
    required String title,
    required String headline,
    required double minSpan,
    required String Function(VitalPoint point) format,
    Color? secondColor,
  }) {
    final startUtc = DateTime.utc(overview.start.year, overview.start.month, overview.start.day);
    String two(int value) => value.toString().padLeft(2, '0');
    return OverviewSection(
      title: title,
      headline: headline,
      detail: '${points.length} ölçüm',
      color: color,
      secondColor: secondColor,
      isLine: true,
      minSpan: minSpan,
      marks: [
        for (final point in points)
          TrendMark(
            DateTime.utc(point.time.year, point.time.month, point.time.day, point.time.hour,
                        point.time.minute)
                    .difference(startUtc)
                    .inMinutes /
                Duration.minutesPerDay,
            point.value,
            point.second,
          ),
      ],
      describe: (i) {
        final time = points[i].time;
        return ('${shortDate(time)} ${two(time.hour)}:${two(time.minute)}', format(points[i]));
      },
    );
  }

  String average(Iterable<double> values) =>
      formatNumber(values.reduce((a, b) => a + b) / values.length);
  String range(List<VitalPoint> points, {int decimals = 0}) {
    final values = [for (final point in points) point.value]..sort();
    return '${formatNumber(values.first, decimals: decimals)}–'
        '${formatNumber(values.last, decimals: decimals)}';
  }

  final pressure = overview.bloodPressure;
  final pulse = overview.pulse;
  final temperature = overview.temperature;
  return [
    if (pressure.isNotEmpty)
      section(
        pressure,
        title: 'Tansiyon (mmHg)',
        headline: 'Ortalama ${average(pressure.map((p) => p.value))}/'
            '${average(pressure.map((p) => p.second!))}',
        minSpan: 60,
        secondColor: _diastolicColor,
        format: (point) => '${formatNumber(point.value)}/${formatNumber(point.second!)}',
      ),
    if (pulse.isNotEmpty)
      section(
        pulse,
        title: 'Nabız (dakikada)',
        headline: 'Ortalama ${average(pulse.map((p) => p.value))}, aralık ${range(pulse)}',
        minSpan: 30,
        format: (point) => formatNumber(point.value),
      ),
    if (temperature.isNotEmpty)
      section(
        temperature,
        title: 'Ateş (°C)',
        headline: 'Aralık ${range(temperature, decimals: 1)}',
        minSpan: 3,
        format: (point) => '${formatNumber(point.value, decimals: 1)}°C',
      ),
  ];
}
