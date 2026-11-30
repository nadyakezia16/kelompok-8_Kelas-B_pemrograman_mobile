import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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
  const _Info(this.ikon, this.teks, {this.mendesak = false});
}

class _Job {
  final String id;
  final String judul;
  final String perusahaan;
  final int cocok; // persen kecocokan
  final String kategori;
  final int hariPosting; // untuk urutan "Terbaru"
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
  State<RecommendationScreen> createState() => _RecommendationScreenState();
}

class _RecommendationScreenState extends State<RecommendationScreen> {
  static const _filterLabel = ['Semua', 'Kecocokan 90%+', 'UI/UX Design'];
  static const _sortLabel = ['Paling Sesuai', 'Terbaru'];

  int _filterAktif = 0;
  int _sortAktif = 0;
  final Set<String> _tersimpan = {};

  PreferensiData _preferensi = PreferensiData.awal();

  // Data contoh
  final List<_Job> _semua = const [
    _Job(
      id: 'job-1',
      judul: 'UI/UX Designer Intern',
      perusahaan: 'PT GoTo Gojek Tokopedia',
      cocok: 98,
      kategori: 'UI/UX Design',
      hariPosting: 2,
      tags: [
        _Tag(Icons.apartment_outlined, 'Hybrid'),
        _Tag(Icons.location_on_outlined, 'Jakarta Selatan'),
        _Tag(Icons.payments_outlined, 'Rp 3.5 - 4.5 Jt/bln'),
      ],
      keahlian: ['Figma', 'User Research', 'Wireframing'],
      info: _Info(Icons.timer_outlined, 'Sisa 3 hari lagi', mendesak: true),
    ),
    _Job(
      id: 'job-2',
      judul: 'Product Design Intern',
      perusahaan: 'Traveloka Indonesia',
      cocok: 95,
      kategori: 'UI/UX Design',
      hariPosting: 1,
      tags: [
        _Tag(Icons.laptop_mac_outlined, 'Remote'),
        _Tag(Icons.location_on_outlined, 'Jakarta Pusat'),
        _Tag(Icons.calendar_today_outlined, '6 Bulan'),
      ],
      keahlian: ['Design System', 'Prototyping', 'Design Tokens'],
      info: _Info(Icons.history, 'Diposting 1 hari lalu'),
    ),
    _Job(
      id: 'job-3',
      judul: 'Frontend Developer Intern',
      perusahaan: 'PT Global Digital Niaga (Blibli)',
      cocok: 92,
      kategori: 'Teknologi Informasi',
      hariPosting: 3,
      tags: [
        _Tag(Icons.apartment_outlined, 'WFO'),
        _Tag(Icons.location_on_outlined, 'Jakarta Barat'),
        _Tag(Icons.card_giftcard_outlined, 'Uang Saku + Sertifikat'),
      ],
      keahlian: ['React', 'Tailwind CSS', 'TypeScript'],
      info: _Info(Icons.timer_outlined, 'Sisa 5 hari lagi', mendesak: true),
    ),
    _Job(
      id: 'job-4',
      judul: 'Interaction Designer Intern',
      perusahaan: "Bank Mandiri (Livin' Digital Hub)",
      cocok: 88,
      kategori: 'UI/UX Design',
      hariPosting: 4,
      tags: [
        _Tag(Icons.account_balance_outlined, 'BUMN Resmi'),
        _Tag(Icons.school_outlined, 'Konversi SKS (MBKM)'),
        _Tag(Icons.location_on_outlined, 'Jakarta Selatan'),
      ],
      keahlian: ['Usability Testing', 'Figma'],
      info: _Info(Icons.workspace_premium_outlined, 'Magang Bersertifikat'),
    ),
    _Job(
      id: 'job-5',
      judul: 'Mobile App UI Intern',
      perusahaan: 'Shopee Indonesia',
      cocok: 85,
      kategori: 'UI/UX Design',
      hariPosting: 5,
      tags: [
        _Tag(Icons.apartment_outlined, 'Hybrid'),
        _Tag(Icons.location_on_outlined, 'Jakarta Selatan'),
        _Tag(Icons.monetization_on_outlined, 'Berbayar'),
      ],
      keahlian: ['Mobile UI', 'Design Handoff'],
      info: _Info(Icons.groups_outlined, '14 Pelamar terdaftar'),
    ),
  ];

  // Daftar sesudah filter dan urutan
  List<_Job> get _tampil {
    List<_Job> hasil;
    switch (_filterAktif) {
      case 1:
        hasil = _semua.where((j) => j.cocok >= 90).toList();
        break;
      case 2:
        hasil = _semua.where((j) => j.kategori == 'UI/UX Design').toList();
        break;
      default:
        hasil = List.of(_semua);
    }
    if (_sortAktif == 0) {
      hasil.sort((a, b) => b.cocok.compareTo(a.cocok));
    } else {
      hasil.sort((a, b) => a.hariPosting.compareTo(b.hariPosting));
    }
    return hasil;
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));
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
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  _buildBanner(),
                  const SizedBox(height: 16),
                  _buildFilter(),
                  const SizedBox(height: 14),
                  _buildJumlahDanUrutan(data.length),
                  const SizedBox(height: 12),
                  if (data.isEmpty)
                    _buildKosong()
                  else
                    ...data.map(_buildKartu),
                  const SizedBox(height: 8),
                  _buildBantuan(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Bar atas: panah kembali, logo, Reset, ikon profil
  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
      child: Row(
        children: [
          IconButton(
            onPressed: _kembali,
            icon: const Icon(Icons.arrow_back, size: 22, color: _C.navy),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Image.asset(
                'assets/image/logo.png',
                height: 28,
                errorBuilder: (context, error, stackTrace) =>
                const Icon(Icons.search, size: 26, color: _C.navy),
              ),
            ),
          ),
          GestureDetector(
            onTap: _reset,
            child: const Text(
              'Reset',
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
            onTap: () => context.go('/profile'),
            child: Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: _C.navy,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.person_outline,
                  size: 20, color: _C.white),
            ),
          ),
        ],
      ),
    );
  }

  // Banner "Disesuaikan untukmu"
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
                child: const Icon(Icons.track_changes,
                    size: 24, color: _C.white),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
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
                        SizedBox(width: 6),
                        CircleAvatar(radius: 3.5, backgroundColor: _C.blue),
                      ],
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Berdasarkan profil: Desain Grafis & TI (Semester 6)',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        height: 1.4,
                        fontWeight: FontWeight.w400,
                        color: _C.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () async {
                  final hasil = await tampilkanPreferensi(context, _preferensi);

                  if (hasil != null && mounted) {
                    setState(() {
                      _preferensi = hasil;
                    });
                  }
                },
                child: Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: _C.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _C.softBlue2),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Ubah',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _C.blue,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(Icons.tune, size: 16, color: _C.blue),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(Icons.verified_outlined, size: 16, color: _C.blue),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Lowongan telah diverifikasi kampus',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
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
                padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: _C.softBlue2,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${_semua.length} Relevan',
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

  // Deretan chip filter (bisa digeser ke samping)
  Widget _buildFilter() {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _filterLabel.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final aktif = i == _filterAktif;
          final label = i == 0
              ? '${_filterLabel[0]} (${_semua.length})'
              : _filterLabel[i];
          return GestureDetector(
            onTap: () => setState(() => _filterAktif = i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: aktif ? _C.blue : _C.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: aktif ? _C.blue : _C.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (i == 1) ...[
                    Icon(Icons.star_border,
                        size: 16, color: aktif ? _C.white : _C.urgent),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: aktif ? FontWeight.w600 : FontWeight.w500,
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

  // "Menampilkan 18 Lowongan" dan pilihan urutan
  Widget _buildJumlahDanUrutan(int jumlah) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text.rich(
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
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const TextSpan(text: ' Lowongan'),
            ],
          ),
        ),
        PopupMenuButton<int>(
          onSelected: (v) => setState(() => _sortAktif = v),
          color: _C.white,
          itemBuilder: (context) => List.generate(
            _sortLabel.length,
                (i) => PopupMenuItem<int>(
              value: i,
              child: Text(
                _sortLabel[i],
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  color: _C.navy,
                ),
              ),
            ),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: _C.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _C.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.sort, size: 16, color: _C.textSecondary),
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
                const Icon(Icons.arrow_drop_down,
                    size: 20, color: _C.textSecondary),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Chip kecil abu-abu (lokasi, mode kerja, uang saku, dll.)
  Widget _chip(IconData ikon, String teks) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _C.chipGray,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 14, color: _C.textSecondary),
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

  // Satu kartu lowongan
  Widget _buildKartu(_Job j) {
    final disimpan = _tersimpan.contains(j.id);
    final infoWarna = j.info.mendesak ? _C.urgent : _C.textSecondary;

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
          // Baris atas: logo, judul, perusahaan, bookmark
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Logo sementara: inisial perusahaan (aplikasi tanpa internet)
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
                  j.perusahaan.substring(0, 1),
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
                      j.judul,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _C.navy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      j.perusahaan,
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
                onTap: () => setState(() {
                  if (disimpan) {
                    _tersimpan.remove(j.id);
                  } else {
                    _tersimpan.add(j.id);
                  }
                }),
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Icon(
                    disimpan ? Icons.bookmark : Icons.bookmark_border,
                    size: 22,
                    color: disimpan ? _C.blue : _C.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Badge kecocokan + tag-tag
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _C.softBlue2,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      j.cocok >= 95
                          ? Icons.local_fire_department_outlined
                          : Icons.thumb_up_alt_outlined,
                      size: 14,
                      color: _C.blue,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${j.cocok}% Cocok',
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
              ...j.tags.map((t) => _chip(t.ikon, t.teks)),
            ],
          ),
          const SizedBox(height: 12),

          // Keahlian
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified_user_outlined,
                      size: 14, color: _C.blue),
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
              ...j.keahlian.map(
                    (k) => Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: _C.chipGray,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    k,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                      color: _C.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Baris bawah: info + tombol Lihat Detail
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(j.info.ikon, size: 16, color: infoWarna),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        j.info.teks,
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
                  onPressed: () => context.push('/job/${j.id}'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _C.blue,
                    foregroundColor: _C.white,
                    elevation: 0,
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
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
                      Icon(Icons.arrow_forward, size: 16, color: _C.white),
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

  // Kalau filter tidak punya hasil
  Widget _buildKosong() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Icon(Icons.search_off, size: 48, color: _C.textSecondary),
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
        ],
      ),
    );
  }

  // Banner bawah: "Masih belum menemukan yang pas?"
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
            child: const Icon(Icons.workspace_premium_outlined,
                size: 24, color: _C.blue),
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
            'Perbarui portofolio dan keahlian di profilmu agar AI kami dapat mencarikan kecocokan yang lebih akurat!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              height: 1.5,
              fontWeight: FontWeight.w400,
              color: _C.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: () => context.push('/edit-profile'),
            child: Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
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