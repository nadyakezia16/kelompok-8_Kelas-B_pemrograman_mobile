import '../../models/document_item.dart';
import '../../models/profile.dart';

enum KhsStatus { notUploaded, pending, verified, rejected, unknown }

class RequiredDocumentCheck {
  const RequiredDocumentCheck({
    required this.type,
    required this.label,
    required this.document,
    required this.status,
    this.isSupportedType = true,
    this.customBlockingMessage,
  });

  final String type;
  final String label;
  final DocumentItem? document;
  final KhsStatus status;
  final bool isSupportedType;
  final String? customBlockingMessage;

  bool get isSatisfied =>
      isSupportedType &&
      status == KhsStatus.verified &&
      customBlockingMessage == null;

  bool get isMissing => isSupportedType && status == KhsStatus.notUploaded;
}

class ApplyValidationResult {
  const ApplyValidationResult({
    required this.requiredDocuments,
    required this.checks,
    required this.missingDocuments,
    required this.firstBlockedDocument,
    required this.isProfileVerified,
    required this.profileBlockingMessage,
    required this.documentBlockingMessage,
  });

  final List<String> requiredDocuments;
  final List<RequiredDocumentCheck> checks;
  final List<RequiredDocumentCheck> missingDocuments;
  final RequiredDocumentCheck? firstBlockedDocument;
  final bool isProfileVerified;
  final String? profileBlockingMessage;
  final String? documentBlockingMessage;

  bool get isDocumentsSatisfied => firstBlockedDocument == null;
  bool get hasMissingRequiredDocuments => missingDocuments.isNotEmpty;
  bool get canProceed => isDocumentsSatisfied && isProfileVerified;
  String? get blockingMessage =>
      documentBlockingMessage ?? profileBlockingMessage;
}

class KhsVerificationHelper {
  KhsVerificationHelper._();

  static const Set<String> supportedDocumentTypes = {
    'cv',
    'khs',
    'internship_letter',
    'internship_proposal',
  };

  static const Map<String, String> _documentLabels = {
    'cv': 'CV',
    'khs': 'KHS',
    'internship_letter': 'Surat Pengantar Magang',
    'internship_proposal': 'Proposal Magang',
  };

  static bool isSupportedDocumentType(String type) {
    return supportedDocumentTypes.contains(type.trim().toLowerCase());
  }

  static String documentLabel(String type) {
    final normalized = type.trim().toLowerCase();
    return _documentLabels[normalized] ?? type.trim();
  }

  static List<String> normalizeRequiredDocuments(
    List<String> requiredDocuments,
  ) {
    final seen = <String>{};
    final result = <String>[];

    for (final raw in requiredDocuments) {
      final normalized = raw.trim().toLowerCase();
      if (normalized.isEmpty || !seen.add(normalized)) {
        continue;
      }
      result.add(normalized);
    }

    return result;
  }

  /// Mengambil dokumen terbaru berdasarkan [type] (`createdAt` terbaru, tie-breaker `id` terbesar).
  static DocumentItem? findLatestByType(
    List<DocumentItem> documents,
    String type,
  ) {
    final normalizedType = type.trim().toLowerCase();
    DocumentItem? latest;

    for (final document in documents) {
      if (document.type.trim().toLowerCase() != normalizedType) continue;

      if (latest == null) {
        latest = document;
        continue;
      }

      final cmp = document.createdAt.compareTo(latest.createdAt);
      if (cmp > 0 || (cmp == 0 && document.id.compareTo(latest.id) > 0)) {
        latest = document;
      }
    }

    return latest;
  }

  static KhsStatus resolveDocumentStatus(DocumentItem? document) {
    if (document == null) return KhsStatus.notUploaded;
    return resolveRawDocumentStatus(document.verificationStatus);
  }

  static KhsStatus resolveRawDocumentStatus(String? verificationStatus) {
    switch (verificationStatus?.trim().toLowerCase()) {
      case 'verified':
        return KhsStatus.verified;
      case 'rejected':
        return KhsStatus.rejected;
      case 'pending':
        return KhsStatus.pending;
      default:
        return KhsStatus.unknown;
    }
  }

  static KhsStatus resolveKhsStatus(DocumentItem? khs) {
    return resolveDocumentStatus(khs);
  }

  static String documentStatusLabel(KhsStatus status) {
    switch (status) {
      case KhsStatus.notUploaded:
        return 'Belum Diunggah';
      case KhsStatus.verified:
        return 'Terverifikasi';
      case KhsStatus.rejected:
        return 'Ditolak';
      case KhsStatus.pending:
        return 'Menunggu Verifikasi';
      case KhsStatus.unknown:
        return 'Status Tidak Valid';
    }
  }

  static String khsStatusLabel(KhsStatus status) {
    return documentStatusLabel(status);
  }

  static String profileStatusLabel(String verificationStatus) {
    switch (verificationStatus.trim().toLowerCase()) {
      case 'verified':
        return 'Terverifikasi';
      case 'rejected':
        return 'Ditolak';
      case 'pending':
        return 'Menunggu Verifikasi';
      default:
        return 'Belum Terverifikasi';
    }
  }

  static bool isProfileVerified(Profile? profile) {
    return profile != null &&
        profile.verificationStatus.trim().toLowerCase() == 'verified';
  }

  static String? getProfileBlockingMessage(Profile? profile) {
    if (isProfileVerified(profile)) {
      return null;
    }
    return 'Akun mahasiswa belum terverifikasi. Kamu belum dapat melamar magang.';
  }

  static String? getRawDocumentBlockingMessage({
    required String type,
    required bool exists,
    required String? verificationStatus,
    String? rejectionReason,
  }) {
    final normalizedType = type.trim().toLowerCase();
    if (!isSupportedDocumentType(normalizedType)) {
      return 'Jenis dokumen wajib "$normalizedType" belum didukung oleh sistem verifikasi.';
    }

    final label = documentLabel(normalizedType);

    if (!exists) {
      if (normalizedType == 'khs') {
        return 'Silakan unggah KHS terlebih dahulu.';
      }
      return 'Silakan unggah $label terlebih dahulu.';
    }

    final status = resolveRawDocumentStatus(verificationStatus);
    switch (status) {
      case KhsStatus.verified:
        return null;
      case KhsStatus.rejected:
        final reason = rejectionReason?.trim();
        if (reason != null && reason.isNotEmpty) {
          return '$label kamu ditolak ($reason). Silakan unggah ulang $label di Dokumen Saya.';
        }
        return '$label kamu ditolak. Silakan unggah ulang $label di Dokumen Saya.';
      case KhsStatus.pending:
        return '$label kamu masih menunggu verifikasi sebelum dapat melamar.';
      case KhsStatus.unknown:
        return 'Status verifikasi $label tidak valid. Silakan periksa di Dokumen Saya.';
      case KhsStatus.notUploaded:
        if (normalizedType == 'khs') {
          return 'Silakan unggah KHS terlebih dahulu.';
        }
        return 'Silakan unggah $label terlebih dahulu.';
    }
  }

  static String? getDocumentBlockingMessage(RequiredDocumentCheck check) {
    if (check.customBlockingMessage != null) {
      return check.customBlockingMessage;
    }

    return getRawDocumentBlockingMessage(
      type: check.type,
      exists: check.document != null,
      verificationStatus: check.document?.verificationStatus,
      rejectionReason: check.document?.rejectionReason,
    );
  }

  /// Mengembalikan ID dokumen opsional hanya jika dokumen terbaru bertipe [type] berstatus `verified`.
  /// Jika tidak memenuhi syarat, mengembalikan `null` agar dokumen tidak valid tidak ikut dilampirkan.
  static String? resolveVerifiedLatestOptionalDocumentId({
    required List<DocumentItem> documents,
    required String type,
    String? requestedDocumentId,
    bool autoAttachLatest = false,
  }) {
    final normalizedType = type.trim().toLowerCase();
    if (!isSupportedDocumentType(normalizedType)) {
      return null;
    }

    final latest = findLatestByType(documents, normalizedType);
    if (latest == null || resolveDocumentStatus(latest) != KhsStatus.verified) {
      return null;
    }

    if (requestedDocumentId != null) {
      return requestedDocumentId.trim() == latest.id ? latest.id : null;
    }

    return autoAttachLatest ? latest.id : null;
  }

  /// Memvalidasi dokumen wajib sesuai [requiredDocuments] lowongan
  /// dan memvalidasi verifikasi profil mahasiswa secara terpisah.
  static ApplyValidationResult validateApplicationRequirements({
    required List<String> requiredDocuments,
    required List<DocumentItem> documents,
    required Profile? profile,
    Map<String, String?>? selectedDocumentIds,
  }) {
    final normalizedTypes = normalizeRequiredDocuments(requiredDocuments);
    final checks = <RequiredDocumentCheck>[];

    for (final type in normalizedTypes) {
      final label = documentLabel(type);

      if (!isSupportedDocumentType(type)) {
        checks.add(
          RequiredDocumentCheck(
            type: type,
            label: label,
            document: null,
            status: KhsStatus.unknown,
            isSupportedType: false,
            customBlockingMessage:
                'Jenis dokumen wajib "$type" belum didukung oleh sistem verifikasi.',
          ),
        );
        continue;
      }

      // Selalu gunakan dokumen terbaru sebagai satu-satunya acuan status untuk semua jenis dokumen.
      final latestDocument = findLatestByType(documents, type);
      final latestStatus = resolveDocumentStatus(latestDocument);
      String? customBlockingMessage;

      if (latestDocument != null &&
          latestStatus == KhsStatus.verified &&
          selectedDocumentIds != null &&
          selectedDocumentIds.containsKey(type)) {
        final rawSelectedId = selectedDocumentIds[type];
        final trimmedId = rawSelectedId?.trim() ?? '';

        if (trimmedId.isEmpty) {
          customBlockingMessage =
              'Silakan pilih $label terbaru yang sudah terverifikasi.';
        } else if (trimmedId != latestDocument.id) {
          final isOwnedOldDocument = documents.any(
            (doc) =>
                doc.id == trimmedId && doc.type.trim().toLowerCase() == type,
          );
          customBlockingMessage = isOwnedOldDocument
              ? 'Hanya $label terbaru yang terverifikasi yang dapat digunakan untuk melamar.'
              : '$label tidak ditemukan atau bukan milikmu.';
        }
      }

      checks.add(
        RequiredDocumentCheck(
          type: type,
          label: label,
          document: latestDocument,
          status: latestStatus,
          customBlockingMessage: customBlockingMessage,
        ),
      );
    }

    final missingDocuments = checks
        .where((check) => check.isMissing)
        .toList(growable: false);
    final blockedChecks = checks
        .where((check) => !check.isSatisfied)
        .toList(growable: false);
    final firstBlockedDocument = blockedChecks.isEmpty
        ? null
        : blockedChecks.first;

    final documentBlockingMessage = firstBlockedDocument == null
        ? null
        : getDocumentBlockingMessage(firstBlockedDocument);
    final profileBlockingMessage = getProfileBlockingMessage(profile);

    return ApplyValidationResult(
      requiredDocuments: normalizedTypes,
      checks: checks,
      missingDocuments: missingDocuments,
      firstBlockedDocument: firstBlockedDocument,
      isProfileVerified: profileBlockingMessage == null,
      profileBlockingMessage: profileBlockingMessage,
      documentBlockingMessage: documentBlockingMessage,
    );
  }

  /// Mengembalikan pesan error jika syarat dokumen wajib lowongan atau verifikasi profil belum terpenuhi.
  /// Mengembalikan `null` jika mahasiswa boleh melanjutkan proses lamaran.
  static String? getApplyBlockingMessage({
    required List<String> requiredDocuments,
    required List<DocumentItem> documents,
    required Profile? profile,
    Map<String, String?>? selectedDocumentIds,
  }) {
    return validateApplicationRequirements(
      requiredDocuments: requiredDocuments,
      documents: documents,
      profile: profile,
      selectedDocumentIds: selectedDocumentIds,
    ).blockingMessage;
  }
}
