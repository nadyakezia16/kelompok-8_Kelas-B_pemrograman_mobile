
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';

import '../../repositories/interfaces/device_token_repository.dart';

class FcmService {
  final FirebaseMessaging _messaging;
  final DeviceTokenRepository deviceTokenRepository;

  String? _installationId;

  bool _listenersInitialized = false;
  bool _registered = false;
  bool _acceptRegistrations = false;

  Future<void> _pendingOperations = Future<void>.value();

  FcmService({
    FirebaseMessaging? messaging,
    required this.deviceTokenRepository,
  }) : _messaging = messaging ?? FirebaseMessaging.instance;

  Future<void> initialize() async {
    if (_registered) return;

    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      return;
    }

    if (!_listenersInitialized) {
      _messaging.onRegistered.listen(_handleRegistered);

      _messaging.onUnregistered.listen((installationId) {
        if (_installationId == installationId) {
          _installationId = null;
        }
      });

      _listenersInitialized = true;
    }

    _acceptRegistrations = true;

    try {
      await _messaging.register();
      _registered = true;
    } catch (error, stackTrace) {
      print('FCM REGISTER ERROR: $error');
      print(stackTrace);

      _acceptRegistrations = false;
      rethrow;
    }
  }

  void _handleRegistered(String installationId) {
    if (!_acceptRegistrations) return;

    _installationId = installationId;

    _pendingOperations = _pendingOperations.then((_) async {
      if (!_acceptRegistrations) return;

      try {
        await deviceTokenRepository.saveInstallationId(
          installationId,
          platform: Platform.operatingSystem,
        );
      } catch (error, stackTrace) {
        print('FCM SUPABASE SAVE ERROR: $error');
        print(stackTrace);
      }
    });
  }

  Future<void> unregister() async {
    _acceptRegistrations = false;

    final installationId = _installationId;

    // Tunggu seluruh operasi penyimpanan yang sudah masuk antrean.
    await _pendingOperations;

    try {
      await _messaging.unregister();
    } finally {
      try {
        if (installationId != null) {
          await deviceTokenRepository.deleteInstallationId(
            installationId,
          );
        }
      } finally {
        _installationId = null;
        _registered = false;
      }
    }
  }
}
