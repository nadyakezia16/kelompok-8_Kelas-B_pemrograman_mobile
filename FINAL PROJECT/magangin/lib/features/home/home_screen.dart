import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/job.dart';
import '../../models/profile.dart';
import '../../repositories/interfaces/auth_repository.dart';
import '../../repositories/interfaces/job_repository.dart';
import '../../repositories/interfaces/saved_job_repository.dart';
import 'detail_job_screen.dart';
import 'job_view_mapper.dart';
import 'saved_jobs_screen.dart';
import 'search_result_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  Profile? _currentProfile;
  bool _isLoadingProfile = true;

  List<Job> _recommendedJobs = [];
  List<Job> _latestJobs = [];

  Set<String> _savedJobs = {};

  bool _isLoadingJobs = true;
  bool _isLoadingSavedJobs = true;

  final TextEditingController _searchController = TextEditingController();

  static const Color background = Color(0xFFF0F5FC);
  static const Color white = Color(0xFFFFFFFF);
  static const Color navy = Color(0xFF142C50);
  static const Color blue = Color(0xFF3478D4);
  static const Color secondary = Color(0xFF5B6B85);

  static const Color locationChip = Color(0xFFF1F5F9);
  static const Color workChip = Color(0xFFE0E7FF);
  static const Color paidChip = Color(0xFFFFEDD5);

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadHomeJobs();
    _loadSavedJobs();
  }

  Future<void> _loadProfile() async {
    try {
      final authRepository = context.read<AuthRepository>();
      final profile = await authRepository.currentProfile();

      if (!mounted) return;

      setState(() {
        _currentProfile = profile;
        _isLoadingProfile = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoadingProfile = false;
      });
    }
  }

  Future<void> _loadHomeJobs() async {
    try {
      final jobRepository = context.read<JobRepository>();

      final results = await Future.wait<List<Job>>([
        jobRepository.getRecommendedJobs(),
        jobRepository.getLatestJobs(),
      ]);

      if (!mounted) return;

      setState(() {
        _recommendedJobs = results[0];
        _latestJobs = results[1];
        _isLoadingJobs = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoadingJobs = false;
      });

      _showMessage('Gagal memuat lowongan: $e');
    }
  }

  Future<void> _loadSavedJobs() async {
    try {
      final repository = context.read<SavedJobRepository>();
      final savedJobs = await repository.getSavedJobs();

      if (!mounted) return;

      setState(() {
        _savedJobs = savedJobs.toSet();
        _isLoadingSavedJobs = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoadingSavedJobs = false;
      });

      _showMessage('Gagal memuat bookmark: $e');
    }
  }

  Future<void> _toggleBookmark(Map<String, dynamic> job) async {
    if (_isLoadingSavedJobs) return;

    final String jobId = job['id'].toString();

    try {
      final repository = context.read<SavedJobRepository>();

      await repository.toggleSave(jobId);

      if (!mounted) return;

      final isSaved = await repository.isSaved(jobId);

      if (!mounted) return;

      setState(() {
        if (isSaved) {
          _savedJobs.add(jobId);
        } else {
          _savedJobs.remove(jobId);
        }
      });

      _showMessage(
        isSaved
            ? 'Lowongan berhasil disimpan.'
            : 'Lowongan dihapus dari tersimpan.',
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage('Gagal memperbarui bookmark: $e');
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Poppins')),
      ),
    );
  }

  Widget _buildCompanyLogo(String company) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: const Color(0xFFF3F6FC),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: Text(
          company.length >= 2
              ? company.substring(0, 2).toUpperCase()
              : company.toUpperCase(),
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: blue,
          ),
        ),
      ),
    );
  }

  Widget _buildChip({
    required String text,
    required Color color,
    required Color textColor,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: textColor),
            const SizedBox(width: 5),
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

  String _getPostedLabel(DateTime createdAt) {
    final difference = DateTime.now().difference(createdAt);

    if (difference.isNegative) {
      return 'Baru saja';
    }

    if (difference.inDays >= 1) {
      return '${difference.inDays} hari lalu';
    }

    if (difference.inHours >= 1) {
      return '${difference.inHours} jam lalu';
    }

    if (difference.inMinutes >= 1) {
      return '${difference.inMinutes} menit lalu';
    }

    return 'Baru saja';
  }

  // CARD REKOMENDASI MAGANG

  Widget _buildRecommendationCard(Job job) {
    final details = JobViewMapper.toDetailMap(job);
    final company = job.company?.name ?? 'Perusahaan';
    final isSaved = _savedJobs.contains(job.id);

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DetailJobScreen(job: details),
          ),
        );
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 280,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _buildCompanyLogo(company),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: navy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        company,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          color: secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _isLoadingSavedJobs
                      ? null
                      : () => _toggleBookmark(details),
                  icon: Icon(
                    isSaved ? Icons.bookmark : Icons.bookmark_border,
                    color: isSaved ? blue : navy,
                    size: 24,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 8,
              children: [
                _buildChip(
                  text: job.location,
                  color: locationChip,
                  textColor: secondary,
                  icon: Icons.location_on_outlined,
                ),
                _buildChip(
                  text: job.workType,
                  color: workChip,
                  textColor: const Color(0xFF354F9B),
                ),
                if (job.isPaid)
                  _buildChip(
                    text: 'Berbayar',
                    color: paidChip,
                    textColor: const Color(0xFF9A4D20),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // CARD LOWONGAN TERBARU

  Widget _buildJobCard(Job job) {
    final details = JobViewMapper.toDetailMap(job);
    final company = job.company?.name ?? 'Perusahaan';
    final isSaved = _savedJobs.contains(job.id);
    final posted = _getPostedLabel(job.createdAt);

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DetailJobScreen(job: details),
          ),
        );
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildCompanyLogo(company),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: navy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        company,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          color: secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _isLoadingSavedJobs
                      ? null
                      : () => _toggleBookmark(details),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  icon: Icon(
                    isSaved ? Icons.bookmark : Icons.bookmark_border,
                    color: isSaved ? blue : navy,
                    size: 24,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _buildChip(
                        text: job.location,
                        color: locationChip,
                        textColor: secondary,
                      ),
                      _buildChip(
                        text: job.workType,
                        color: workChip,
                        textColor: const Color(0xFF354F9B),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  posted,
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    color: secondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // HEADER

  Widget _buildHeader() {
    return Container(
      color: background,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          Image.asset(
            'assets/image/logo.png',
            width: 48,
            height: 42,
            fit: BoxFit.contain,
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Home',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: navy,
              ),
            ),
          ),
          IconButton(
            onPressed: () {
              context.push('/notifications');
            },
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_none, size: 25, color: navy),
                Positioned(
                  right: -1,
                  top: -1,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: blue,
                      shape: BoxShape.circle,
                      border: Border.all(color: background, width: 1.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: () async {
              await context.push('/profile');

              if (mounted) {
                _loadProfile();
              }
            },
            child: CircleAvatar(
              radius: 23,
              backgroundColor: const Color(0xFFE2E8F4),
              backgroundImage:
                  _currentProfile?.avatarUrl != null &&
                      _currentProfile!.avatarUrl!.startsWith('http')
                  ? NetworkImage(_currentProfile!.avatarUrl!)
                  : null,
              child:
                  _currentProfile?.avatarUrl == null ||
                      !_currentProfile!.avatarUrl!.startsWith('http')
                  ? const Icon(Icons.person, size: 28, color: secondary)
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  // GREETING

  Widget _buildGreeting() {
    final String userName =
        _currentProfile?.fullName.split(' ').first ?? 'Pengguna';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Selamat datang,',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    color: secondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _isLoadingProfile ? 'Hello...' : 'Hello $userName 👋',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: navy,
                  ),
                ),
              ],
            ),
          ),
          CircleAvatar(
            radius: 31,
            backgroundColor: const Color(0xFFE2E8F4),
            backgroundImage:
                _currentProfile?.avatarUrl != null &&
                    _currentProfile!.avatarUrl!.startsWith('http')
                ? NetworkImage(_currentProfile!.avatarUrl!)
                : null,
            child:
                _currentProfile?.avatarUrl == null ||
                    !_currentProfile!.avatarUrl!.startsWith('http')
                ? const Icon(Icons.person, size: 38, color: secondary)
                : null,
          ),
        ],
      ),
    );
  }

  // SEARCH

  Widget _buildSearch() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 58,
              decoration: BoxDecoration(
                color: white,
                borderRadius: BorderRadius.circular(18),
              ),
              child: TextField(
                controller: _searchController,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  color: navy,
                ),
                decoration: const InputDecoration(
                  hintText: 'Cari posisi atau perusahaan',
                  hintStyle: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    color: secondary,
                  ),
                  prefixIcon: Icon(Icons.search, size: 24, color: secondary),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 18),
                ),
                onSubmitted: (value) async {
                  if (value.trim().isEmpty) return;

                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SearchResultScreen(query: value),
                    ),
                  );

                  if (!mounted) return;

                  setState(() {});
                },
              ),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 58,
            height: 58,
            child: ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        const SearchResultScreen(openFilterOnLoad: true),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: blue,
                foregroundColor: white,
                elevation: 3,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: const Icon(Icons.tune, size: 25, color: white),
            ),
          ),
        ],
      ),
    );
  }

  // SECTION REKOMENDASI
  Widget _buildRecommendationSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Expanded(
                child: Text(
                  'Rekomendasi magang untuk saya',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: navy,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {
                  context.push('/recommendations');
                },
                child: const Text(
                  'Lihat semua',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: blue,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_isLoadingJobs)
          const SizedBox(
            height: 120,
            child: Center(child: CircularProgressIndicator(color: blue)),
          )
        else if (_recommendedJobs.isEmpty)
          const SizedBox(
            height: 60,
            child: Center(
              child: Text(
                'Belum ada rekomendasi magang.',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: secondary,
                ),
              ),
            ),
          )
        else
          // Tinggi mengikuti isi kartu terpanjang (tidak dikunci lagi)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int i = 0; i < _recommendedJobs.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    _buildRecommendationCard(_recommendedJobs[i]),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  // SECTION LOWONGAN TERBARU
  Widget _buildLatestJobs() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Lowongan terbaru',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: navy,
                ),
              ),
              const Text(
                'Diperbarui hari ini',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isLoadingJobs)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(color: blue),
              ),
            )
          else if (_latestJobs.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'Belum ada lowongan terbaru.',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    color: secondary,
                  ),
                ),
              ),
            )
          else
            ..._latestJobs.map(
              (job) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _buildJobCard(job),
              ),
            ),
        ],
      ),
    );
  }

  // BOTTOM NAVIGATION

  Widget _buildBottomNavigation() {
    final items = [
      const _NavItem(
        icon: Icons.home_outlined,
        activeIcon: Icons.home,
        label: 'Home',
      ),
      const _NavItem(
        icon: Icons.bookmark_border,
        activeIcon: Icons.bookmark,
        label: 'Tersimpan',
      ),
      const _NavItem(
        icon: Icons.work_outline,
        activeIcon: Icons.work,
        label: 'Lamaran',
      ),
      const _NavItem(
        icon: Icons.person_outline,
        activeIcon: Icons.person,
        label: 'Profil',
      ),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: white,
        border: Border(top: BorderSide(color: Color(0xFFE2E8F4), width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final isSelected = _selectedIndex == index;

              return Expanded(
                child: InkWell(
                  onTap: () async {
                    if (index == 0) {
                      setState(() {
                        _selectedIndex = 0;
                      });
                      return;
                    }

                    if (index == 1) {
                      setState(() {
                        _selectedIndex = 1;
                      });

                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const SavedJobsScreen(),
                        ),
                      );

                      if (!mounted) return;

                      await _loadSavedJobs();

                      if (!mounted) return;

                      setState(() {
                        _selectedIndex = 0;
                      });
                      return;
                    }

                    if (index == 2) {
                      await context.push('/applications');

                      if (!mounted) return;

                      setState(() {
                        _selectedIndex = 0;
                      });
                      return;
                    }

                    if (index == 3) {
                      await context.push('/profile');

                      if (!mounted) return;

                      setState(() {
                        _selectedIndex = 0;
                      });
                      return;
                    }
                  },
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isSelected ? item.activeIcon : item.icon,
                        size: 24,
                        color: isSelected ? blue : secondary,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.label,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: isSelected ? blue : secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  // BUILD

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(66),
        child: SafeArea(bottom: false, child: _buildHeader()),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildGreeting(),
            _buildSearch(),
            const SizedBox(height: 32),
            _buildRecommendationSection(),
            const SizedBox(height: 28),
            _buildLatestJobs(),
            const SizedBox(height: 30),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNavigation(),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}
