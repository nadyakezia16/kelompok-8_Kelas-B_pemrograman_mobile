
import '../interfaces/device_token_repository.dart';

class MockDeviceTokenRepository implements DeviceTokenRepository {
  final Map<String, String> _installationIds = {};

  @override
  Future<void> saveInstallationId(
    String installationId, {
    required String platform,
  }) async {
    _installationIds[installationId] = platform;
  }

  @override
  Future<void> deleteInstallationId(String installationId) async {
    _installationIds.remove(installationId);
  }
}
