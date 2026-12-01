
import 'package:material_ui/material_ui.dart';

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

class PreferensiData {
  final Set<String> bidang;
  final List<String> kota;
  final Set<String> tipeKerja;
  final int? durasiBulan;

  const PreferensiData({
    required this.bidang,
    required this.kota,
    required this.tipeKerja,
    this.durasiBulan,
  });

  factory PreferensiData.awal() {
    return const PreferensiData(
      bidang: {'Software Development', 'Mobile Development'},
      kota: ['Makassar', 'Jakarta'],
      tipeKerja: {'Remote', 'Hybrid'},
      durasiBulan: 3,
    );
  }
}

Future<PreferensiData?> tampilkanPreferensi(
  BuildContext context,
  PreferensiData awal,
) {
  return showModalBottomSheet<PreferensiData>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x73000000),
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
    'Software Development',
    'Mobile Development',
    'UI/UX Design',
    'Graphic Design',
    'Frontend Dev',
    'Product Management',
    'Data Analyst',
    'Digital Marketing',
  ];

  static const _daftarTipe = ['Onsite', 'Remote', 'Hybrid'];
  static const _daftarDurasi = [1, 2, 3, 6, 12];

  late Set<String> _bidang;
  late List<String> _kota;
  late Set<String> _tipe;
  late int? _durasiBulan;

  final _kotaController = TextEditingController();
  final _kotaFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _isi(widget.awal);
  }

  void _isi(PreferensiData data) {
    _bidang = {...data.bidang};
    _kota = [...data.kota];
    _tipe = {...data.tipeKerja};
    _durasiBulan = data.durasiBulan;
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
        kota: _kota,
        tipeKerja: _tipe,
        durasiBulan: _durasiBulan,
      ),
    );
  }

  void _tambahKota() {
    final teks = _kotaController.text.trim();

    if (teks.isEmpty) {
      _kotaFocus.requestFocus();
      return;
    }

    final sudahAda = _kota.any(
      (kota) => kota.toLowerCase() == teks.toLowerCase(),
    );

    if (!sudahAda) {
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
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        constraints: BoxConstraints(maxHeight: tinggiMaks),
        decoration: const BoxDecoration(
          color: _C.white,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(24),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
                    _buildLokasi(),
                    _jarak(),
                    _buildTipeKerja(),
                    _jarak(),
                    _buildDurasi(),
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
            icon: const Icon(
              Icons.close,
              size: 20,
              color: _C.navy,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBidang() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _judulSeksi(
          Icons.work_outline,
          'Bidang Minat & Karier',
          '${_bidang.length} dipilih',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _daftarBidang.map((bidang) {
            return _chipPilihan(
              bidang,
              _bidang.contains(bidang),
              () => _toggle(_bidang, bidang),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildLokasi() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _judulSeksi(
          Icons.location_on_outlined,
          'Lokasi Magang',
          null,
        ),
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
              const Icon(
                Icons.search,
                size: 18,
                color: _C.textSecondary,
              ),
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
                    color: _C.navy,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Masukkan kota',
                    hintStyle: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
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
              IconButton(
                onPressed: _tambahKota,
                icon: const Icon(
                  Icons.add_circle_outline,
                  color: _C.blue,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _kota.map((kota) {
            return Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 7,
              ),
              decoration: BoxDecoration(
                color: _C.softTag,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    kota,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: _C.blue,
                    ),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () => setState(() => _kota.remove(kota)),
                    child: const Icon(
                      Icons.close,
                      size: 14,
                      color: _C.blue,
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildTipeKerja() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _judulSeksi(
          Icons.apartment_outlined,
          'Tipe Kerja',
          null,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _daftarTipe.map((tipe) {
            return _chipPilihan(
              tipe,
              _tipe.contains(tipe),
              () => _toggle(_tipe, tipe),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildDurasi() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _judulSeksi(
          Icons.calendar_month_outlined,
          'Durasi Magang',
          null,
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: _C.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _C.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int?>(
              value: _durasiBulan,
              isExpanded: true,
              dropdownColor: _C.white,
              hint: const Text('Pilih durasi'),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Semua durasi'),
                ),
                ..._daftarDurasi.map(
                  (durasi) => DropdownMenuItem<int?>(
                    value: durasi,
                    child: Text('$durasi bulan'),
                  ),
                ),
              ],
              onChanged: (value) {
                setState(() => _durasiBulan = value);
              },
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Pilih durasi yang diinginkan atau semua durasi.',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 11,
            color: _C.textSecondary,
          ),
        ),
      ],
    );
  }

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
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _C.navy,
                    side: const BorderSide(color: _C.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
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

  Widget _judulSeksi(
    IconData ikon,
    String judul,
    String? keterangan,
  ) {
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
              color: _C.textSecondary,
            ),
          ),
      ],
    );
  }

  Widget _chipPilihan(
    String label,
    bool aktif,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 8,
        ),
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
              const Icon(
                Icons.check,
                size: 14,
                color: _C.white,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
