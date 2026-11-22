// lib/services/attendance_pdf_service.dart
//
// 📄 ڕاپۆرتی مانگانەی غیابات و مووچەی کرێکاران بە PDF.
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'attendance_service.dart';

class AttendancePdfService {
  AttendancePdfService._();

  static const _green = PdfColor.fromInt(0xFF0F9D7A);

  static Future<void> share({
    required DateTime month,
    required List<AttReportRow> rows,
    required String Function(String) teamName,
    required String Function(String) shiftName,
    required String title,
  }) async {
    final font = await PdfGoogleFonts.notoNaskhArabicRegular();
    final bold = await PdfGoogleFonts.notoNaskhArabicBold();
    final ym = '${month.year}-${month.month.toString().padLeft(2, '0')}';
    String m(num v) => AttendanceService.money(v);
    num sum(num Function(AttReportRow) f) => rows.fold<num>(0, (a, r) => a + f(r));

    final headers = ['#', 'ناو', 'تیم', 'شەفت', 'مووچە', 'ئامادە', 'غیاب', 'لێبڕینی غیاب', 'لێبڕین', 'ئیزافی', 'کۆتایی'];
    final data = [
      for (var i = 0; i < rows.length; i++)
        [
          '${i + 1}',
          rows[i].name,
          teamName(rows[i].team),
          shiftName(rows[i].shift),
          m(rows[i].salary),
          '${rows[i].daysPresent}',
          '${rows[i].daysAbsent}',
          m(rows[i].absenceDeduction),
          m(rows[i].deductions),
          m(rows[i].overtime),
          m(rows[i].net),
        ],
      [
        '',
        'کۆ',
        '',
        '',
        m(sum((r) => r.salary)),
        '',
        '',
        m(sum((r) => r.absenceDeduction)),
        m(sum((r) => r.deductions)),
        m(sum((r) => r.overtime)),
        m(sum((r) => r.net)),
      ],
    ];

    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      textDirection: pw.TextDirection.rtl,
      theme: pw.ThemeData.withFont(base: font, bold: bold),
      margin: const pw.EdgeInsets.all(24),
      header: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text('بەڕێوەبەرایەتی خۆڵ و خاشاکی کەلار',
            style: pw.TextStyle(font: bold, fontSize: 16, color: _green)),
        pw.Text('ڕاپۆرتی غیابات و مووچەی مانگی $ym — $title', style: pw.TextStyle(font: bold, fontSize: 13)),
        pw.Text('مووچەی ڕۆژێک = مووچەی مانگانە ÷ ٣٠', style: const pw.TextStyle(fontSize: 9)),
        pw.SizedBox(height: 8),
      ]),
      footer: (c) => pw.Align(
        alignment: pw.Alignment.centerLeft,
        child: pw.Text('${c.pageNumber} / ${c.pagesCount}', style: const pw.TextStyle(fontSize: 9)),
      ),
      build: (_) => [
        pw.TableHelper.fromTextArray(
          headers: headers.reversed.toList(),
          data: [for (final r in data) r.reversed.toList()],
          headerStyle: pw.TextStyle(font: bold, fontSize: 9, color: PdfColors.white),
          headerDecoration: const pw.BoxDecoration(color: _green),
          cellStyle: const pw.TextStyle(fontSize: 9),
          cellAlignment: pw.Alignment.center,
          oddRowDecoration: const pw.BoxDecoration(color: PdfColors.grey100),
        ),
      ],
    ));

    await Printing.sharePdf(bytes: await doc.save(), filename: 'attendance_$ym.pdf');
  }
}
