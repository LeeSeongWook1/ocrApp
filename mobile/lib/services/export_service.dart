import 'dart:convert';
import 'dart:io';

import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/receipt.dart';

class ExportService {
  static Future<void> export(
    List<ReceiptRecord> receipts,
    String format,
  ) async {
    final directory = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    late final File file;

    if (format == 'json') {
      file = File(p.join(directory.path, 'receipts_$stamp.json'));
      await file.writeAsString(
        const JsonEncoder.withIndent(
          '  ',
        ).convert(receipts.map((receipt) => receipt.toExportMap()).toList()),
      );
    } else if (format == 'csv') {
      file = File(p.join(directory.path, 'receipts_$stamp.csv'));
      final buffer = StringBuffer()..writeln('id,상호명,사업자번호,주소,결제일시,금액,분류,사진파일');
      for (final receipt in receipts) {
        final row =
            [
                  receipt.id,
                  receipt.merchantName,
                  receipt.businessNumber,
                  receipt.address,
                  receipt.paidAt.toIso8601String(),
                  receipt.total,
                  receipt.category,
                  receipt.imagePath.split(RegExp(r'[/\\]')).last,
                ]
                .map((value) => '"${value.toString().replaceAll('"', '""')}"')
                .join(',');
        buffer.writeln(row);
      }
      await file.writeAsString('\ufeff$buffer');
    } else {
      final excel = Excel.createExcel();
      final sheet = excel['영수증'];
      sheet.appendRow(
        [
          'ID',
          '상호명',
          '사업자번호',
          '주소',
          '결제일시',
          '금액',
          '분류',
          '사진파일',
        ].map(TextCellValue.new).toList(),
      );
      for (final receipt in receipts) {
        sheet.appendRow([
          TextCellValue(receipt.id),
          TextCellValue(receipt.merchantName),
          TextCellValue(receipt.businessNumber),
          TextCellValue(receipt.address),
          TextCellValue(receipt.paidAt.toIso8601String()),
          IntCellValue(receipt.total),
          TextCellValue(receipt.category),
          TextCellValue(receipt.imagePath.split(RegExp(r'[/\\]')).last),
        ]);
      }
      excel.delete('Sheet1');
      file = File(p.join(directory.path, 'receipts_$stamp.xlsx'));
      await file.writeAsBytes(excel.encode()!);
    }

    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], subject: 'ReceiptFlow 영수증 내보내기'),
    );
  }
}
