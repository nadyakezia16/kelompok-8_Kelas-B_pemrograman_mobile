
class DocumentItem {
  final String id;
  final String ownerId;
  final String type;
  final String name;
  final String filePath;
  final DateTime createdAt;

  // Informasi verifikasi dokumen.
  final String verificationStatus;
  final DateTime? verifiedAt;
  final String? rejectionReason;

  const DocumentItem({
    required this.id,
    required this.ownerId,
    required this.type,
    required this.name,
    required this.filePath,
    required this.createdAt,
    this.verificationStatus = 'pending',
    this.verifiedAt,
    this.rejectionReason,
  });

  factory DocumentItem.fromJson(Map<String, dynamic> json) {
    return DocumentItem(
      id: json['id'] as String,
      ownerId: json['owner_id'] as String,
      type: json['type'] as String,
      name: json['name'] as String,
      filePath: json['file_path'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      verificationStatus:
          json['verification_status'] as String? ?? 'pending',
      verifiedAt: json['verified_at'] == null
          ? null
          : DateTime.parse(json['verified_at'] as String),
      rejectionReason: json['rejection_reason'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'owner_id': ownerId,
      'type': type,
      'name': name,
      'file_path': filePath,
      'created_at': createdAt.toIso8601String(),
      'verification_status': verificationStatus,
      'verified_at': verifiedAt?.toIso8601String(),
      'rejection_reason': rejectionReason,
    };
  }
}
