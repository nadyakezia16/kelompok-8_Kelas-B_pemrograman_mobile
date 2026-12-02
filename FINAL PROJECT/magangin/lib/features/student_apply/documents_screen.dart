import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/khs_verification_helper.dart';
import '../../models/document_item.dart';
import '../../models/profile.dart';
import '../../repositories/interfaces/auth_repository.dart';
import '../../repositories/interfaces/document_repository.dart';

class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  late Future<List<DocumentItem>> _documentsFuture;
  Profile? _currentProfile;

  static const List<_DocumentCategory> _categories = [
    _DocumentCategory(
      title: 'CV',
      type: 'cv',
      description: 'Curriculum Vitae',
      icon: Icons.description_outlined,
    ),
    _DocumentCategory(
      title: 'Surat Pengantar Magang dari Kampus',
      type: 'internship_letter',
      description: 'Surat resmi dari kampus',
      icon: Icons.mail_outline,
    ),
    _DocumentCategory(
      title: 'KHS',
      type: 'khs',
      description: 'Kartu Hasil Studi',
      icon: Icons.school_outlined,
    ),
    _DocumentCategory(
      title: 'Proposal Magang',
      type: 'internship_proposal',
      description: 'Proposal pengajuan magang',
      icon: Icons.assignment_outlined,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _documentsFuture = _loadDocuments();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await context.read<AuthRepository>().currentProfile();

      if (!mounted) return;

      setState(() {
        _currentProfile = profile;
      });
    } catch (_) {
      // Abaikan jika AuthRepository belum tersedia atau profil gagal dimuat.
    }
  }

  Future<List<DocumentItem>> _loadDocuments() {
    return context.read<DocumentRepository>().listMyDocuments();
  }

  Future<void> _refreshDocuments() async {
    setState(() {
      _documentsFuture = _loadDocuments();
    });

    await Future.wait([_documentsFuture, _loadProfile()]);
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  // Mengunggah dokumen PDF.
  Future<void> _uploadDocument(_DocumentCategory category) async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      // FilePicker pada versi project ini mengembalikan List<PlatformFile>.
      if (files.isEmpty) return;

      final selectedFile = files.first;
      final path = selectedFile.path;

      if (path == null) {
        _showMessage('File tidak dapat dibaca.');
        return;
      }

      if (!path.toLowerCase().endsWith('.pdf')) {
        _showMessage('File harus berformat PDF.');
        return;
      }

      final file = File(path);
      final fileSize = await file.length();

      if (fileSize > 5 * 1024 * 1024) {
        _showMessage('Ukuran file maksimal 5 MB.');
        return;
      }

      if (!mounted) return;

      final uploadedDocument = await context
          .read<DocumentRepository>()
          .uploadDocument(
            file: file,
            type: category.type,
            name: selectedFile.name,
          );

      if (!mounted) return;

      setState(() {
        _documentsFuture = _loadDocuments();
      });

      _showMessage('${uploadedDocument.name} berhasil diunggah.');
    } catch (e) {
      _showMessage('Gagal mengunggah dokumen: $e');
    }
  }

  // Membuka dokumen PDF.
  Future<void> _viewDocument(DocumentItem document) async {
    try {
      final url = await context.read<DocumentRepository>().getSignedUrl(
        document.id,
      );

      final uri = Uri.tryParse(url);

      if (uri == null) {
        _showMessage('Tautan dokumen tidak valid.');
        return;
      }

      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);

      if (!opened) {
        _showMessage('Dokumen tidak dapat dibuka.');
      }
    } catch (e) {
      _showMessage('Gagal membuka dokumen: $e');
    }
  }

  // Dialog untuk mengganti nama dokumen.
  Future<void> _renameDocument(DocumentItem document) async {
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return _RenameDocumentDialog(
          initialName: document.name.replaceAll(
            RegExp(r'\.pdf$', caseSensitive: false),
            '',
          ),
        );
      },
    );

    if (!mounted || newName == null || newName.trim().isEmpty) {
      return;
    }

    var finalName = newName.trim();

    if (!finalName.toLowerCase().endsWith('.pdf')) {
      finalName = '$finalName.pdf';
    }

    try {
      final updatedDocument = await context
          .read<DocumentRepository>()
          .renameDocument(id: document.id, name: finalName);

      if (!mounted) return;

      setState(() {
        _documentsFuture = _loadDocuments();
      });

      _showMessage(
        'Nama dokumen berhasil diubah menjadi ${updatedDocument.name}.',
      );
    } catch (e) {
      _showMessage('Gagal mengganti nama dokumen: $e');
    }
  }

  // Konfirmasi sebelum dokumen dihapus.
  Future<void> _deleteDocument(DocumentItem document) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus Dokumen?'),
          content: Text(
            'Apakah kamu yakin ingin menghapus '
            '"${document.name}"?\n\n'
            'Dokumen yang dihapus tidak dapat dikembalikan.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;

    try {
      await context.read<DocumentRepository>().deleteDocument(document.id);

      if (!mounted) return;

      setState(() {
        _documentsFuture = _loadDocuments();
      });

      _showMessage('${document.name} berhasil dihapus.');
    } catch (e) {
      _showMessage('Gagal menghapus dokumen: $e');
    }
  }

  // Menu titik tiga pada setiap dokumen.
  Widget _buildDocumentMenu(DocumentItem document) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert, color: Color(0xFF172B4D)),
      tooltip: 'Pilihan dokumen',
      onSelected: (value) {
        switch (value) {
          case 'view':
            _viewDocument(document);
            break;
          case 'rename':
            _renameDocument(document);
            break;
          case 'delete':
            _deleteDocument(document);
            break;
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem<String>(
          value: 'view',
          child: Row(
            children: [
              Icon(Icons.visibility_outlined, size: 19),
              SizedBox(width: 12),
              Text('Lihat'),
            ],
          ),
        ),
        const PopupMenuItem<String>(
          value: 'rename',
          child: Row(
            children: [
              Icon(Icons.edit_outlined, size: 19),
              SizedBox(width: 12),
              Text('Ganti nama'),
            ],
          ),
        ),
        const PopupMenuItem<String>(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete_outline, size: 19, color: Colors.red),
              SizedBox(width: 12),
              Text('Hapus', style: TextStyle(color: Colors.red)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      color: AppColors.background,
      child: Row(
        children: [
          IconButton(
            onPressed: () {
              Navigator.of(context).maybePop();
            },
            icon: const Icon(Icons.arrow_back, color: AppColors.primary),
          ),
          Image.asset(
            'assets/images/magangin_logo.png',
            width: 38,
            height: 38,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) {
              return const Icon(
                Icons.school,
                color: AppColors.primary,
                size: 34,
              );
            },
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Dokumen Saya',
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const CircleAvatar(
            radius: 19,
            backgroundColor: Colors.white,
            child: Icon(Icons.person, color: AppColors.primary),
          ),
        ],
      ),
    );
  }

  Widget _buildVerificationCard(
    List<DocumentItem> documents,
    Profile? profile,
  ) {
    final documentTypes = documents
        .map((doc) => doc.type.trim().toLowerCase())
        .where((type) => type.isNotEmpty)
        .toSet();
    final latestDocuments = <DocumentItem>[
      for (final type in documentTypes)
        ?KhsVerificationHelper.findLatestByType(documents, type),
    ];

    final verifiedDocs = <DocumentItem>[];
    final pendingDocs = <DocumentItem>[];
    final rejectedDocs = <DocumentItem>[];
    final unknownDocs = <DocumentItem>[];

    for (final doc in latestDocuments) {
      switch (KhsVerificationHelper.resolveDocumentStatus(doc)) {
        case KhsStatus.verified:
          verifiedDocs.add(doc);
          break;
        case KhsStatus.rejected:
          rejectedDocs.add(doc);
          break;
        case KhsStatus.pending:
        case KhsStatus.notUploaded:
          pendingDocs.add(doc);
          break;
        case KhsStatus.unknown:
          unknownDocs.add(doc);
          break;
      }
    }

    final KhsStatus summaryStatus;
    if (latestDocuments.isEmpty) {
      summaryStatus = KhsStatus.notUploaded;
    } else if (rejectedDocs.isNotEmpty) {
      summaryStatus = KhsStatus.rejected;
    } else if (unknownDocs.isNotEmpty) {
      summaryStatus = KhsStatus.unknown;
    } else if (pendingDocs.isNotEmpty) {
      summaryStatus = KhsStatus.pending;
    } else {
      summaryStatus = KhsStatus.verified;
    }

    final statusLabel = KhsVerificationHelper.documentStatusLabel(
      summaryStatus,
    );

    final Color statusColor;
    final Color statusBackground;
    final String description;

    switch (summaryStatus) {
      case KhsStatus.verified:
        statusColor = const Color(0xFF15803D);
        statusBackground = const Color(0xFFDCFCE7);
        description =
            'Seluruh dokumen terbaru (${verifiedDocs.length} jenis dokumen) telah terverifikasi dan siap digunakan untuk melamar magang.';
        break;
      case KhsStatus.rejected:
        statusColor = AppColors.error;
        statusBackground = AppColors.error.withValues(alpha: 0.12);
        final firstRejected = rejectedDocs.first;
        final docLabel = KhsVerificationHelper.documentLabel(
          firstRejected.type,
        );
        final reason = firstRejected.rejectionReason?.trim();
        if (reason != null && reason.isNotEmpty) {
          description =
              'Dokumen terbaru $docLabel ditolak ($reason). Silakan unggah ulang dokumen yang valid.';
        } else {
          description =
              'Dokumen terbaru $docLabel ditolak. Silakan unggah ulang dokumen yang valid.';
        }
        break;
      case KhsStatus.unknown:
        statusColor = AppColors.error;
        statusBackground = AppColors.error.withValues(alpha: 0.12);
        final unknownLabels = unknownDocs
            .map((doc) => KhsVerificationHelper.documentLabel(doc.type))
            .toSet()
            .join(', ');
        description =
            'Status verifikasi dokumen terbaru ($unknownLabels) tidak valid. Silakan periksa kembali dokumenmu.';
        break;
      case KhsStatus.pending:
        statusColor = AppColors.warning;
        statusBackground = AppColors.warning.withValues(alpha: 0.12);
        final pendingLabels = pendingDocs
            .map((doc) => KhsVerificationHelper.documentLabel(doc.type))
            .toSet()
            .join(', ');
        description =
            '${pendingDocs.length} dari ${latestDocuments.length} jenis dokumen terbaru ($pendingLabels) sedang menunggu proses verifikasi.';
        break;
      case KhsStatus.notUploaded:
        statusColor = AppColors.error;
        statusBackground = AppColors.error.withValues(alpha: 0.12);
        description = 'Belum ada dokumen yang diunggah. Unggah dokumen sesuai persyaratan lowongan yang akan dilamar.';
        break;
    }

    final profileStatusRaw = profile?.verificationStatus.trim().toLowerCase();
    final summaryStatusRaw = switch (summaryStatus) {
      KhsStatus.verified => 'verified',
      KhsStatus.rejected => 'rejected',
      KhsStatus.pending => 'pending',
      KhsStatus.unknown => 'unknown',
      KhsStatus.notUploaded => 'none',
    };
    final showDistinctProfileStatus =
        profile != null &&
        (latestDocuments.isEmpty || profileStatusRaw != summaryStatusRaw);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.verified_user_outlined,
                color: AppColors.primary,
                size: 23,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Status Verifikasi Dokumen',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF172B4D),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: statusBackground,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              statusLabel,
              style: TextStyle(
                color: statusColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            description,
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
          if (showDistinctProfileStatus) ...[
            const SizedBox(height: 10),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            const SizedBox(height: 10),
            Text(
              'Status Verifikasi Profil Akun: ${KhsVerificationHelper.profileStatusLabel(profile.verificationStatus)}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Kartu dokumen dengan tombol titik tiga.

  // Kartu dokumen dengan status verifikasi.
  Widget _buildDocumentCard(DocumentItem document) {
    final String statusLabel;
    final Color statusColor;
    final Color statusBackground;

    switch (KhsVerificationHelper.resolveDocumentStatus(document)) {
      case KhsStatus.verified:
        statusLabel = 'Terverifikasi';
        statusColor = const Color(0xFF15803D);
        statusBackground = const Color(0xFFDCFCE7);
        break;
      case KhsStatus.rejected:
        statusLabel = 'Ditolak';
        statusColor = const Color(0xFFDC2626);
        statusBackground = const Color(0xFFFEE2E2);
        break;
      case KhsStatus.unknown:
        statusLabel = 'Status Tidak Valid';
        statusColor = const Color(0xFFDC2626);
        statusBackground = const Color(0xFFFEE2E2);
        break;
      case KhsStatus.pending:
      case KhsStatus.notUploaded:
        statusLabel = 'Menunggu Verifikasi';
        statusColor = const Color(0xFFD97706);
        statusBackground = const Color(0xFFFEF3C7);
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.picture_as_pdf_outlined,
              color: AppColors.primary,
              size: 25,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  document.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF172B4D),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'PDF • Diunggah ${_formatDate(document.createdAt)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: statusBackground,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: statusColor,
                    ),
                  ),
                ),
                if (document.verificationStatus == 'rejected' &&
                    document.rejectionReason != null &&
                    document.rejectionReason!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Alasan: ${document.rejectionReason}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFFDC2626),
                    ),
                  ),
                ],
              ],
            ),
          ),
          _buildDocumentMenu(document),
        ],
      ),
    );
  }

  // Menampilkan kategori dokumen dan daftar dokumennya.
  Widget _buildSection({
    required _DocumentCategory category,
    required List<DocumentItem> documents,
  }) {
    final filteredDocuments = documents
        .where((document) => document.type == category.type)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          category.title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: Color(0xFF172B4D),
          ),
        ),
        const SizedBox(height: 10),
        if (filteredDocuments.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                Icon(category.icon, size: 32, color: AppColors.textSecondary),
                const SizedBox(height: 8),
                const Text(
                  'Belum ada dokumen',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => _uploadDocument(category),
                  icon: const Icon(Icons.upload_file, size: 18),
                  label: const Text('Unggah PDF'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.button,
                    side: const BorderSide(color: AppColors.button),
                  ),
                ),
              ],
            ),
          )
        else
          ...filteredDocuments.map(_buildDocumentCard),
      ],
    );
  }

  Widget _buildContent(List<DocumentItem> documents) {
    return RefreshIndicator(
      onRefresh: _refreshDocuments,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _buildVerificationCard(documents, _currentProfile),
          const SizedBox(height: 24),
          for (int i = 0; i < _categories.length; i++) ...[
            _buildSection(category: _categories[i], documents: documents),
            if (i != _categories.length - 1) const SizedBox(height: 22),
          ],
          const SizedBox(height: 20),
          const Text(
            'Format dokumen PDF dengan ukuran maksimal 5 MB.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: FutureBuilder<List<DocumentItem>>(
                future: _documentsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 40,
                              color: Colors.red,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Gagal memuat dokumen.',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: _refreshDocuments,
                              child: const Text('Coba Lagi'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  final documents = snapshot.data ?? [];

                  return _buildContent(documents);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DocumentCategory {
  final String title;
  final String type;
  final String description;
  final IconData icon;

  const _DocumentCategory({
    required this.title,
    required this.type,
    required this.description,
    required this.icon,
  });
}

// Dialog ganti nama dengan pengelolaan controller tersendiri.
class _RenameDocumentDialog extends StatefulWidget {
  final String initialName;

  const _RenameDocumentDialog({required this.initialName});

  @override
  State<_RenameDocumentDialog> createState() => _RenameDocumentDialogState();
}

class _RenameDocumentDialogState extends State<_RenameDocumentDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();

    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ganti Nama Dokumen'),
      content: TextField(
        controller: _controller,
        decoration: const InputDecoration(
          labelText: 'Nama dokumen',
          hintText: 'Masukkan nama dokumen',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
          },
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () {
            final name = _controller.text.trim();

            if (name.isEmpty) return;

            Navigator.of(context).pop(name);
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
