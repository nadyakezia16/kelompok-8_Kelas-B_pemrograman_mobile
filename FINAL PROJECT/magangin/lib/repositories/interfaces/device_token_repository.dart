
abstract class DeviceTokenRepository {
  Future<void> saveInstallationId(
    String installationId, {
    required String platform,
  });

  Future<void> deleteInstallationId(String installationId);
}
