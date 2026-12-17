import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Facts for an incident report, gathered on-device only. Nothing here
/// is uploaded; the PDF is generated locally and shared or printed only
/// when the user taps share/print.
class IncidentReportData {
  const IncidentReportData({
    required this.railLabel,
    required this.paidAt,
    this.amount = '',
    this.payee = '',
    this.transactionIds = '',
    this.callReferenceNumbers = '',
    this.timeline = '',
  });

  final String railLabel;
  final DateTime? paidAt;
  final String amount;
  final String payee;
  final String transactionIds;
  final String callReferenceNumbers;
  final String timeline;
}

Future<Uint8List> buildIncidentReportPdf(IncidentReportData data) async {
  final doc = pw.Document(
    title: 'WireBrake incident report',
    author: 'WireBrake (generated on-device)',
  );

  pw.Widget field(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 10),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 2),
        pw.Text(
          value.trim().isEmpty ? '(not filled in)' : value.trim(),
          style: const pw.TextStyle(fontSize: 12),
        ),
      ],
    ),
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.letter,
      build: (context) => [
        pw.Text(
          'WireBrake incident report',
          style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          'Generated on the phone on '
          '${DateTime.now().toIso8601String().substring(0, 16)}. '
          'Share this with your bank, the gift card company, police, '
          'or a trusted family member.',
          style: const pw.TextStyle(fontSize: 11),
        ),
        pw.SizedBox(height: 16),
        field('How the money was paid', data.railLabel),
        field(
          'When the payment was made',
          data.paidAt?.toIso8601String().substring(0, 16) ?? '',
        ),
        field('Amount', data.amount),
        field('Payee / who received it', data.payee),
        field('Transaction IDs', data.transactionIds),
        field('Call reference numbers', data.callReferenceNumbers),
        field('Timeline of what happened', data.timeline),
        pw.SizedBox(height: 12),
        pw.Text(
          'Report fraud: reportfraud.ftc.gov and ic3.gov. '
          'National Elder Fraud Hotline: 1-833-372-8311. '
          'AARP Fraud Watch Network: 1-877-908-3360. '
          'Beware recovery scams: nobody legitimate charges a fee to '
          'get your money back.',
          style: const pw.TextStyle(fontSize: 11),
        ),
      ],
    ),
  );
  return doc.save();
}
