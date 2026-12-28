import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:universal_html/html.dart' as html;

class ReportExportService {
  Future<void> exportPdf({
    required String reportTitle,
    required String startLabel,
    required String endLabel,
    required Map<String, dynamic> summary,
    required List<String> tableHeaders,
    required List<List<String>> tableRows,
  }) async {
    final document = pw.Document();
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Text(
            'Smart Wedding Hall',
            style: pw.TextStyle(
              fontSize: 12,
              color: PdfColors.deepPurple,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            reportTitle,
            style: pw.TextStyle(
              fontSize: 22,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.black,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            'Date range: $startLabel - $endLabel',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.Text(
            'Generated: ${DateTime.now().toLocal()}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.SizedBox(height: 18),
          pw.Text(
            'Summary',
            style: pw.TextStyle(
              fontSize: 15,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.deepPurple,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Wrap(
            spacing: 8,
            runSpacing: 8,
            children: summary.entries
                .map(
                  (entry) => pw.Container(
                    width: 150,
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey300),
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          entry.key,
                          style: const pw.TextStyle(
                            fontSize: 8,
                            color: PdfColors.grey700,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          '${entry.value}',
                          style: pw.TextStyle(
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
          pw.SizedBox(height: 16),
          pw.Text(
            'Report Records',
            style: pw.TextStyle(
              fontSize: 15,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.deepPurple,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headers: tableHeaders,
            data: tableRows,
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
            ),
            headerDecoration:
                const pw.BoxDecoration(color: PdfColors.deepPurple),
            cellStyle: const pw.TextStyle(fontSize: 7),
            cellAlignments: {
              for (var index = 0; index < tableHeaders.length; index++)
                index: pw.Alignment.centerLeft,
            },
            border: pw.TableBorder.all(
              color: PdfColors.grey300,
              width: 0.5,
            ),
          ),
        ],
      ),
    );

    await Printing.sharePdf(
      bytes: await document.save(),
      filename:
          'smart_wedding_hall_report_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }

  Future<void> printPdf({
    required String reportTitle,
    required String startLabel,
    required String endLabel,
    required Map<String, dynamic> summary,
    required List<String> tableHeaders,
    required List<List<String>> tableRows,
  }) async {
    await Printing.layoutPdf(
      name: reportTitle,
      onLayout: (_) async {
        final document = pw.Document();
        document.addPage(
          pw.MultiPage(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(32),
            build: (context) => [
              pw.Text(reportTitle,
                  style: pw.TextStyle(
                    fontSize: 22,
                    fontWeight: pw.FontWeight.bold,
                  )),
              pw.Text('Date range: $startLabel - $endLabel'),
              pw.SizedBox(height: 12),
              pw.Text(
                summary.entries
                    .map((entry) => '${entry.key}: ${entry.value}')
                    .join('  |  '),
              ),
              pw.SizedBox(height: 12),
              pw.TableHelper.fromTextArray(
                headers: tableHeaders,
                data: tableRows,
                headerStyle: pw.TextStyle(
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold,
                ),
                headerDecoration:
                    const pw.BoxDecoration(color: PdfColors.deepPurple),
                cellStyle: const pw.TextStyle(fontSize: 7),
              ),
            ],
          ),
        );
        return document.save();
      },
    );
  }

  void exportCsv({
    required String fileName,
    required List<String> headers,
    required List<List<String>> rows,
  }) {
    String escape(String value) {
      final text = value.replaceAll('"', '""');
      return '"$text"';
    }

    final lines = <String>[
      headers.map(escape).join(','),
      ...rows.map((row) => row.map(escape).join(',')),
    ];
    final blob = html.Blob(
      [lines.join('\n')],
      'text/csv;charset=utf-8',
    );
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..setAttribute('download', fileName)
      ..style.display = 'none';
    html.document.body?.children.add(anchor);
    anchor.click();
    anchor.remove();
    html.Url.revokeObjectUrl(url);
  }
}
