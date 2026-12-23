import 'package:flutter/material.dart' show Color, Size, TextStyle, FontWeight;
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../config/activity_categories.dart';
import '../config/app_colors.dart';
import '../config/birth_date.dart';
import '../models/medication.dart';
import '../models/overview.dart';
import '../models/patient.dart';
import '../widgets/overview_sections.dart';
import '../widgets/trend_chart.dart';

const _border = PdfColor.fromInt(0xFFD9D2C3);
const _header = PdfColor.fromInt(0xFFF6F2EA);

/// The overview as an A4 document for the doctor: patient, current medicines,
/// the charts of the screen and a table with the value of every day.
Future<Uint8List> buildOverviewPdf({
  required RemotePatient patient,
  required Overview overview,
  required List<Medication> medications,
  required DateTime createdAt,
  required TextStyle textStyle,
}) async {
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf'));

  final charts = <pw.Widget>[];
  for (final descriptor in activityCategories) {
    for (final section in overviewSections(overview, descriptor)) {
      final size = Size(340, section.isLine ? 130 : 110);
      final png = await renderTrendChart(
        overview: overview,
        section: section,
        size: size,
        textStyle: textStyle.copyWith(
          fontSize: 12,
          color: AppColors.bodyText,
          fontWeight: FontWeight.normal,
        ),
      );
      charts.add(_chart(section, section.title ?? descriptor.label, png));
    }
  }
  final missing = [
    for (final descriptor in activityCategories)
      if (overview.trends[descriptor.id]!.isEmpty) descriptor.label,
  ];

  final lastDay = overview.dayAt(overview.length - 1);
  final document = pw.Document(title: 'Bakım Özeti', creator: 'Demans Takip');
  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(36),
      theme: pw.ThemeData.withFont(base: regular, bold: bold)
          .copyWith(defaultTextStyle: pw.TextStyle(font: regular, fontBold: bold, fontSize: 10)),
      maxPages: 40,
      footer: (context) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 8),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Bakım verenlerin girdiği kayıtlardan oluşturuldu; tıbbi değerlendirme değildir.',
              style: const pw.TextStyle(fontSize: 8),
            ),
            pw.Text(
              '${patient.fullName} · ${context.pageNumber}/${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8),
            ),
          ],
        ),
      ),
      build: (context) => [
        pw.Text('Bakım Özeti', style: _bold(20)),
        pw.SizedBox(height: 4),
        pw.Text(
          '${formatBirthDate(overview.start)} – ${formatBirthDate(lastDay)} '
          '(${overview.length} gün) · Oluşturulma: ${formatBirthDate(createdAt)}',
        ),
        pw.SizedBox(height: 12),
        ..._patientLines(patient, createdAt),
        pw.SizedBox(height: 14),
        pw.Text('Güncel ilaçlar', style: _bold(13)),
        pw.SizedBox(height: 6),
        if (medications.isEmpty)
          pw.Text('Tanımlı ilaç yok.')
        else
          _table(['İlaç', 'Doz', 'Saat', 'Aç/tok'], _medicationRows(medications)),
        pw.SizedBox(height: 14),
        pw.Text('Genel bakış', style: _bold(13)),
        pw.SizedBox(height: 2),
        pw.Text(
          'Kayıt girilmeyen günler boş görünür ve ortalamaya katılmaz. Raporun son günü henüz '
          'bitmediği için günlük ortalamaya dahil değildir.',
          style: const pw.TextStyle(fontSize: 8),
        ),
        pw.SizedBox(height: 8),
        for (var i = 0; i < charts.length; i += 2)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 12),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(child: charts[i]),
                pw.SizedBox(width: 16),
                pw.Expanded(child: i + 1 < charts.length ? charts[i + 1] : pw.SizedBox()),
              ],
            ),
          ),
        if (missing.isNotEmpty) pw.Text('Bu dönemde kayıt yok: ${missing.join(', ')}'),
        pw.SizedBox(height: 14),
        pw.Text('Günlük değerler', style: _bold(13)),
        pw.SizedBox(height: 6),
        _table(
          const [
            'Tarih', 'İlaç\n(doz)', 'Tansiyon', 'Nabız', 'Ateş\n(°C)', 'Porsiyon\n(%)',
            'Sıvı\n(ml)', 'İdrar\n(kez)', 'Dışkı\n(kez)', 'Aktivite\n(dk)',
          ],
          _dayRows(overview),
          fontSize: 8,
        ),
      ],
    ),
  );
  return document.save();
}

pw.TextStyle _bold(double size) => pw.TextStyle(fontSize: size, fontWeight: pw.FontWeight.bold);

PdfColor _pdfColor(Color color) => PdfColor.fromInt(color.toARGB32());

List<pw.Widget> _patientLines(RemotePatient patient, DateTime today) {
  final birthDate = patient.birthDate;
  return [
    pw.Text(patient.fullName, style: _bold(13)),
    pw.SizedBox(height: 4),
    for (final (label, value) in [
      if (birthDate != null)
        ('Doğum tarihi', '${formatBirthDate(birthDate)} (${ageOn(today, birthDate)} yaşında)'),
      if (patient.bloodType case final type?) ('Kan grubu', bloodTypeLabel(type)),
      if (patient.medicalConditions.isNotEmpty)
        ('Rahatsızlıklar', patient.medicalConditions.join(', ')),
      if ((patient.notes ?? '').trim().isNotEmpty) ('Notlar', patient.notes!.trim()),
    ])
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 2),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(width: 90, child: pw.Text(label)),
            pw.Expanded(child: pw.Text(value)),
          ],
        ),
      ),
  ];
}

List<List<String>> _medicationRows(List<Medication> medications) {
  final groups = <String, List<Medication>>{};
  for (final medication in medications) {
    groups
        .putIfAbsent('${medication.groupKey}|${medication.mealTiming}', () => [])
        .add(medication);
  }
  return [
    for (final doses in groups.values)
      [
        doses.first.name,
        doses.first.dosage,
        doses.map((dose) => dose.plannedTime).join(', '),
        doses.first.mealTimingLabel ?? '–',
      ],
  ];
}

pw.Widget _chart(OverviewSection section, String title, Uint8List png) {
  pw.Widget legend(Color color, String label) => pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          pw.Container(
            width: 6,
            height: 6,
            decoration: pw.BoxDecoration(color: _pdfColor(color), shape: pw.BoxShape.circle),
          ),
          pw.SizedBox(width: 4),
          pw.Text(label, style: const pw.TextStyle(fontSize: 8)),
          pw.SizedBox(width: 10),
        ],
      );
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(title, style: _bold(10)),
      pw.Text(section.headline),
      pw.Text(section.detail, style: const pw.TextStyle(fontSize: 8)),
      pw.SizedBox(height: 4),
      pw.Image(pw.MemoryImage(png)),
      if (section.secondColor case final secondColor?)
        pw.Row(children: [legend(section.color, 'Büyük'), legend(secondColor, 'Küçük')]),
    ],
  );
}

/// One row per day with entries, newest first. Several measurements on a day
/// are all listed.
List<List<String>> _dayRows(Overview overview) {
  String measurements(List<VitalPoint> points, DateTime day, String Function(VitalPoint) format) {
    return [
      for (final point in points)
        if (DateTime(point.time.year, point.time.month, point.time.day) == day) format(point),
    ].join(', ');
  }

  final rows = <List<String>>[];
  for (var i = overview.length - 1; i >= 0; i--) {
    if (overview.trends.values.every((trend) => trend.days[i].entries == 0)) continue;
    final day = overview.dayAt(i);
    String total(ActivityCategoryId id) {
      final value = overview.trends[id]!.days[i].total;
      return value == null ? '' : formatNumber(value);
    }

    final portion = overview.trends[ActivityCategoryId.nutrition]!.days[i].average;
    final minutes = [
      for (final id in const [
        ActivityCategoryId.physical,
        ActivityCategoryId.mental,
        ActivityCategoryId.social,
      ])
        ?overview.trends[id]!.days[i].total,
    ];
    rows.add([
      formatBirthDate(day),
      total(ActivityCategoryId.medication),
      measurements(overview.bloodPressure, day,
          (p) => '${formatNumber(p.value)}/${formatNumber(p.second!)}'),
      measurements(overview.pulse, day, (p) => formatNumber(p.value)),
      measurements(overview.temperature, day, (p) => formatNumber(p.value, decimals: 1)),
      portion == null ? '' : formatNumber(portion),
      total(ActivityCategoryId.fluid),
      total(ActivityCategoryId.urine),
      total(ActivityCategoryId.bowel),
      minutes.isEmpty ? '' : formatNumber(minutes.reduce((a, b) => a + b)),
    ]);
  }
  return rows;
}

pw.Widget _table(List<String> headers, List<List<String>> rows, {double fontSize = 10}) {
  return pw.TableHelper.fromTextArray(
    headers: headers,
    data: rows,
    headerStyle: _bold(fontSize),
    cellStyle: pw.TextStyle(fontSize: fontSize),
    headerDecoration: const pw.BoxDecoration(color: _header),
    border: pw.TableBorder.all(color: _border, width: 0.5),
    cellAlignment: pw.Alignment.centerLeft,
    headerAlignment: pw.Alignment.centerLeft,
    cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3),
  );
}
