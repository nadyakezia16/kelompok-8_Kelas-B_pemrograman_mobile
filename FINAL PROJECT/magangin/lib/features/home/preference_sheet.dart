import 'package:flutter/material.dart';

class _C {
  static const background = Color(0xFFF0F5FC);
  static const white = Color(0xFFFFFFFF);
  static const navy = Color(0xFF142C50);
  static const blue = Color(0xFF3478D4);
  static const textSecondary = Color(0xFF5B6B85);
  static const border = Color(0xFFE2E8F0);
  static const handle = Color(0xFFCBD5E1);
  static const softTag = Color(0xFFEBF3FE);
}

// Data pilihan pengguna
class PreferensiData {
  final Set<String> bidang;
  final String jenjang;
  final int semester;
  final List<String> kota;
  final Set<String> tipeKerja;
  final bool wajibBerbayar;
  final bool magangBersertifikat;

  const PreferensiData({
    required this.bidang,
    required this.jenjang,
    required this.semester,
    required this.kota,
    required this.tipeKerja,
    required this.wajibBerbayar,
    required this.magangBersertifikat,
  });

  // Nilai bawaan (juga dipakai tombol "Reset Default")
  factory PreferensiData.awal() {
    return PreferensiData(
      bidang: {'UI/UX Design', 'Graphic Design'},
      jenjang: 'S1 / D4',
      semester: 6,
      kota: ['Jakarta Selatan'],
      tipeKerja: {'Hybrid'},
      wajibBerbayar: true,
      magangBersertifikat: true,
    );
  }
}

// Membuka sheet dan mengembalikan hasil pilihan
Future<PreferensiData?> tampilkanPreferensi(
    BuildContext context,
    PreferensiData awal,
    ) {
  return showModalBottomSheet<PreferensiData>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x73000000), // hitam ±45%
    builder: (_) => _PreferensiSheet(awal: awal),
  );
}

class _PreferensiSheet extends StatefulWidget {
  final PreferensiData awal;
  const _PreferensiSheet({required this.awal});

  @override
  State<_PreferensiSheet> createState() => _PreferensiSheetState();
}

class _PreferensiSheetState extends State<_PreferensiSheet> {
  static const _daftarBidang = [
    'UI/UX Design',
    'Graphic Design',
    'Frontend Dev',
    'Product Management',
    'Data Analyst',
    'Digital Marketing',
  ];
  static const _daftarJenjang = ['D3', 'S1 / D4'];
  static const _daftarTipe = ['Onsite', 'Remote', 'Hybrid'];

  late Set<String> _bidang;
  late String _jenjang;
  late int _semester;
  late List<String> _kota;
  late Set<String> _tipe;
  late bool _berbayar;
  late bool _mbkm;

  final _kotaController = TextEditingController();
  final _kotaFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _isi(widget.awal);
  }

  // Salin data ke pilihan sementara (supaya Batal tidak mengubah apa pun)
  void _isi(PreferensiData d) {
    _bidang = {...d.bidang};
    _jenjang = d.jenjang;
    _semester = d.semester;
    _kota = [...d.kota];
    _tipe = {...d.tipeKerja};
    _berbayar = d.wajibBerbayar;
    _mbkm = d.magangBersertifikat;
  }

  @override
  void dispose() {
    _kotaController.dispose();
    _kotaFocus.dispose();
    super.dispose();
  }

  void _resetDefault() {
    setState(() => _isi(PreferensiData.awal()));
  }

  void _simpan() {
    Navigator.of(context).pop(
      PreferensiData(
        bidang: _bidang,
        jenjang: _jenjang,
        semester: _semester,
        kota: _kota,
        tipeKerja: _tipe,
        wajibBerbayar: _berbayar,
        magangBersertifikat: _mbkm,
      ),
    );
  }

  void _tambahKota() {
    final teks = _kotaController.text.trim();
    if (teks.isEmpty) {
      _kotaFocus.requestFocus();
      return;
    }
    if (!_kota.contains(teks)) {
      setState(() => _kota.add(teks));
    }
    _kotaController.clear();
  }

  void _toggle(Set<String> himpunan, String nilai) {
    setState(() {
      if (himpunan.contains(nilai)) {
        himpunan.remove(nilai);
      } else {
        himpunan.add(nilai);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tinggiMaks = MediaQuery.of(context).size.height * 0.92;

    return Padding(
      // Naik saat keyboard muncul
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: tinggiMaks),
        decoration: const BoxDecoration(
          color: _C.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Garis kecil untuk digeser
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 6),
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: _C.handle,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            _buildHeader(),
            const Divider(height: 1, color: _C.border),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildBidang(),
                    _jarak(),
                    _buildPendidikan(),
                    _jarak(),
                    _buildLokasi(),
                    _jarak(),
                    _buildTipeKerja(),
                    _jarak(),
                    _buildUangSaku(),
                    _jarak(),
                    _buildProgramKampus(),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _jarak() => const SizedBox(height: 22);

  // Judul, subteks, Reset Default, tombol tutup
  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 8, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Preferensi Rekomendasi',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: _C.navy,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Atur agar rekomendasi magang lebih sesuai denganmu',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: _C.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: _resetDefault,
            child: const Padding(
              padding: EdgeInsets.only(top: 6, left: 8),
              child: Text(
                'Reset Default',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _C.blue,
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close, size: 20, color: _C.navy),
          ),
        ],
      ),
    );
  }

  // ---------- Seksi 1: Bidang minat ----------
  Widget _buildBidang() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _judulSeksi(
          Icons.work_outline,
          'Bidang Minat & Karier',
          'Multi-select (${_bidang.length} dipilih)',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _daftarBidang
              .map((b) => _chipPilihan(
            b,
            _bidang.contains(b),
                () => _toggle(_bidang, b),
          ))
              .toList(),
        ),
      ],
    );
  }

  // ---------- Seksi 2: Jenjang dan semester ----------
  Widget _buildPendidikan() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _judulSeksi(Icons.school_outlined, 'Tingkat Pendidikan & Semester', null),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _dropdown<String>(
                label: 'Jenjang',
                nilai: _jenjang,
                pilihan: _daftarJenjang,
                teks: (v) => v,
                onChanged: (v) => setState(() => _jenjang = v),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _dropdown<int>(
                label: 'Semester Aktif',
                nilai: _semester,
                pilihan: List.generate(14, (i) => i + 1),
                teks: (v) => 'Semester $v',
                onChanged: (v) => setState(() => _semester = v),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------- Seksi 3: Lokasi ----------
  Widget _buildLokasi() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _judulSeksi(Icons.location_on_outlined, 'Lokasi Magang', null),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: _C.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _C.border),
          ),
          child: Row(
            children: [
              const Icon(Icons.search, size: 18, color: _C.textSecondary),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _kotaController,
                  focusNode: _kotaFocus,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _tambahKota(),
                  style: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: _C.navy,
                  ),
                  // Semua border dimatikan karena theme aplikasi
                  // memberi garis dan isi putih pada kolom isian.
                  decoration: const InputDecoration(
                    hintText: 'Jakarta & Sekitarnya',
                    hintStyle: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: _C.textSecondary,
                    ),
                    filled: false,
                    isDense: true,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ..._kota.map(
                  (k) => Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: _C.softTag,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      k,
                      style: const TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _C.blue,
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => setState(() => _kota.remove(k)),
                      child:
                      const Icon(Icons.close, size: 14, color: _C.blue),
                    ),
                  ],
                ),
              ),
            ),
            GestureDetector(
              onTap: _tambahKota,
              child: Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: _C.softTag,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add, size: 14, color: _C.blue),
                    SizedBox(width: 4),
                    Text(
                      'Tambah Kota',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _C.blue,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---------- Seksi 4: Tipe kerja ----------
  Widget _buildTipeKerja() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _judulSeksi(Icons.apartment_outlined, 'Tipe Kerja', null),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _daftarTipe
              .map((t) => _chipPilihan(
            t,
            _tipe.contains(t),
                () => _toggle(_tipe, t),
          ))
              .toList(),
        ),
      ],
    );
  }

  // ---------- Seksi 5: Uang saku ----------
  Widget _buildUangSaku() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _judulSeksi(Icons.payments_outlined, 'Ekspektasi Uang Saku', null),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: _C.background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              _segmen('Semua (Termasuk Unpaid)', !_berbayar,
                      () => setState(() => _berbayar = false)),
              _segmen('Wajib Berbayar', _berbayar,
                      () => setState(() => _berbayar = true)),
            ],
          ),
        ),
      ],
    );
  }

  // ---------- Seksi 6: Program kampus ----------
  Widget _buildProgramKampus() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _judulSeksi(Icons.workspace_premium_outlined, 'Program Kampus', null),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: () => setState(() => _mbkm = !_mbkm),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _C.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _C.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: _mbkm ? _C.blue : _C.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: _mbkm ? _C.blue : _C.handle),
                  ),
                  child: _mbkm
                      ? const Icon(Icons.check, size: 16, color: _C.white)
                      : null,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Magang Bersertifikat',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _C.navy,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Konversi SKS resmi melalui program MBKM',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                          color: _C.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Tombol Simpan dan Batal di bagian bawah
  Widget _buildFooter() {
    return Container(
      decoration: const BoxDecoration(
        color: _C.white,
        border: Border(top: BorderSide(color: _C.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _simpan,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _C.blue,
                    foregroundColor: _C.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Simpan & Terapkan Preferensi',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _C.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _C.white,
                    foregroundColor: _C.navy,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: _C.border),
                    ),
                  ),
                  child: const Text(
                    'Batal',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: _C.navy,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------- Komponen kecil ----------

  // Judul seksi: ikon + judul + keterangan kecil di kanan
  Widget _judulSeksi(IconData ikon, String judul, String? keterangan) {
    return Row(
      children: [
        Icon(ikon, size: 18, color: _C.navy),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            judul,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _C.navy,
            ),
          ),
        ),
        if (keterangan != null)
          Text(
            keterangan,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 11,
              fontWeight: FontWeight.w400,
              color: _C.textSecondary,
            ),
          ),
      ],
    );
  }

  // Chip pilihan: biru + centang kalau aktif, putih berbingkai kalau tidak
  Widget _chipPilihan(String label, bool aktif, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: aktif ? _C.blue : _C.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: aktif ? _C.blue : _C.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                fontWeight: aktif ? FontWeight.w600 : FontWeight.w500,
                color: aktif ? _C.white : _C.navy,
              ),
            ),
            if (aktif) ...[
              const SizedBox(width: 6),
              const Icon(Icons.check, size: 14, color: _C.white),
            ],
          ],
        ),
      ),
    );
  }

  // Kolom pilihan (dropdown) dengan label kecil di atas
  Widget _dropdown<T>({
    required String label,
    required T nilai,
    required List<T> pilihan,
    required String Function(T) teks,
    required ValueChanged<T> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: _C.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: _C.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _C.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: nilai,
              isExpanded: true,
              dropdownColor: _C.white,
              icon: const Icon(Icons.keyboard_arrow_down,
                  size: 20, color: _C.navy),
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: _C.navy,
              ),
              items: pilihan
                  .map((p) => DropdownMenuItem<T>(
                value: p,
                child: Text(teks(p)),
              ))
                  .toList(),
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
        ),
      ],
    );
  }

  // Satu bagian dari bar pilihan (segmented)
  Widget _segmen(String label, bool aktif, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: aktif ? _C.white : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: aktif
                ? const [
              BoxShadow(
                color: Color(0x14142C50),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ]
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 12,
              fontWeight: aktif ? FontWeight.w600 : FontWeight.w500,
              color: aktif ? _C.navy : _C.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}