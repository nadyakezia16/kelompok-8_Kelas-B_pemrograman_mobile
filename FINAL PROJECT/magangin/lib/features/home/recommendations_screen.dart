
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/job.dart';
import '../../models/preference.dart';
import '../../repositories/interfaces/job_repository.dart';
import '../../repositories/interfaces/preference_repository.dart';
import '../../repositories/interfaces/saved_job_repository.dart';
import '../../models/profile.dart';
import '../../repositories/interfaces/auth_repository.dart';
import 'preference_sheet.dart';

class _C {
  static const background = Color(0xFFF0F5FC);
  static const white = Color(0xFFFFFFFF);
  static const navy = Color(0xFF142C50);
  static const blue = Color(0xFF3478D4);
  static const textSecondary = Color(0xFF5B6B85);
  static const softBlue = Color(0xFFEEF4FF);
  static const softBlue2 = Color(0xFFE0ECFF);
  static const chipGray = Color(0xFFF1F5F9);
  static const urgent = Color(0xFFB45309);
  static const border = Color(0xFFE2E8F0);
}

class _Tag {
  final IconData ikon;
  final String teks;

  const _Tag(this.ikon, this.teks);
}

class _Info {
  final IconData ikon;
  final String teks;
  final bool mendesak;

  const _Info(
    this.ikon,
    this.teks, {
    this.mendesak = false,
  });
}

class _Job {
  final String id;
  final String judul;
  final String perusahaan;
  final int cocok;
  final String kategori;
  final int hariPosting;
  final List<_Tag> tags;
  final List<String> keahlian;
  final _Info info;

  const _Job({
    required this.id,
    required this.judul,
    required this.perusahaan,
    required this.cocok,
    required this.kategori,
    required this.hariPosting,
    required this.tags,
    required this.keahlian,
    required this.info,
  });
}

class RecommendationScreen extends StatefulWidget {
  const RecommendationScreen({super.key});

  @override
  State<RecommendationScreen> createState() =>
      _RecommendationScreenState();
}

class _RecommendationScreenState extends State<RecommendationScreen> {
  static const _filterLabel = [
    'Semua',
    'Kecocokan 90%+',
    'UI/UX Design',
  ];

  static const _sortLabel = [
    'Paling Sesuai',
    'Terbaru',
  ];

  int _filterAktif = 0;
  int _sortAktif = 0;

  List<_Job> _semua = [];

  final Set<String> _tersimpan = {};
  final Set<String> _bookmarkLoading = {};

  PreferensiData _preferensi = PreferensiData.awal();
  Preference? _preference;
  Profile? _currentProfile;

  bool _isLoading = true;
  bool _isSavingPreference = false;

  String? _error;

  Future<void> _loadProfile() async {
    try {
      final authRepository = context.read<AuthRepository>();
      final profile = await authRepository.currentProfile();

      if (!mounted) return;

      setState(() {
        _currentProfile = profile;
      });
    } catch (e) {
      debugPrint('Gagal memuat profil: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadRecommendations();
  }

  PreferensiData _toPreferensiData(Preference? preference) {
    if (preference == null) {
      return PreferensiData.awal();
    }

    return PreferensiData(
      bidang: preference.categories.toSet(),
      kota: preference.locations,
      tipeKerja: preference.workTypes.map(_workTypeLabel).toSet(),
      durasiBulan: preference.durationMonths,
    );
  }

  Preference _toPreference(PreferensiData data) {
    return Preference(
      studentId: '',
      categories: data.bidang.toList(),
      locations: data.kota,
      workTypes: data.tipeKerja.map(_workTypeValue).toList(),
      durationMonths: data.durasiBulan,
    );
  }

  String _workTypeValue(String value) {
    return value.toLowerCase();
  }

  String _workTypeLabel(String value) {
    switch (value.toLowerCase()) {
      case 'remote':
        return 'Remote';
      case 'hybrid':
        return 'Hybrid';
      case 'onsite':
        return 'Onsite';
      default:
        return value;
    }
  }

  Future<void> _loadRecommendations() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final jobRepository = context.read<JobRepository>();
      final preferenceRepository = context.read<PreferenceRepository>();
      final savedRepository = context.read<SavedJobRepository>();

      final results = await Future.wait([
        jobRepository.getRecommendedJobs(),
        preferenceRepository.getPreferences(),
        savedRepository.getSavedJobs(),
      ]);

      final jobs = results[0] as List<Job>;
      final preference = results[1] as Preference?;
      final savedIds = results[2] as List<String>;

      if (!mounted) return;

      final mappedJobs = jobs.map(_mapJob).toList();

      setState(() {
        _preference = preference;
        _preferensi = _toPreferensiData(preference);

        _tersimpan
          ..clear()
          ..addAll(savedIds);

        _semua = mappedJobs;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  _Job _mapJob(Job job) {
    final score = _calculateMatch(job, _preference);

    final companyName = job.company?.name.trim().isNotEmpty == true
        ? job.company!.name
        : 'Perusahaan';

    final daysPosted = DateTime.now()
        .difference(job.createdAt)
        .inDays;

    final remainingDays =
        job.deadline?.difference(DateTime.now()).inDays;

    final info = remainingDays != null && remainingDays >= 0
        ? _Info(
            Icons.timer_outlined,
            remainingDays == 0
                ? 'Deadline hari ini'
                : 'Sisa $remainingDays hari lagi',
            mendesak: remainingDays <= 3,
          )
        : _Info(
            Icons.history,
            'Diposting ${daysPosted < 0 ? 0 : daysPosted} hari lalu',
          );

    return _Job(
      id: job.id,
      judul: job.title,
      perusahaan: companyName,
      cocok: score,
      kategori: job.category,
      hariPosting: daysPosted < 0 ? 0 : daysPosted,
      tags: [
        _Tag(
          Icons.apartment_outlined,
          _workTypeLabel(job.workType),
        ),
        _Tag(
          Icons.location_on_outlined,
          job.location,
        ),
        _Tag(
          job.isPaid
              ? Icons.payments_outlined
              : Icons.money_off_outlined,
          job.isPaid
              ? _allowanceLabel(job.allowance)
              : 'Tidak berbayar',
        ),
        _Tag(
          Icons.calendar_today_outlined,
          '${job.durationMonths} Bulan',
        ),
      ],
      keahlian: job.qualifications.take(3).toList(),
      info: info,
    );
  }

  int _calculateMatch(Job job, Preference? preference) {
    if (preference == null) return 0;

    var score = 0;

    if (preference.categories.any(
      (category) =>
          category.trim().toLowerCase() ==
          job.category.trim().toLowerCase(),
    )) {
      score += 3;
    }

    if (preference.locations.any(
      (location) =>
          job.location.toLowerCase().contains(
            location.toLowerCase(),
          ),
    )) {
      score += 2;
    }

    if (preference.workTypes.any(
      (workType) =>
          workType.trim().toLowerCase() ==
          job.workType.trim().toLowerCase(),
    )) {
      score += 2;
    }

    if (preference.durationMonths != null &&
        preference.durationMonths == job.durationMonths) {
      score += 1;
    }

    return ((score / 8) * 100).round();
  }

  String _allowanceLabel(double? allowance) {
    if (allowance == null) return 'Berbayar';

    return 'Rp ${allowance.toStringAsFixed(0)}';
  }

  List<_Job> get _tampil {
    var hasil = List<_Job>.from(_semua);

    switch (_filterAktif) {
      case 1:
        hasil = hasil.where((job) => job.cocok >= 90).toList();
        break;
      case 2:
        hasil = hasil.where(
          (job) =>
              job.kategori.toLowerCase() == 'ui/ux design',
        ).toList();
        break;
    }

    if (_sortAktif == 0) {
      hasil.sort(
        (a, b) => b.cocok.compareTo(a.cocok),
      );
    } else {
      hasil.sort(
        (a, b) => a.hariPosting.compareTo(b.hariPosting),
      );
    }

    return hasil;
  }

  Future<void> _ubahPreferensi() async {
    if (_isSavingPreference) return;

    final hasil = await tampilkanPreferensi(
      context,
      _preferensi,
    );

    if (hasil == null || !mounted) return;

    setState(() => _isSavingPreference = true);

    try {
      final repository = context.read<PreferenceRepository>();

      final savedPreference = await repository.savePreferences(
        _toPreference(hasil),
      );

      if (!mounted) return;

      setState(() {
        _preference = savedPreference;
        _preferensi = _toPreferensiData(savedPreference);
        _semua = _semua.map((job) {
          return job;
        }).toList();
      });

      await _loadRecommendations();

      if (!mounted) return;

      _pesan('Preferensi berhasil disimpan.');
    } catch (e) {
      if (!mounted) return;

      _pesan('Gagal menyimpan preferensi: $e');
    } finally {
      if (mounted) {
        setState(() => _isSavingPreference = false);
      }
    }
  }

  Future<void> _toggleBookmark(String jobId) async {
    if (_bookmarkLoading.contains(jobId)) return;

    setState(() => _bookmarkLoading.add(jobId));

    try {
      final repository = context.read<SavedJobRepository>();

      await repository.toggleSave(jobId);

      final isSaved = await repository.isSaved(jobId);

      if (!mounted) return;

      setState(() {
        if (isSaved) {
          _tersimpan.add(jobId);
        } else {
          _tersimpan.remove(jobId);
        }
      });

      _pesan(
        isSaved
            ? 'Lowongan berhasil disimpan.'
            : 'Lowongan dihapus dari tersimpan.',
      );
    } catch (e) {
      if (!mounted) return;

      _pesan('Gagal mengubah bookmark: $e');
    } finally {
      if (mounted) {
        setState(() => _bookmarkLoading.remove(jobId));
      }
    }
  }

  void _kembali() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  void _reset() {
    setState(() {
      _filterAktif = 0;
      _sortAktif = 0;
    });
  }

  void _pesan(String teks) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(teks)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _tampil;

    return Scaffold(
      backgroundColor: _C.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadRecommendations,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: [
                    _buildBanner(),
                    const SizedBox(height: 16),
                    _buildFilter(),
                    const SizedBox(height: 14),
                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 50),
                        child: Center(
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (_error != null)
                      _buildError()
                    else ...[
                      _buildJumlahDanUrutan(data.length),
                      const SizedBox(height: 12),
                      if (data.isEmpty)
                        _buildKosong()
                      else
                        ...data.map(_buildKartu),
                      const SizedBox(height: 8),
                      _buildBantuan(),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    final avatarUrl = _currentProfile?.avatarUrl;
    final hasAvatar = avatarUrl != null &&
        avatarUrl.startsWith('http');

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
      child: Row(
        children: [
          IconButton(
            onPressed: _kembali,
            icon: const Icon(
              Icons.arrow_back,
              size: 22,
              color: _C.navy,
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Image.asset(
                'assets/image/logo.png',
                height: 28,
                errorBuilder: (context, error, stackTrace) =>
                    const Icon(
                      Icons.search,
                      size: 26,
                      color: _C.navy,
                    ),
              ),
            ),
          ),
          GestureDetector(
            onTap: _reset,
            child: const Text(
              'Reset Filter',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: _C.blue,
              ),
            ),
          ),
          const SizedBox(width: 14),
          GestureDetector(
            onTap: () async {
              await context.push('/profile');

              if (!mounted) return;

              await _loadProfile();
            },
            child: CircleAvatar(
              radius: 18,
              backgroundColor: const Color(0xFFE2E8F4),
              backgroundImage: hasAvatar
                  ? NetworkImage(avatarUrl)
                  : null,
              child: !hasAvatar
                  ? const Icon(
                      Icons.person,
                      size: 22,
                      color: _C.navy,
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _C.softBlue,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _C.softBlue2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _C.blue,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.track_changes,
                  size: 24,
                  color: _C.white,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Disesuaikan untukmu',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _C.navy,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Berdasarkan bidang, lokasi, tipe kerja, dan durasi pilihanmu.',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        height: 1.4,
                        color: _C.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _isSavingPreference ? null : _ubahPreferensi,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _C.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _C.softBlue2),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _isSavingPreference ? 'Menyimpan' : 'Ubah',
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _C.blue,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.tune,
                        size: 16,
                        color: _C.blue,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_outlined,
                      size: 16,
                      color: _C.blue,
                    ),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Relevansi berdasarkan preferensi',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: _C.blue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: _C.softBlue2,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${_semua.length} Lowongan',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _C.navy,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilter() {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _filterLabel.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final aktif = index == _filterAktif;

          final label = index == 0
              ? '${_filterLabel[0]} (${_semua.length})'
              : _filterLabel[index];

          return GestureDetector(
            onTap: () => setState(() => _filterAktif = index),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: aktif ? _C.blue : _C.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: aktif ? _C.blue : _C.border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (index == 1) ...[
                    Icon(
                      Icons.star_border,
                      size: 16,
                      color: aktif ? _C.white : _C.urgent,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: aktif
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: aktif ? _C.white : _C.navy,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildJumlahDanUrutan(int jumlah) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text.rich(
            TextSpan(
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: _C.navy,
              ),
              children: [
                const TextSpan(text: 'Menampilkan '),
                TextSpan(
                  text: '$jumlah',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const TextSpan(text: ' Lowongan'),
              ],
            ),
          ),
        ),
        PopupMenuButton<int>(
          onSelected: (value) {
            setState(() => _sortAktif = value);
          },
          color: _C.white,
          itemBuilder: (context) => List.generate(
            _sortLabel.length,
            (index) => PopupMenuItem<int>(
              value: index,
              child: Text(
                _sortLabel[index],
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  color: _C.navy,
                ),
              ),
            ),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: _C.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _C.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.sort,
                  size: 16,
                  color: _C.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(
                  _sortLabel[_sortAktif],
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _C.textSecondary,
                  ),
                ),
                const Icon(
                  Icons.arrow_drop_down,
                  size: 20,
                  color: _C.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _chip(IconData ikon, String teks) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: _C.chipGray,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            ikon,
            size: 14,
            color: _C.textSecondary,
          ),
          const SizedBox(width: 5),
          Text(
            teks,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: _C.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKartu(_Job job) {
    final disimpan = _tersimpan.contains(job.id);
    final sedangMemproses = _bookmarkLoading.contains(job.id);
    final infoWarna = job.info.mendesak
        ? _C.urgent
        : _C.textSecondary;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _C.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _C.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _C.chipGray,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _C.border),
                ),
                child: Text(
                  job.perusahaan.isNotEmpty
                      ? job.perusahaan.substring(0, 1).toUpperCase()
                      : 'P',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: _C.blue,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job.judul,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _C.navy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      job.perusahaan,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: _C.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: sedangMemproses
                    ? null
                    : () => _toggleBookmark(job.id),
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: sedangMemproses
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : Icon(
                          disimpan
                              ? Icons.bookmark
                              : Icons.bookmark_border,
                          size: 22,
                          color: disimpan
                              ? _C.blue
                              : _C.textSecondary,
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _C.softBlue2,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      job.cocok >= 90
                          ? Icons.local_fire_department_outlined
                          : Icons.thumb_up_alt_outlined,
                      size: 14,
                      color: _C.blue,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${job.cocok}% Cocok',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _C.blue,
                      ),
                    ),
                  ],
                ),
              ),
              ...job.tags.map(
                (tag) => _chip(tag.ikon, tag.teks),
              ),
            ],
          ),
          if (job.keahlian.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      size: 14,
                      color: _C.blue,
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Keahlian:',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: _C.textSecondary,
                      ),
                    ),
                  ],
                ),
                ...job.keahlian.map(
                  (keahlian) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _C.chipGray,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      keahlian,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 11,
                        color: _C.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      job.info.ikon,
                      size: 16,
                      color: infoWarna,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        job.info.teks,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: infoWarna,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 38,
                child: ElevatedButton(
                  onPressed: () => context.push('/job/${job.id}'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _C.blue,
                    foregroundColor: _C.white,
                    elevation: 0,
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Lihat Detail',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _C.white,
                        ),
                      ),
                      SizedBox(width: 6),
                      Icon(
                        Icons.arrow_forward,
                        size: 16,
                        color: _C.white,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildKosong() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Icon(
            Icons.search_off,
            size: 48,
            color: _C.textSecondary,
          ),
          SizedBox(height: 12),
          Text(
            'Lowongan tidak ditemukan',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _C.navy,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Coba ubah filter atau preferensi pencarianmu.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              color: _C.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 48,
            color: _C.textSecondary,
          ),
          const SizedBox(height: 12),
          const Text(
            'Gagal memuat rekomendasi',
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _C.navy,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _error ?? 'Terjadi kesalahan.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              color: _C.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: _loadRecommendations,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }

  Widget _buildBantuan() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _C.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _C.border),
      ),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: _C.softBlue2,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.workspace_premium_outlined,
              size: 24,
              color: _C.blue,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Masih belum menemukan yang pas?',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: _C.navy,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Lengkapi profil dan keahlianmu agar kamu dapat menemukan lowongan yang lebih sesuai.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              height: 1.5,
              color: _C.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: () => context.push('/edit-profile'),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 11,
              ),
              decoration: BoxDecoration(
                color: _C.softBlue,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _C.softBlue2),
              ),
              child: const Text(
                'Lengkapi Profil Magang',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _C.navy,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
