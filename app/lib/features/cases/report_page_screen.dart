import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:wirebrake_engine/wirebrake_engine.dart';

import '../../core/services/outside.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/private_view.dart';
import 'case_book.dart';

/// Facts to copy into a bank, FTC, or FBI form. Made on the phone.
class ReportPageScreen extends ConsumerStatefulWidget {
  const ReportPageScreen({super.key});

  @override
  ConsumerState<ReportPageScreen> createState() => _ReportPageScreenState();
}

class _ReportPageScreenState extends ConsumerState<ReportPageScreen> {
  bool _notes = false;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final c =
        ref.watch(caseBookProvider).current ??
        ref.read(caseBookProvider.notifier).current;
    final outside = ref.watch(outsideProvider);
    final text = reportPage(c, notes: _notes);
    return PrivateView(
      child: Scaffold(
        appBar: AppBar(title: const Text('Facts for a report form')),
        body: ListView(
          cacheExtent: 10000,
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'The FBI form is meant for a computer. Print this page, or send '
              'it to yourself, and copy from it.',
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'What helps most: each payment, and how the other side reached '
              'you. A long story isn’t needed.',
              style: textTheme.bodyLarge,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Add my notes'),
              value: _notes,
              onChanged: (v) => setState(() => _notes = v),
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(WbRadius.sm),
                border: Border.all(color: WireBrakeColors.steel),
              ),
              child: SelectableText(text, style: textTheme.bodyLarge),
            ),
            const SizedBox(height: 14),
            BigButton(
              label: 'Print or save as PDF',
              icon: Icons.print_outlined,
              onPressed: () => outside.printPdf(
                () => plainPdf('Facts for a report', text),
                'wirebrake-report-facts',
              ),
            ),
            const SizedBox(height: 10),
            BigButton(
              label: 'Copy this',
              icon: Icons.copy_outlined,
              filled: false,
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await outside.copy(text);
                messenger.showSnackBar(
                  const SnackBar(content: Text('Copied.')),
                );
              },
            ),
            const SizedBox(height: 10),
            BigButton(
              label: 'Choose where to send it',
              icon: Icons.share_outlined,
              filled: false,
              onPressed: () => outside.shareText(text),
            ),
            const SizedBox(height: 14),
            Text(
              'It has the names and numbers you typed. Send it only to '
              'yourself, your bank or an official form. WireBrake can’t '
              'delete a copy you sent.',
              style: textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// The built-in PDF letters have no curly quotes or accents outside Latin-1.
String pdfSafe(String text) => text
    .replaceAll(RegExp('[‘’]'), "'")
    .replaceAll(RegExp('[“”]'), '"')
    .replaceAll(RegExp('[–—]'), '-')
    .replaceAll('…', '...')
    .replaceAll(RegExp(r'[^\x0A\x20-\x7E\xA0-\xFF]'), '?');

Future<Uint8List> plainPdf(String title, String text) {
  final doc = pw.Document(title: title);
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.letter,
      build: (_) => [
        for (final line in pdfSafe(text).split('\n'))
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 3),
            child: pw.Text(
              line.isEmpty ? ' ' : line,
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: line.isNotEmpty && line == line.toUpperCase()
                    ? pw.FontWeight.bold
                    : pw.FontWeight.normal,
              ),
            ),
          ),
      ],
    ),
  );
  return doc.save();
}
