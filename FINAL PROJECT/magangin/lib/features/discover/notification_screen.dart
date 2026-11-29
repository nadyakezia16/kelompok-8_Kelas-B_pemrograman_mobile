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

enum _Kategori { lamaran, informasi, aktivitas }

enum _Aksen { sukses, wawancara, dokumen, rekomendasi, terkirim }

// Warna aksen per jenis notifikasi
class _AksenStyle {
  final Color fg; // warna ikon
  final Color bg; // latar badge
  final Color text; // teks badge
  const _AksenStyle(this.fg, this.bg, this.text);
}

const Map<_Aksen, _AksenStyle> _aksenStyles = {
  _Aksen.sukses:
  _AksenStyle(Color(0xFF10B981), Color(0xFFD1FAE5), Color(0xFF047857)),
  _Aksen.wawancara:
  _AksenStyle(Color(0xFF3B82F6), Color(0xFFEFF6FF), Color(0xFF2563EB)),
  _Aksen.dokumen:
  _AksenStyle(Color(0xFFF59E0B), Color(0xFFFEF3C7), Color(0xFFB45309)),
  _Aksen.rekomendasi:
  _AksenStyle(Color(0xFF3B82F6), Color(0xFFEFF6FF), Color(0xFF2563EB)),
  _Aksen.terkirim:
  _AksenStyle(Color(0xFF64748B), Color(0xFFF1F5F9), Color(0xFF475569)),
};

// Satu data notifikasi
class _Notif {
  final String grup; // HARI INI / KEMARIN / MINGGU INI
  final _Kategori kategori;
  final _Aksen aksen;
  final IconData ikon;
  final IconData? ikonStatus; // lingkaran kecil di bawah ikon
  final String judul;
  final String deskripsi;
  final String label;
  final String waktu;
  final bool tampilJam; // ikon jam di samping waktu
  bool belumDibaca;

  _Notif({
    required this.grup,
    required this.kategori,
    required this.aksen,
    required this.ikon,
    this.ikonStatus,
    required this.judul,
    required this.deskripsi,
    required this.label,
    required this.waktu,
    this.tampilJam = false,
    this.belumDibaca = false,
  });
}

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  static const _grupUrut = ['HARI INI', 'KEMARIN', 'MINGGU INI'];
  static const _filterLabel = ['Semua', 'Lamaran', 'Informasi', 'Aktivitas'];

  int _filterAktif = 0;

  // Data contoh
  final List<_Notif> _items = [
    _Notif(
      grup: 'HARI INI',
      kategori: _Kategori.lamaran,
      aksen: _Aksen.sukses,
      ikon: Icons.check_circle_outline,
      ikonStatus: Icons.check,
      judul: 'Selamat! Lamaran Anda Diterima',
      deskripsi:
      'PT GoTo Gojek Tokopedia mengundang Anda ke tahap Onboarding UI/UX Intern.',
      label: 'Diterima',
      waktu: '10m yang lalu',
      tampilJam: true,
      belumDibaca: true,
    ),
    _Notif(
      grup: 'HARI INI',
      kategori: _Kategori.lamaran,
      aksen: _Aksen.wawancara,
      ikon: Icons.videocam_outlined,
      ikonStatus: Icons.add,
      judul: 'Jadwal Wawancara Ditetapkan',
      deskripsi:
      'Wawancara User untuk Frontend Intern di Tokopedia dijadwalkan besok pukul 14:00 WIB.',
      label: 'Wawancara',
      waktu: '2j yang lalu',
      tampilJam: true,
      belumDibaca: true,
    ),
    _Notif(
      grup: 'KEMARIN',
      kategori: _Kategori.informasi,
      aksen: _Aksen.dokumen,
      ikon: Icons.description_outlined,
      judul: 'Verifikasi KHS Berhasil',
      deskripsi: 'Dokumen KHS semester 5 Anda telah diverifikasi oleh tim Magangin.',
      label: 'Dokumen',
      waktu: 'Kemarin, 16:30',
    ),
    _Notif(
      grup: 'MINGGU INI',
      kategori: _Kategori.informasi,
      aksen: _Aksen.rekomendasi,
      ikon: Icons.auto_awesome_outlined,
      judul: 'Rekomendasi Lowongan Baru',
      deskripsi: '5 lowongan Product Analyst baru sesuai dengan preferensi minat Anda.',
      label: 'Rekomendasi',
      waktu: '2 hari yang lalu',
    ),
    _Notif(
      grup: 'MINGGU INI',
      kategori: _Kategori.lamaran,
      aksen: _Aksen.terkirim,
      ikon: Icons.mail_outline,
      judul: 'Lamaran Terkirim ke Traveloka',
      deskripsi: 'Berkas lamaran Data Intern Anda telah diteruskan ke HR Traveloka.',
      label: 'Terkirim',
      waktu: '3 hari yang lalu',
    ),
  ];

  // Daftar sesuai filter yang dipilih
  List<_Notif> get _tersaring {
    switch (_filterAktif) {
      case 1:
        return _items.where((n) => n.kategori == _Kategori.lamaran).toList();
      case 2:
        return _items.where((n) => n.kategori == _Kategori.informasi).toList();
      case 3:
        return _items.where((n) => n.kategori == _Kategori.aktivitas).toList();
      default:
        return _items;
    }
  }

  bool get _adaLamaranBaru => _items
      .any((n) => n.kategori == _Kategori.lamaran && n.belumDibaca);

  void _tandaiSemuaDibaca() {
    setState(() {
      for (final n in _items) {
        n.belumDibaca = false;
      }
    });
  }

  void _kembali() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _tersaring;

    return Scaffold(
      backgroundColor: _C.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildFilter(),
            Expanded(
              child: data.isEmpty
                  ? _buildKosong()
                  : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: _buildGrup(data),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Bar atas: panah kembali, judul, tombol "Tandai dibaca"
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
      decoration: const BoxDecoration(
        color: _C.background,
        border: Border(bottom: BorderSide(color: _C.border)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: _kembali,
            icon: const Icon(Icons.arrow_back, size: 22, color: _C.navy),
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
          GestureDetector(
            onTap: _tandaiSemuaDibaca,
            child: const Text(
              'Tandai dibaca',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: _C.blue,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Deretan chip filter (bisa digeser ke samping)
  Widget _buildFilter() {
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        itemCount: _filterLabel.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final aktif = i == _filterAktif;
          final tampilDot = i == 1 && _adaLamaranBaru;
          return GestureDetector(
            onTap: () => setState(() => _filterAktif = i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: aktif ? _C.blue : _C.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: aktif ? _C.blue : _C.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _filterLabel[i],
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: aktif ? FontWeight.w600 : FontWeight.w500,
                      color: aktif ? _C.white : _C.textSecondary,
                    ),
                  ),
                  if (tampilDot) ...[
                    const SizedBox(width: 6),
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: _C.blue,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // Kelompokkan per waktu: HARI INI, KEMARIN, MINGGU INI
  List<Widget> _buildGrup(List<_Notif> data) {
    final widgets = <Widget>[];
    for (final grup in _grupUrut) {
      final isi = data.where((n) => n.grup == grup).toList();
      if (isi.isEmpty) continue;
      final baru = isi.where((n) => n.belumDibaca).length;

      widgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                grup,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: _C.textSecondary,
                ),
              ),
              if (baru > 0)
                Text(
                  '$baru Baru',
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _C.blue,
                  ),
                ),
            ],
          ),
        ),
      );

      for (final n in isi) {
        widgets.add(_buildKartu(n));
      }
    }
    return widgets;
  }

  // Satu kartu notifikasi
  Widget _buildKartu(_Notif n) {
    final style = _aksenStyles[n.aksen]!;
    // Latar ikon dibuat lebih pucat dari latar badge
    final ikonBg = Color.lerp(style.bg, _C.white, 0.5)!;

    return GestureDetector(
      onTap: () => setState(() => n.belumDibaca = false),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _C.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0F142C50),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Kolom kiri: kotak ikon + lingkaran status kecil
              SizedBox(
                width: 52,
                child: Stack(
                  children: [
                    Align(
                      alignment: Alignment.topLeft,
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: ikonBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(n.ikon, size: 24, color: style.fg),
                      ),
                    ),
                    if (n.ikonStatus != null)
                      Positioned(
                        right: -2,
                        bottom: 0,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: n.aksen == _Aksen.sukses
                                ? style.fg
                                : _C.blue,
                            shape: BoxShape.circle,
                            border: Border.all(color: _C.white, width: 1.5),
                          ),
                          child: Icon(n.ikonStatus,
                              size: 12, color: _C.white),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 14),

              // Kolom kanan: judul, deskripsi, badge + waktu
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            n.judul,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _C.navy,
                            ),
                          ),
                        ),
                        if (n.belumDibaca) ...[
                          const SizedBox(width: 8),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: _C.blue,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      n.deskripsi,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        height: 1.5,
                        fontWeight: FontWeight.w400,
                        color: _C.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: style.bg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            n.label,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: style.text,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        if (n.tampilJam) ...[
                          const Icon(Icons.access_time,
                              size: 14, color: _C.textSecondary),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(
                            n.waktu,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                              color: _C.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Tampilan kalau filter tidak punya notifikasi
  Widget _buildKosong() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.notifications_none, size: 48, color: _C.textSecondary),
          SizedBox(height: 12),
          Text(
            'Belum ada notifikasi',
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
}