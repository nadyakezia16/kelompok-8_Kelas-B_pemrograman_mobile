import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/utils/job_search_matcher.dart';
import '../../models/job.dart';
import '../../repositories/interfaces/job_repository.dart';
import 'detail_job_screen.dart';
import 'job_view_mapper.dart';
import 'saved_jobs_screen.dart';


class SearchResultScreen extends StatefulWidget {
  final String query;
  final bool openFilterOnLoad;
  final bool showAllJobs;

  const SearchResultScreen({
    super.key,
    this.query = '',
    this.openFilterOnLoad = false,
    this.showAllJobs = false,
  });

  @override
  State<SearchResultScreen> createState() =>
      _SearchResultScreenState();
}

class _SearchResultScreenState
    extends State<SearchResultScreen> {
  late final TextEditingController _searchController =
  TextEditingController(text: widget.query);

  bool _onlyPaid = false;

  final Set<String> _selectedFields = {};
  final Set<String> _selectedLocations = {};
  final Set<String> _selectedWorkTypes = {};
  final Set<String> _selectedDurations = {};

  Set<String> _appliedFields = {};
  Set<String> _appliedLocations = {};
  Set<String> _appliedWorkTypes = {};
  Set<String> _appliedDurations = {};
  bool _appliedOnlyPaid = false;

  static const Color background = Color(0xFFF0F5FC);
  static const Color white = Color(0xFFFFFFFF);
  static const Color navy = Color(0xFF142C50);
  static const Color blue = Color(0xFF3478D4);
  static const Color secondary = Color(0xFF5B6B85);
  static const Color borderColor = Color(0xFFE2E8F4);
  static const Color activeFilterBg = Color(0xFFEBF2FE);
  static const Color locationChip = Color(0xFFF1F5F9);
  static const Color workChip = Color(0xFFE0E7FF);
  static const Color paidChip = Color(0xFFFFEDD5);

  List<Job> _jobs = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();

    _loadJobs();

    if (widget.openFilterOnLoad) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _showFilterModal();
        }
      });
    }
  }

  Future<void> _loadJobs() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final jobRepository = context.read<JobRepository>();
      final jobs = await jobRepository.searchJobs();

      if (!mounted) return;

      setState(() {
        _jobs = jobs;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = 'Gagal memuat lowongan. Silakan coba lagi.';
      });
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
        content: Text(
          message,
          style: const TextStyle(fontFamily: 'Poppins'),
        ),
      ),
    );
  }

  String _workTypeLabel(String value) {
    switch (value.trim().toLowerCase()) {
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

  List<Job> get _filteredJobs {
    return _jobs.where((job) {
      return JobSearchMatcher.matchesAll(
        job: job,
        query: _searchController.text,
        fields: _appliedFields,
        locations: _appliedLocations,
        workTypes: _appliedWorkTypes,
        durations: _appliedDurations,
        onlyPaid: _appliedOnlyPaid,
      );
    }).toList();
  }

  int get _activeFilterCount {
    return _appliedFields.length +
        _appliedLocations.length +
        _appliedWorkTypes.length +
        _appliedDurations.length +
        (_appliedOnlyPaid ? 1 : 0);
  }

  // HEADER
  Widget _buildHeader() {
    return Container(
      color: white,
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 8,
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () {
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                }
              },
              borderRadius: BorderRadius.circular(8),
              child: Row(
                children: [
                  Image.asset(
                    'assets/image/logo.png',
                    width: 40,
                    height: 40,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Home',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: navy,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // NOTIFICATION
          IconButton(
            onPressed: () {
              context.push('/notifications');
            },
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(
              minWidth: 32,
              minHeight: 32,
            ),
            icon: const Icon(
              Icons.notifications_none,
              color: navy,
              size: 24,
            ),
          ),

          const SizedBox(width: 8),

          // PROFILE
          const CircleAvatar(
            radius: 21,
            backgroundColor: borderColor,
            child: Icon(
              Icons.person,
              size: 26,
              color: secondary,
            ),
          ),
        ],
      ),
    );
  }

  // SEARCH BAR
  Widget _buildSearch() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                color: white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: TextField(
                controller: _searchController,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: navy,
                ),
                decoration: InputDecoration(
                  hintText: 'Cari posisi atau perusahaan',
                  hintStyle: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    color: secondary,
                  ),
                  prefixIcon: const Icon(
                    Icons.search,
                    size: 22,
                    color: navy,
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                    onPressed: () {
                      setState(() {
                        _searchController.clear();
                      });
                    },
                    icon: const Icon(
                      Icons.close,
                      size: 18,
                      color: secondary,
                    ),
                  )
                      : null,
                  border: InputBorder.none,
                  contentPadding:
                  const EdgeInsets.symmetric(vertical: 14),
                ),
                onChanged: (value) {
                  setState(() {});
                },
                onSubmitted: (value) {
                  setState(() {});
                },
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 52,
            height: 52,
            child: ElevatedButton(
              onPressed: _showFilterModal,
              style: ElevatedButton.styleFrom(
                backgroundColor: blue,
                foregroundColor: white,
                elevation: 0,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Icon(
                Icons.tune,
                size: 22,
                color: white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // CHIP LOWONGAN
  Widget _buildChip({
    required String text,
    required Color color,
    required Color textColor,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: textColor),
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

  // FILTER INFORMATION
  Widget _buildFilterInfo() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${_filteredJobs.length} lowongan ditemukan',
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: secondary,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: activeFilterBg,
              borderRadius: BorderRadius.circular(30),
            ),
            child: Text(
              '$_activeFilterCount Filter Aktif',
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: blue,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // JOB CARD
  Widget _buildJobCard(Job job) {
    final details = JobViewMapper.toDetailMap(job);
    final String position = job.title;
    final String company = job.company?.name.trim().isNotEmpty == true
        ? job.company!.name
        : 'Perusahaan';

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => DetailJobScreen(
              job: details,
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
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
                    color: const Color(0xFFEBF2FE),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Text(
                      company.length >= 2
                          ? company.substring(0, 2).toUpperCase()
                          : company.toUpperCase(),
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
                      const SizedBox(height: 3),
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
                  onPressed: () {
                    context.push('/notifications');
                  },
                  icon: const Icon(
                    Icons.notifications_none,
                    color: navy,
                    size: 24,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _buildChip(
                  text: job.location,
                  color: locationChip,
                  textColor: secondary,
                  icon: Icons.location_on_outlined,
                ),
                _buildChip(
                  text: _workTypeLabel(job.workType),
                  color: workChip,
                  textColor: const Color(0xFF354F9B),
                ),
                if (job.isPaid)
                  _buildChip(
                    text: 'Berbayar',
                    color: paidChip,
                    textColor: const Color(0xFF9A3412),
                    icon: Icons.payments_outlined,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 28,
      ),
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Container(
            width: 66,
            height: 66,
            decoration: const BoxDecoration(
              color: Color(0xFFDCE7F9),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.search_off,
              size: 30,
              color: navy,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Lowongan tidak ditemukan',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: navy,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Coba ubah kata kunci atau filter pencarian '
            'untuk menemukan lowongan yang sesuai.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              color: secondary,
            ),
          ),
          if (_activeFilterCount > 0 ||
              _searchController.text.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 42,
              child: ElevatedButton(
                onPressed: _resetAllFilters,
                style: ElevatedButton.styleFrom(
                  backgroundColor: blue,
                  foregroundColor: white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Atur Ulang Filter',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _resetAllFilters() {
    setState(() {
      _searchController.clear();

      _selectedFields.clear();
      _selectedLocations.clear();
      _selectedWorkTypes.clear();
      _selectedDurations.clear();
      _onlyPaid = false;

      _appliedFields.clear();
      _appliedLocations.clear();
      _appliedWorkTypes.clear();
      _appliedDurations.clear();
      _appliedOnlyPaid = false;
    });

    _showMessage('Filter berhasil diatur ulang.');
  }

  // FILTER MODAL
  void _showFilterModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            Widget filterChip(
                String label,
                Set<String> selectedItems,
                ) {
              final isSelected = selectedItems.contains(label);

              return GestureDetector(
                onTap: () {
                  setModalState(() {
                    if (isSelected) {
                      selectedItems.remove(label);
                    } else {
                      selectedItems.add(label);
                    }
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? blue
                        : const Color(0xFFF0F3FA),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: isSelected ? white : secondary,
                    ),
                  ),
                ),
              );
            }

            Widget filterSection(
                String title,
                List<Widget> chips,
                ) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: navy,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: chips,
                  ),
                  const SizedBox(height: 26),
                ],
              );
            }

            return Container(
              height: MediaQuery.of(context).size.height * 0.88,
              decoration: const BoxDecoration(
                color: white,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),

                  // MODAL HEADER
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      24, 20, 24, 12,
                    ),
                    child: Row(
                      mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Filter Lowongan',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: navy,
                          ),
                        ),
                        GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            width: 52,
                            height: 52,
                            decoration: const BoxDecoration(
                              color: Color(0xFFF0F3FA),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              color: secondary,
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // FILTER CONTENT
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                      ),
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          filterSection(
                            'Bidang',
                            [
                              filterChip(
                                'UI/UX Design',
                                _selectedFields,
                              ),
                              filterChip(
                                'Software Engineering',
                                _selectedFields,
                              ),
                              filterChip(
                                'Marketing',
                                _selectedFields,
                              ),
                              filterChip(
                                'Data',
                                _selectedFields,
                              ),
                              filterChip(
                                'Bisnis',
                                _selectedFields,
                              ),
                            ],
                          ),
                          filterSection(
                            'Lokasi',
                            [
                              filterChip(
                                'Jakarta',
                                _selectedLocations,
                              ),
                              filterChip(
                                'Bandung',
                                _selectedLocations,
                              ),
                              filterChip(
                                'Yogyakarta',
                                _selectedLocations,
                              ),
                              filterChip(
                                'Surabaya',
                                _selectedLocations,
                              ),
                            ],
                          ),
                          filterSection(
                            'Tipe Kerja',
                            [
                              filterChip(
                                'Onsite',
                                _selectedWorkTypes,
                              ),
                              filterChip(
                                'Remote',
                                _selectedWorkTypes,
                              ),
                              filterChip(
                                'Hybrid',
                                _selectedWorkTypes,
                              ),
                            ],
                          ),
                          filterSection(
                            'Durasi',
                            [
                              filterChip(
                                '3 bulan',
                                _selectedDurations,
                              ),
                              filterChip(
                                '4 bulan',
                                _selectedDurations,
                              ),
                              filterChip(
                                '6 bulan',
                                _selectedDurations,
                              ),
                            ],
                          ),

                          // PAID SWITCH
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0F3FA),
                              borderRadius:
                              BorderRadius.circular(18),
                            ),
                            child: Row(
                              children: [
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Hanya yang Berbayar',
                                        style: TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 14,
                                          fontWeight:
                                          FontWeight.w600,
                                          color: navy,
                                        ),
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        'Berbayar (dengan uang saku)',
                                        style: TextStyle(
                                          fontFamily: 'Poppins',
                                          fontSize: 12,
                                          color: secondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: _onlyPaid,
                                  activeThumbColor: white,
                                  activeTrackColor: blue,
                                  inactiveThumbColor: white,
                                  inactiveTrackColor:
                                  const Color(0xFFCBD5E1),
                                  onChanged: (value) {
                                    setModalState(() {
                                      _onlyPaid = value;
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),

                  // BUTTONS
                  Container(
                    padding: const EdgeInsets.fromLTRB(
                      24, 16, 24, 24,
                    ),
                    color: white,
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              setModalState(() {
                                _selectedFields.clear();
                                _selectedLocations.clear();
                                _selectedWorkTypes.clear();
                                _selectedDurations.clear();
                                _onlyPaid = false;
                              });
                            },
                            style: OutlinedButton.styleFrom(
                              backgroundColor:
                              const Color(0xFFF0F3FA),
                              side: const BorderSide(
                                color: navy,
                              ),
                              padding:
                              const EdgeInsets.symmetric(
                                vertical: 16,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text(
                              'Reset',
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: secondary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: () {
                              setState(() {
                                _appliedFields =
                                    Set.from(_selectedFields);
                                _appliedLocations =
                                    Set.from(_selectedLocations);
                                _appliedWorkTypes =
                                    Set.from(_selectedWorkTypes);
                                _appliedDurations =
                                    Set.from(_selectedDurations);
                                _appliedOnlyPaid = _onlyPaid;
                              });

                              Navigator.pop(context);
                              _showMessage(
                                'Filter berhasil diterapkan.',
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: blue,
                              foregroundColor: white,
                              padding:
                              const EdgeInsets.symmetric(
                                vertical: 16,
                              ),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text(
                              'Terapkan Filter',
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
                ],
              ),
            );
          },
        );
      },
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
            color: borderColor,
            width: 0.5,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: List.generate(items.length, (index) {
              final item = items[index];
              final isSelected = index == 0;

              return Expanded(
                child: InkWell(
                  onTap: () {
                    // Kembali ke Home
                    if (index == 0) {
                      if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      }
                      return;
                    }

                    // Buka halaman Tersimpan
                    if (index == 1) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                          const SavedJobsScreen(),
                        ),
                      );
                      return;
                    }

                    // Halaman lainnya belum tersedia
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
                        size: 23,
                        color: isSelected
                            ? blue
                            : secondary,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.label,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: isSelected
                              ? blue
                              : secondary,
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

  @override
  Widget build(BuildContext context) {
    final jobs = _filteredJobs;

    return Scaffold(
      backgroundColor: background,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(62),//
        child: SafeArea(
          bottom: false,
          child: _buildHeader(),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadJobs,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              _buildSearch(),
              const SizedBox(height: 18),
              _buildFilterInfo(),
              const SizedBox(height: 16),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(
                          child: CircularProgressIndicator(color: blue),
                        ),
                      )
                    else if (_errorMessage != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 40,
                              color: secondary,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _errorMessage!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 14,
                                color: navy,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: _loadJobs,
                              child: const Text('Coba Lagi'),
                            ),
                          ],
                        ),
                      )
                    else if (jobs.isEmpty)
                      _buildEmptyState()
                    else
                      ...jobs.map((job) {
                        return Padding(
                          padding: const EdgeInsets.only(
                            bottom: 12,
                          ),
                          child: _buildJobCard(job),
                        );
                      }),
                  ],
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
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
