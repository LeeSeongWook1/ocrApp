import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tesseract_ocr/ocr_engine_config.dart';
import 'package:tesseract_ocr/tesseract_ocr.dart';
import 'package:uuid/uuid.dart';

import '../models/receipt.dart';

class OcrService {
  static Future<ReceiptRecord> recognize(String imagePath) async {
    final aiEndpoint = const String.fromEnvironment('AI_OCR_URL');
    if (aiEndpoint.isNotEmpty) {
      try {
        final session = Supabase.instance.client.auth.currentSession;
        if (session != null) {
          final response = await http
              .post(
                Uri.parse(aiEndpoint),
                headers: {
                  'authorization': 'Bearer ${session.accessToken}',
                  'content-type': _mimeType(imagePath),
                },
                body: await File(imagePath).readAsBytes(),
              )
              .timeout(const Duration(seconds: 45));
          if (response.statusCode == 200) {
            return _fromAi(imagePath, jsonDecode(response.body) as Map<String, dynamic>);
          }
        }
      } catch (_) {
        // 네트워크 또는 AI 실패 시 아래의 기기 내 OCR로 자동 전환합니다.
      }
    }
    final text = await TesseractOcr.extractText(
      imagePath,
      config: const OCRConfig(
        language: 'kor+eng',
        engine: OCREngine.tesseract,
        options: {
          TesseractConfig.pageSegMode: PageSegmentationMode.singleColumn,
          TesseractConfig.preserveInterwordSpaces: '1',
        },
      ),
    );
    return parse(imagePath, text);
  }

  static ReceiptRecord _fromAi(String imagePath, Map<String, dynamic> json) {
    final paidAtText = json['paidAt']?.toString() ?? '';
    return ReceiptRecord(
      id: const Uuid().v4(),
      merchantName: json['merchantName']?.toString().trim().isNotEmpty == true
          ? json['merchantName'].toString().trim()
          : '상호명 확인 필요',
      businessNumber: json['businessNumber']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      paidAt: DateTime.tryParse(paidAtText) ?? DateTime.now(),
      total: (json['total'] as num?)?.round() ?? 0,
      imagePath: imagePath,
      rawOcrText: json['rawText']?.toString() ?? '',
    );
  }

  static String _mimeType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  static Future<Map<String, dynamic>> verifyBusinessNumber(
    String businessNumber,
  ) async {
    final aiEndpoint = const String.fromEnvironment('AI_OCR_URL');
    final session = Supabase.instance.client.auth.currentSession;
    if (aiEndpoint.isEmpty || session == null) {
      throw StateError('로그인 후 사업자번호를 확인할 수 있습니다.');
    }
    final base = Uri.parse(aiEndpoint);
    final response = await http
        .post(
          base.replace(path: '/verify-business'),
          headers: {
            'authorization': 'Bearer ${session.accessToken}',
            'content-type': 'application/json',
          },
          body: jsonEncode({'businessNumber': businessNumber}),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError('국세청 확인에 실패했습니다 (${response.statusCode}).');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  static ReceiptRecord parse(String imagePath, String text) {
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.length > 1)
        .toList();
    final businessPattern = RegExp(
      r'\b(\d{3})\s*[- ]?\s*(\d{2})\s*[- ]?\s*(\d{5})\b',
    );
    final datePattern = RegExp(
      r'(20\d{2})[.\-/년 ]+(\d{1,2})[.\-/월 ]+(\d{1,2})',
    );
    final amountPattern = RegExp(
      r'(?<!\d)(\d{1,3}(?:,\d{3})+|\d{4,})(?:\s*원)?',
    );

    String businessNumber = '';
    DateTime paidAt = DateTime.now();
    var total = 0;

    final businessMatch = businessPattern.firstMatch(text);
    if (businessMatch != null) {
      businessNumber =
          '${businessMatch.group(1)}-${businessMatch.group(2)}-${businessMatch.group(3)}';
    }

    final dateMatch = datePattern.firstMatch(text);
    if (dateMatch != null) {
      paidAt =
          DateTime.tryParse(
            '${dateMatch.group(1)}-${dateMatch.group(2)!.padLeft(2, '0')}-${dateMatch.group(3)!.padLeft(2, '0')}',
          ) ??
          paidAt;
    }

    for (final line in lines.reversed) {
      if (line.contains('합계') ||
          line.contains('결제') ||
          line.contains('금액') ||
          line.contains('TOTAL')) {
        final matches = amountPattern.allMatches(line).toList();
        if (matches.isNotEmpty) {
          total =
              int.tryParse(matches.last.group(1)!.replaceAll(',', '')) ?? total;
          if (total > 0) break;
        }
      }
    }
    if (total == 0) {
      final amounts = amountPattern
          .allMatches(text)
          .map(
            (match) => int.tryParse(match.group(1)!.replaceAll(',', '')) ?? 0,
          )
          .where((value) => value < 100000000)
          .toList();
      if (amounts.isNotEmpty) total = amounts.reduce((a, b) => a > b ? a : b);
    }

    final merchant = lines
        .where(
          (line) =>
              !businessPattern.hasMatch(line) &&
              !datePattern.hasMatch(line) &&
              !line.contains('영수증'),
        )
        .firstOrNull;

    final address = lines
        .where(
          (line) =>
              line.contains('시 ') ||
              line.contains('구 ') ||
              line.contains('로 ') ||
              line.contains('길 '),
        )
        .firstOrNull;

    return ReceiptRecord(
      id: const Uuid().v4(),
      merchantName: merchant ?? '상호명 확인 필요',
      businessNumber: businessNumber,
      address: address ?? '',
      paidAt: paidAt,
      total: total,
      imagePath: imagePath,
      rawOcrText: text,
    );
  }
}
