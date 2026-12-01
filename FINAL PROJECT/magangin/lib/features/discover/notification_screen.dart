import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class _C {
  static const background = Color(0xFFF0F5FC);
  static const white = Color(0xFFFFFFFF);
  static const navy = Color(0xFF142C50);
  static const blue = Color(0xFF3478D4);
  static const textSecondary = Color(0xFF5B6B85);
  static const border = Color(0xFFE2E8F0);
}

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() =>
      _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  final List<String> _filterLabel = [
    'Semua',
    'Lamaran',
    'Informasi',
    'Aktivitas',
  ];

  int _filterAktif = 0;

  void _kembali() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  void _jelajahiLowongan() {
    context.go('/search');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _C.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildFilter(),
            Expanded(
              child: _buildKosong(),
            ),
          ],
        ),
      ),
    );
  }

  // Header halaman
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
      decoration: const BoxDecoration(
        color: _C.background,
        border: Border(
          bottom: BorderSide(color: _C.border),
        ),
      ),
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
          const Expanded(
            child: Text(
              'Notifikasi',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: _C.navy,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Filter kategori notifikasi
  Widget _buildFilter() {
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        itemCount: _filterLabel.length,
        separatorBuilder: (_, __) =>
        const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final aktif = i == _filterAktif;

          return GestureDetector(
            onTap: () {
              setState(() {
                _filterAktif = i;
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 18,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: aktif ? _C.blue : _C.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: aktif ? _C.blue : _C.border,
                ),
              ),
              child: Text(
                _filterLabel[i],
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight:
                  aktif ? FontWeight.w600 : FontWeight.w500,
                  color:
                  aktif ? _C.white : _C.textSecondary,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // Empty state ketika belum ada notifikasi
  Widget _buildKosong() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: 28,
          vertical: 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Ikon lonceng dengan dekorasi titik biru
            SizedBox(
              width: 100,
              height: 100,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: const BoxDecoration(
                      color: _C.white,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Container(
                    width: 58,
                    height: 58,
                    decoration: const BoxDecoration(
                      color: _C.background,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.notifications_none_rounded,
                      size: 30,
                      color: _C.blue,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Judul
            const Text(
              'Belum Ada Notifikasi',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _C.navy,
              ),
            ),

            const SizedBox(height: 8),

            // Deskripsi
            const Text(
              'Notifikasi terkait progres lamaran magang, '
                  'jadwal wawancara, dan info terbaru dari '
                  'perusahaan akan muncul di sini setelah '
                  'Anda mulai melamar.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                height: 1.6,
                fontWeight: FontWeight.w400,
                color: _C.textSecondary,
              ),
            ),

            const SizedBox(height: 24),

            // Tombol menuju halaman lowongan
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _jelajahiLowongan,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _C.blue,
                  foregroundColor: _C.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.search,
                      size: 18,
                    ),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Jelajahi Lowongan Magang',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}