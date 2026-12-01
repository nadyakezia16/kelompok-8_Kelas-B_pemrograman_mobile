import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';

import '../../models/job.dart';
import '../../repositories/interfaces/job_repository.dart';
import '../../repositories/interfaces/saved_job_repository.dart';
import '../../models/profile.dart';
import '../../repositories/interfaces/auth_repository.dart';
import 'detail_job_screen.dart';
import 'job_view_mapper.dart';

class SavedJobsScreen extends StatefulWidget {
  const SavedJobsScreen({super.key});

  @override
  State<SavedJobsScreen> createState() => _SavedJobsScreenState();
}

Profile? _currentProfile;

class _SavedJobsScreenState extends State<SavedJobsScreen> {
  final int _selectedIndex = 1;
  bool _isLoading = true;

  List<Map<String, dynamic>> _savedJobs = [];

  static const Color background = Color(0xFFF0F5FC);
  static const Color white = Color(0xFFFFFFFF);
  static const Color navy = Color(0xFF142C50);
  static const Color blue = Color(0xFF3478D4);
  static const Color secondary = Color(0xFF5B6B85);
  static const Color borderColor = Color(0xFFE2E8F0);

  static const Color locationChip = Color(0xFFF1F5F9);
  static const Color workChip = Color(0xFFEBF2FE);
  static const Color paidChip = Color(0xFFFFEDD5);

  @override
  void initState() {
    super.initState();
    _loadSavedJobs();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile = await context.read<AuthRepository>().currentProfile();

      if (!mounted) return;

      setState(() {
        _currentProfile = profile;
      });
    } catch (e) {
      // Pertahankan avatar default jika profil gagal dimuat.
    }
  }

  Future<void> _loadSavedJobs() async {
    try {
      final savedRepository = context.read<SavedJobRepository>();
      final jobRepository = context.read<JobRepository>();

      final savedIds = await savedRepository.getSavedJobs();

      final results = await Future.wait(
        savedIds.map((id) => jobRepository.getJob(id)),
      );

      final jobs = results.whereType<Job>().toList();

      if (!mounted) return;

      setState(() {
        _savedJobs = jobs
            .map((job) => JobViewMapper.toDetailMap(job))
            .toList();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage('Gagal memuat lowongan tersimpan: $e');
    }
  }

  Future<void> _removeJob(String id) async {
    try {
      await context.read<SavedJobRepository>().toggleSave(id);

      if (!mounted) return;

      await _loadSavedJobs();

      if (!mounted) return;

      _showMessage('Lowongan dihapus dari tersimpan.');
    } catch (e) {
      if (!mounted) return;

      _showMessage('Gagal menghapus lowongan: $e');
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
      color: background,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        children: [
          Image.asset(
            'assets/image/logo.png',
            width: 40,
            height: 40,
            fit: BoxFit.contain,
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Tersimpan',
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
              color: navy,
              size: 23,
            ),
          ),
          const SizedBox(width: 4),
          InkWell(
            onTap: () async {
              await context.push('/profile');
              if (mounted) {
                _loadProfile();
              }
            },
            borderRadius: BorderRadius.circular(30),
            child: CircleAvatar(
              radius: 19,
              backgroundColor: const Color(0xFFE2E8F0),
              backgroundImage: _currentProfile?.avatarUrl != null &&
                      _currentProfile!.avatarUrl!.startsWith('http')
                  ? NetworkImage(_currentProfile!.avatarUrl!)
                  : null,
              child: _currentProfile?.avatarUrl == null ||
                      !_currentProfile!.avatarUrl!.startsWith('http')
                  ? const Icon(Icons.person, size: 22, color: secondary)
                  : null,
            ),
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
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: textColor),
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

  // CARD LOWONGAN

  Widget _buildJobCard(Map<String, dynamic> job) {
    final companyName = job['company']?.toString() ?? 'Perusahaan';
    final jobId = job['id']?.toString() ?? '';

    return InkWell(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DetailJobScreen(job: job),
          ),
        );

        if (mounted) {
          await _loadSavedJobs();
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEBF2FE),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Center(
                    child: Text(
                      companyName.isNotEmpty
                          ? companyName.substring(0, 1).toUpperCase()
                          : 'P',
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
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
                        job['position']?.toString() ?? 'Lowongan Magang',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: navy,
                        ),
                      ),
                      Text(
                        companyName,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: jobId.isEmpty ? null : () => _removeJob(jobId),
                  icon: const Icon(
                    Icons.bookmark,
                    color: blue,
                    size: 22,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: [
                _buildChip(
                  text: job['location']?.toString() ?? 'Lokasi belum ditentukan',
                  color: locationChip,
                  textColor: secondary,
                  icon: Icons.location_on_outlined,
                ),
                _buildChip(
                  text: job['workType']?.toString() ?? 'Belum ditentukan',
                  color: workChip,
                  textColor: const Color(0xFF354F9B),
                ),
                if (job['paid'] == true)
                  _buildChip(
                    text: 'Berbayar',
                    color: paidChip,
                    textColor: const Color(0xFF9A4D20),
                    icon: Icons.payments_outlined,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // EMPTY STATE

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          const Icon(Icons.bookmark_border, size: 65, color: blue),
          const SizedBox(height: 18),
          const Text(
            'Belum ada lowongan tersimpan',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: navy,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Temukan posisi magang yang menarik dan '
                'ketuk ikon bookmark untuk menyimpannya '
                'agar mudah ditemukan nanti.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              color: secondary,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: blue,
                foregroundColor: white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Eksplor Lowongan',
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
        border: Border(top: BorderSide(color: borderColor, width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final isSelected = _selectedIndex == index;

              return Expanded(
                child: InkWell(
                  onTap: () {
                    if (index == 0) {
                      Navigator.pop(context);
                    } else if (index == 1) {
                      return;
                    } else if (index == 2) {
                      context.push('/applications');
                    } else if (index == 3) {
                      context.push('/profile');
                    }
                  },
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isSelected ? item.activeIcon : item.icon,
                        size: 23,
                        color: isSelected ? blue : secondary,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.label,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w500,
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
        preferredSize: const Size.fromHeight(62),
        child: SafeArea(bottom: false, child: _buildHeader()),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Lowongan Tersimpan',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: navy,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Simpan peluang magang favoritmu dan '
                  'lamar kapan saja.',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: secondary,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFDCE7F9),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Text(
                '${_savedJobs.length} Tersimpan',
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: blue,
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (_isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(30),
                  child: CircularProgressIndicator(color: blue),
                ),
              )
            else if (_savedJobs.isEmpty)
              _buildEmptyState()
            else
              ..._savedJobs.map(
                    (job) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _buildJobCard(job),
                ),
              ),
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
