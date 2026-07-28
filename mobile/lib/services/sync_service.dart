import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'database_service.dart';

class SyncResult {
  const SyncResult({required this.synced, required this.remaining});
  final int synced;
  final int remaining;
}

class SyncService {
  static bool get configured =>
      const String.fromEnvironment('SUPABASE_URL').isNotEmpty &&
      const String.fromEnvironment('SUPABASE_ANON_KEY').isNotEmpty;

  static SupabaseClient? get client =>
      configured ? Supabase.instance.client : null;

  static Future<void> signInWithGoogle() async {
    final supabase = client;
    if (supabase == null) throw StateError('Supabase가 설정되지 않았습니다.');
    await supabase.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: 'receiptflow://login-callback',
      authScreenLaunchMode: LaunchMode.externalApplication,
    );
  }

  static Future<SyncResult> syncPending() async {
    final supabase = client;
    final user = supabase?.auth.currentUser;
    if (supabase == null || user == null) {
      final local = await DatabaseService.instance.list();
      return SyncResult(
        synced: 0,
        remaining: local.where((item) => item.syncStatus != 'synced').length,
      );
    }

    final memberships = await supabase
        .from('organization_members')
        .select('organization_id')
        .eq('user_id', user.id)
        .limit(1);
    if (memberships.isEmpty) {
      throw StateError('웹앱에서 회사를 먼저 만들어주세요.');
    }
    final organizationId = memberships.first['organization_id'] as String;
    final records = await DatabaseService.instance.list();
    var synced = 0;

    for (final receipt in records.where((item) => item.syncStatus != 'synced')) {
      final extension = p.extension(receipt.imagePath).toLowerCase();
      final safeExtension = ['.jpg', '.jpeg', '.png', '.webp'].contains(extension)
          ? extension
          : '.jpg';
      final storagePath =
          '$organizationId/${receipt.id}/original$safeExtension';
      final imageFile = File(receipt.imagePath);

      await supabase.from('receipts').upsert({
        'id': receipt.id,
        'organization_id': organizationId,
        'created_by': user.id,
        'merchant_name': receipt.merchantName,
        'business_number':
            receipt.businessNumber.isEmpty ? null : receipt.businessNumber,
        'address': receipt.address.isEmpty ? null : receipt.address,
        'paid_at': receipt.paidAt.toUtc().toIso8601String(),
        'total': receipt.total,
        'category': receipt.category,
        'status': 'confirmed',
        'raw_ocr_text': receipt.rawOcrText,
        'client_id': receipt.id,
      }, onConflict: 'organization_id,client_id');

      if (await imageFile.exists()) {
        final bytes = await imageFile.readAsBytes();
        final mimeType = safeExtension == '.png'
            ? 'image/png'
            : safeExtension == '.webp'
            ? 'image/webp'
            : 'image/jpeg';
        await supabase.storage.from('receipt-images').uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(contentType: mimeType, upsert: true),
        );
        await supabase.from('receipt_images').upsert({
          'receipt_id': receipt.id,
          'kind': 'original',
          'storage_path': storagePath,
          'mime_type': mimeType,
          'byte_size': bytes.length,
        }, onConflict: 'storage_path');
      }

      await DatabaseService.instance.markSynced(receipt.id);
      synced++;
    }

    return SyncResult(synced: synced, remaining: 0);
  }
}
