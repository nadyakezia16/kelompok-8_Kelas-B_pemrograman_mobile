import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../repositories/interfaces/saved_job_repository.dart';

class DetailJobScreen extends StatefulWidget {
  final Map<String, dynamic>? job;

  const DetailJobScreen({super.key, this.job});

  @override
  State<DetailJobScreen> createState() => _DetailJobScreenState();
}

class _DetailJobScreenState extends State<DetailJobScreen> {
  bool _isSaved = false;
  bool _isSaving = false;
  bool _isLoadingSavedStatus = true;

  static const Color background = Color(0xFFF0F5FC);
  static const Color white = Color(0xFFFFFFFF);
  static const Color navy = Color(0xFF142C50);
  static const Color blue = Color(0xFF3478D4);
  static const Color secondary = Color(0xFF5B6B85);
  static const Color borderColor = Color(0xFFE2E8F0);
  static const Color chipBg = Color(0xFFF1F5F9);
  static const Color infoBg = Color(0xFFEBF2FE);
  static const Color paidBg = Color(0xFFFFEDD5);
  static const Color paidText = Color(0xFF9A3412);

  String? get _jobId => widget.job?['id']?.toString();

  String get _position => widget.job?['position'] ?? 'UI/UX Designer Intern';

  String get _company =>
      widget.job?['company'] ?? 'PT Kreasi Digital Nusantara';

  String get _location => widget.job?['location'] ?? 'Jakarta Selatan';

  String get _workType => widget.job?['workType'] ?? 'Hybrid';

  String get _duration => widget.job?['duration'] ?? '6 bulan';

  bool get _isPaid => widget.job?['paid'] ?? true;

  String get _allowance => widget.job?['allowance'] ?? 'Rp 2.500.000/bulan';

  String get _category => widget.job?['industry'] ?? 'Teknologi & SaaS';

  @override
  void initState() {
    super.initState();
    _loadSavedStatus();
  }

  Future<void> _loadSavedStatus() async {
    final jobId = _jobId;

    if (jobId == null || jobId.isEmpty) {
      if (mounted) {
        setState(() {
          _isLoadingSavedStatus = false;
        });
      }
      return;
    }

    try {
      final repository = context.read<SavedJobRepository>();
      final saved = await repository.isSaved(jobId);

      if (!mounted) return;

      setState(() {
        _isSaved = saved;
        _isLoadingSavedStatus = false;
      });
    } catch (e) {
      debugPrint('Gagal memeriksa bookmark: $e');

      if (!mounted) return;

      setState(() {
        _isLoadingSavedStatus = false;
      });
    }
  }

  Future<void> _toggleSaved() async {
    final jobId = _jobId;

    if (jobId == null || jobId.isEmpty) {
      _showMessage('ID lowongan tidak ditemukan.');
      return;
    }

    if (_isSaving || _isLoadingSavedStatus) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final repository = context.read<SavedJobRepository>();

      await repository.toggleSave(jobId);

      if (!mounted) return;

      setState(() {
        _isSaved = !_isSaved;
        _isSaving = false;
      });

      _showMessage(
        _isSaved
            ? 'Lowongan berhasil disimpan.'
            : 'Lowongan dihapus dari tersimpan.',
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      _showMessage('Gagal memperbarui bookmark: $e');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Poppins')),
      ),
    );
  }

  // HEADER
  Widget _buildHeader() {
    return Container(
      color: white,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back, color: secondary, size: 20),
          ),
          const Expanded(
            child: Text(
              'Detail Lowongan',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: navy,
              ),
            ),
          ),
          CircleAvatar(
            radius: 16,
            backgroundColor: chipBg,
            child: const Icon(Icons.person, color: secondary, size: 18),
          ),
        ],
      ),
    );
  }

  // CHIP
  Widget _buildChip({
    required String text,
    required Color color,
    required Color textColor,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  // CARD
  Widget _buildCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: child,
    );
  }

  // JOB INFORMATION
  Widget _buildJobInformation() {
    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F5FC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor),
                ),
                child: Center(
                  child: Text(
                    _company.length >= 2
                        ? _company.substring(0, 2).toUpperCase()
                        : _company.toUpperCase(),
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: blue,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _position,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: navy,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _company,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: secondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: (_isSaving || _isLoadingSavedStatus)
                    ? null
                    : _toggleSaved,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        _isSaved ? Icons.bookmark : Icons.bookmark_border,
                        color: _isSaved ? blue : secondary,
                        size: 20,
                      ),
                style: IconButton.styleFrom(backgroundColor: infoBg),
              ),
              IconButton(
                onPressed: () {
                  _showMessage('Fitur berbagi belum tersedia.');
                },
                icon: const Icon(
                  Icons.share_outlined,
                  color: secondary,
                  size: 18,
                ),
                style: IconButton.styleFrom(backgroundColor: infoBg),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              _buildChip(
                text: _location,
                color: chipBg,
                textColor: secondary,
                icon: Icons.location_on_outlined,
              ),
              _buildChip(
                text: _workType,
                color: infoBg,
                textColor: blue,
                icon: Icons.work_outline,
              ),
              _buildChip(
                text: _duration,
                color: chipBg,
                textColor: secondary,
                icon: Icons.access_time,
              ),
              if (_isPaid)
                _buildChip(
                  text: 'Berbayar',
                  color: paidBg,
                  textColor: paidText,
                  icon: Icons.payments_outlined,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildInfoItem(
                  icon: Icons.calendar_today_outlined,
                  title: 'Tanggal tutup',
                  value: widget.job?['deadline'] ?? '30 Mei 2025',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildInfoItem(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Uang saku',
                  value: _isPaid ? _allowance : 'Tidak berbayar',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoItem({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: blue),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10,
                    color: secondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: navy,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // SECTION TITLE
  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontFamily: 'Poppins',
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: navy,
      ),
    );
  }

  // DESCRIPTION
  Widget _buildDescription() {
    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('Deskripsi Pekerjaan'),
          const SizedBox(height: 8),
          Text(
            widget.job?['description'] ??
                'Bergabunglah bersama tim produk PT Kreasi Digital Nusantara '
                    'untuk merancang pengalaman digital yang intuitif bagi '
                    'jutaan pengguna di Indonesia. Kamu akan berkolaborasi '
                    'langsung dengan Product Manager dan Engineer dalam riset '
                    'pengguna, pembuatan wireframe, hingga prototype interaktif.',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              height: 1.6,
              color: secondary,
            ),
          ),
        ],
      ),
    );
  }

  // QUALIFICATIONS
  Widget _buildQualifications() {
    final qualifications =
        widget.job?['qualifications'] ??
        [
          'Mahasiswa aktif D3/S1 jurusan Desain Komunikasi Visual, Sistem Informasi, Teknik Informatika, atau bidang terkait (minimal semester 5).',
          'Menguasai Figma untuk pembuatan wireframe, desain system, dan prototyping interaktif.',
          'Memiliki portofolio proyek UI/UX (tugas kuliah, studi kasus pribadi, atau proyek lapas).',
          'Komunikatif, terbuka terhadap masukan desain, dan mampu bekerja dalam tim lintas fungsi.',
        ];

    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('Kualifikasi'),
          const SizedBox(height: 8),
          ...qualifications.map<Widget>((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.circle, size: 5, color: blue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.toString(),
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        height: 1.5,
                        color: secondary,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // BENEFITS
  Widget _buildBenefits() {
    final benefits =
        widget.job?['benefits'] ??
        [
          'Uang saku bulanan Rp 2.500.000 serta tunjangan transportasi saat WFO.',
          'Mentoring mingguan 1-on-1 bersama Senior Product Designer.',
          'Sertifikat resmi penyelesaian magang & peluang konversi menjadi karyawan tetap.',
          'Fleksibilitas kerja hybrid (3 hari WFO di Jakarta Selatan, 2 hari WFH).',
        ];

    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('Benefit'),
          const SizedBox(height: 8),
          ...benefits.map<Widget>((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.check_circle_outline, size: 13, color: blue),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      item.toString(),
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        height: 1.5,
                        color: secondary,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // COMPANY
  Widget _buildCompany() {
    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _buildSectionTitle('Tentang Perusahaan')),
              _buildChip(text: _category, color: chipBg, textColor: secondary),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            widget.job?['companyDescription'] ??
                'PT Kreasi Digital Nusantara adalah perusahaan teknologi '
                    'yang membangun ekosistem solusi SaaS dan aplikasi '
                    'mobile untuk membantu UMKM di Indonesia bertumbuh '
                    'secara digital sejak 2019.',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              height: 1.6,
              color: secondary,
            ),
          ),
          const SizedBox(height: 10),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.location_on_outlined, size: 14, color: secondary),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Jl. Jenderal Sudirman Kav. 52-53, Jakarta Selatan',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    color: navy,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          InkWell(
            onTap: () {
              _showMessage('Website perusahaan belum terhubung.');
            },
            child: const Row(
              children: [
                Icon(Icons.language, size: 14, color: blue),
                SizedBox(width: 6),
                Text(
                  'www.kreasidigital.co.id',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: blue,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // KHS WARNING
  Widget _buildKhsWarning() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: infoBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFDCE7F9)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 17, color: blue),
          const SizedBox(width: 7),
          const Expanded(
            child: Text(
              'Verifikasi KHS dulu untuk melamar',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: navy,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              _showMessage('Silakan unggah KHS terlebih dahulu.');
            },
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Unggah KHS',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: blue,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // BOTTOM APPLY BUTTON
  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: const BoxDecoration(
        color: white,
        border: Border(top: BorderSide(color: borderColor, width: 0.7)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildKhsWarning(),
            const SizedBox(height: 7),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: ElevatedButton(
                onPressed: () {
                  _showMessage('Verifikasi KHS diperlukan sebelum melamar.');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: blue,
                  foregroundColor: white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Apply Now  →',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(54),
        child: SafeArea(bottom: false, child: _buildHeader()),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
        child: Column(
          children: [
            _buildJobInformation(),
            const SizedBox(height: 10),
            _buildDescription(),
            const SizedBox(height: 10),
            _buildQualifications(),
            const SizedBox(height: 10),
            _buildBenefits(),
            const SizedBox(height: 10),
            _buildCompany(),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }
}
