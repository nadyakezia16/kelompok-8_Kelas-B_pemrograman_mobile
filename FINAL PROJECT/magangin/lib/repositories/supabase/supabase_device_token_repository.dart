
import 'package:supabase_flutter/supabase_flutter.dart';

import '../interfaces/device_token_repository.dart';

class SupabaseDeviceTokenRepository implements DeviceTokenRepository {
  final SupabaseClient _client;

  SupabaseDeviceTokenRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  @override
  Future<void> saveInstallationId(
    String installationId, {
    required String platform,
  }) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('Pengguna belum login.');
    }

    await _client.from('device_tokens').upsert(
      {
        'user_id': user.id,
        'installation_id': installationId,
        'platform': platform,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'installation_id',
    );
  }

  @override
  Future<void> deleteInstallationId(String installationId) async {
    final user = _client.auth.currentUser;

    if (user == null) {
      throw Exception('Pengguna belum login.');
    }

    await _client
        .from('device_tokens')
        .delete()
        .eq('user_id', user.id)
        .eq('installation_id', installationId);
  }
}
