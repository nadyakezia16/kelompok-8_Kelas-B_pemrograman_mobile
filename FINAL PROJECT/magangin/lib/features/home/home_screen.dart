
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../repositories/interfaces/auth_repository.dart';
import '../../models/profile.dart';
import 'search_result_screen.dart';
import 'detail_job_screen.dart';
import 'saved_jobs_store.dart';
import 'saved_jobs_screen.dart';
import 'package:go_router/go_router.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  Profile? _currentProfile;
  bool _isLoadingProfile = true;

  final Set<int> _savedJobs = {};

  final TextEditingController _searchController =
  TextEditingController();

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
  }

  Future<void> _loadProfile() async {
    try {
      final authRepository = Provider.of<AuthRepository>(
        context,
        listen: false,
      );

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

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // BOOKMARK
  void _toggleBookmark(Map<String, dynamic> job) {
    final int jobId = job['id'];

    SavedJobsStore.toggle(job);

    setState(() {
      if (SavedJobsStore.isSaved(jobId)) {
        _savedJobs.add(jobId);
      } else {
        _savedJobs.remove(jobId);
      }
    });

    _showMessage(
      SavedJobsStore.isSaved(jobId)
          ? 'Lowongan berhasil disimpan.'
          : 'Lowongan dihapus dari tersimpan.',
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontFamily: 'Poppins'),
        ),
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
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 16,
              color: textColor,
            ),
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

  // CARD REKOMENDASI MAGANG
  Widget _buildRecommendationCard() {
    final Map<String, dynamic> job = {
      'id': 0,
      'position': 'UI/UX Designer Intern',
      'company': 'PT Kreasi Digital Nusantara',
      'location': 'Jakarta Selatan',
      'workType': 'Hybrid',
      'paid': true,
      'duration': '6 bulan',
      'allowance': 'Rp 2.500.000/bulan',
      'industry': 'Teknologi',
      'deadline': '15 Desember 2026',
      'description':
      'Membantu tim desain dalam merancang tampilan '
          'dan pengalaman pengguna aplikasi serta website. '
          'Peserta magang akan terlibat dalam proses riset '
          'pengguna, pembuatan wireframe, prototype, dan '
          'pengembangan desain antarmuka.',
      'qualifications': [
        'Mahasiswa aktif jurusan desain atau informatika.',
        'Memahami dasar UI/UX Design.',
        'Mampu menggunakan Figma.',
        'Memiliki kreativitas dan kemauan belajar.',
      ],
      'benefits': [
        'Uang saku Rp 2.500.000 per bulan.',
        'Mentoring dari UI/UX Designer.',
        'Pengalaman mengerjakan proyek nyata.',
        'Sertifikat magang.',
      ],
      'companyDescription':
      'PT Kreasi Digital Nusantara merupakan perusahaan '
          'yang bergerak di bidang pengembangan produk '
          'digital dan layanan teknologi.',
    };

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DetailJobScreen(job: job),
          ),
        );
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 350,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _buildCompanyLogo('PT'),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'UI/UX Designer Intern',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: navy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'PT Kreasi Digital Nusantara',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          color: secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _toggleBookmark(job),
                  icon: Icon(
                    SavedJobsStore.isSaved(job['id'])
                        ? Icons.bookmark
                        : Icons.bookmark_border,
                    color: SavedJobsStore.isSaved(job['id'])
                        ? blue
                        : navy,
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
                  text: 'Jakarta Selatan',
                  color: locationChip,
                  textColor: secondary,
                  icon: Icons.location_on_outlined,
                ),
                _buildChip(
                  text: 'Hybrid',
                  color: workChip,
                  textColor: const Color(0xFF354F9B),
                ),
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
  Widget _buildJobCard({
    required int id,
    required String position,
    required String company,
    required String location,
    required String workType,
    required String posted,
    required Map<String, dynamic> details,
  }) {
    final Map<String, dynamic> job = {
      'id': id,
      'position': position,
      'company': company,
      'location': location,
      'workType': workType,
      ...details,
    };

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DetailJobScreen(job: job),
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
                        position,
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
                  onPressed: () => _toggleBookmark(job),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  icon: Icon(
                    SavedJobsStore.isSaved(id)
                        ? Icons.bookmark
                        : Icons.bookmark_border,
                    color: SavedJobsStore.isSaved(id)
                        ? blue
                        : navy,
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
                        text: location,
                        color: locationChip,
                        textColor: secondary,
                      ),
                      _buildChip(
                        text: workType,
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
      color: white,
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 12,
      ),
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
            icon: const Icon(
              Icons.notifications_none,
              size: 25,
              color: navy,
            ),
          ),
          const SizedBox(width: 12),
          const CircleAvatar(
            radius: 23,
            backgroundColor: Color(0xFFE2E8F4),
            child: Icon(
              Icons.person,
              size: 28,
              color: secondary,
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
                  _isLoadingProfile
                      ? 'Hello...'
                      : 'Hello $userName 👋',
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
          Stack(
            children: [
              const CircleAvatar(
                radius: 31,
                backgroundColor: Color(0xFFE2E8F4),
                child: Icon(
                  Icons.person,
                  size: 38,
                  color: secondary,
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 15,
                  height: 15,
                  decoration: BoxDecoration(
                    color: blue,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: white,
                      width: 2,
                    ),
                  ),
                ),
              ),
            ],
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
                  prefixIcon: Icon(
                    Icons.search,
                    size: 24,
                    color: secondary,
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    vertical: 18,
                  ),
                ),
                onSubmitted: (value) async {
                  if (value.trim().isEmpty) return;

                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SearchResultScreen(
                        query: value,
                      ),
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
                    builder: (context) => const SearchResultScreen(
                      openFilterOnLoad: true,
                    ),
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
              child: const Icon(
                Icons.tune,
                size: 25,
                color: white,
              ),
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
        SizedBox(
          height: 190,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(
              left: 20,
              right: 20,
            ),
            children: [
              _buildRecommendationCard(),
            ],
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

          _buildJobCard(
            id: 1,
            position: 'Frontend Developer Intern',
            company: 'GoTech Indonesia',
            location: 'Jakarta Pusat',
            workType: 'WFO',
            posted: '2 hari lalu',
            details: {
              'paid': true,
              'duration': '3 bulan',
              'allowance': 'Rp 2.000.000/bulan',
              'industry': 'Teknologi',
              'deadline': '15 Desember 2026',
              'description':
              'Membantu tim developer mengembangkan '
                  'antarmuka website menggunakan teknologi '
                  'frontend modern.',
              'qualifications': [
                'Mahasiswa aktif jurusan Informatika atau sejenis.',
                'Memahami HTML, CSS, dan JavaScript.',
                'Memahami dasar Git.',
                'Mampu bekerja dalam tim.',
              ],
              'benefits': [
                'Uang saku Rp 2.000.000/bulan.',
                'Mentoring developer.',
                'Pengalaman proyek nyata.',
                'Sertifikat magang.',
              ],
              'companyDescription':
              'GoTech Indonesia merupakan perusahaan '
                  'teknologi yang berfokus pada pengembangan '
                  'produk digital.',
            },
          ),

          const SizedBox(height: 16),

          _buildJobCard(
            id: 2,
            position: 'Social Media Intern',
            company: 'RuangBelajar',
            location: 'Yogyakarta',
            workType: 'Hybrid',
            posted: '3 hari lalu',
            details: {
              'paid': true,
              'duration': '4 bulan',
              'allowance': 'Rp 1.500.000/bulan',
              'industry': 'Edukasi',
              'deadline': '20 Desember 2026',
              'description':
              'Membantu tim marketing mengelola media '
                  'sosial, membuat konten kreatif, menyusun '
                  'kalender konten, dan menganalisis performa '
                  'kampanye digital.',
              'qualifications': [
                'Mahasiswa aktif semua jurusan.',
                'Tertarik pada media sosial dan content creation.',
                'Mampu menggunakan Canva.',
                'Memahami dasar copywriting.',
              ],
              'benefits': [
                'Uang saku Rp 1.500.000/bulan.',
                'Pengalaman mengelola media sosial.',
                'Mentoring tim digital marketing.',
                'Jam kerja fleksibel.',
              ],
              'companyDescription':
              'RuangBelajar merupakan perusahaan di bidang '
                  'pendidikan digital yang menyediakan layanan '
                  'pembelajaran bagi pelajar.',
            },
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
        border: Border(
          top: BorderSide(
            color: Color(0xFFE2E8F4),
            width: 0.5,
          ),
        ),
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
                          builder: (context) =>
                          const SavedJobsScreen(),
                        ),
                      );

                      if (!mounted) return;

                      setState(() {
                        _selectedIndex = 0;
                      });
                      return;
                    }

                    _showMessage(
                      '${item.label} belum tersedia.',
                    );
                  },
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isSelected
                            ? item.activeIcon
                            : item.icon,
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
        child: SafeArea(
          bottom: false,
          child: _buildHeader(),
        ),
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
