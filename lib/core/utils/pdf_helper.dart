import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/training_models.dart';

class FicPdfHelper {
  static Future<void> openExternalPdf(String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Downloads either the real Admin-uploaded Cloudinary PDF (if present)
  /// or generates a real A4 study guide PDF file and triggers browser/device download.
  static Future<void> downloadStudyGuidePdf({
    required StudyModule module,
    required String bankName,
  }) async {
    final rawName =
        (module.pdfTitle ?? module.title).replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final fileName =
        rawName.toLowerCase().endsWith('.pdf') ? rawName : '$rawName.pdf';

    if (module.pdfUrl != null && module.pdfUrl!.isNotEmpty) {
      try {
        final res = await http
            .get(Uri.parse(module.pdfUrl!))
            .timeout(const Duration(seconds: 20));
        if (res.statusCode >= 200 &&
            res.statusCode < 300 &&
            res.bodyBytes.isNotEmpty) {
          await Printing.sharePdf(bytes: res.bodyBytes, filename: fileName);
          return;
        }
      } catch (_) {
        await openExternalPdf(module.pdfUrl!);
        return;
      }
    }

    final bytes = await _buildStudyGuideBytes(module: module, bankName: bankName);
    await Printing.sharePdf(bytes: bytes, filename: fileName);
  }

  static Future<Uint8List> _buildStudyGuideBytes({
    required StudyModule module,
    required String bankName,
  }) async {
    final doc = pw.Document();
    final navy = PdfColor.fromHex('#1E1B4B');
    final accent = PdfColor.fromHex('#2563EB');
    final slate = PdfColor.fromHex('#475569');
    final lightBg = PdfColor.fromHex('#F1F5FD');

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: navy,
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'FIC BANKING ACADEMY • ${bankName.toUpperCase()}',
                    style: pw.TextStyle(
                      color: PdfColor.fromHex('#67E8F9'),
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    module.title,
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Day ${module.dayNumber} Preparation Study Guide • ${module.durationLabel}',
                    style: const pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 22),
            pw.Text(
              '1. Module Overview',
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: navy,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              module.summary,
              style: pw.TextStyle(fontSize: 12, color: slate, lineSpacing: 4),
            ),
            pw.SizedBox(height: 18),
            pw.Text(
              '2. Key Exam & Interview Takeaways',
              style: pw.TextStyle(
                fontSize: 14,
                fontWeight: pw.FontWeight.bold,
                color: navy,
              ),
            ),
            pw.SizedBox(height: 10),
            ...List.generate(
              module.keyPoints.length,
              (i) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 8),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      '${i + 1}. ',
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: accent,
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Text(
                        module.keyPoints[i],
                        style: const pw.TextStyle(fontSize: 12, lineSpacing: 3),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            pw.Spacer(),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                color: lightBg,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: accent, width: 0.8),
              ),
              child: pw.Text(
                'Assessment Note: Master all concepts in this study guide before attempting Stage 2 (Bank Assessment Test — minimum 70% required to unlock Stage 3).',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: navy,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return doc.save();
  }

  /// Generates & downloads a real verified FIC Training Completion Certificate PDF with QR code.
  static Future<void> downloadCertificatePdf(CertificateData cert) async {
    final doc = pw.Document();
    final navy = PdfColor.fromHex('#1E1B4B');
    final gold = PdfColor.fromHex('#B45309');

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => pw.Container(
          padding: const pw.EdgeInsets.all(28),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: gold, width: 3),
            borderRadius: pw.BorderRadius.circular(10),
          ),
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Text(
                'FIC TRAINING COMPLETION CERTIFICATE',
                style: pw.TextStyle(
                  fontSize: 22,
                  fontWeight: pw.FontWeight.bold,
                  color: navy,
                  letterSpacing: 1.5,
                ),
              ),
              pw.SizedBox(height: 18),
              pw.Text(
                'This is to certify that',
                style: const pw.TextStyle(fontSize: 13),
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                cert.candidateName,
                style: pw.TextStyle(
                  fontSize: 28,
                  fontWeight: pw.FontWeight.bold,
                  color: navy,
                ),
              ),
              pw.SizedBox(height: 14),
              pw.Text(
                'has successfully completed the ${cert.bankName} Banking Recruitment Readiness Program including Bank Assessment, AI Mock Interview, Grooming Verification, and NISM Certification with an Overall Weighted Score of ${cert.overallScore.toStringAsFixed(1)}% and achieved INTERVIEW READY status.',
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 13, lineSpacing: 5),
              ),
              pw.SizedBox(height: 24),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.center,
                children: [
                  pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data: cert.verifyUrl,
                    width: 72,
                    height: 72,
                  ),
                  pw.SizedBox(width: 16),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Certificate ID: ${cert.certificateCode}',
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          color: navy,
                        ),
                      ),
                      pw.Text(
                        'Verify: ${cert.verifyUrl}',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    final bytes = await doc.save();
    await Printing.sharePdf(
      bytes: bytes,
      filename: '${cert.certificateCode}.pdf',
    );
  }
}
