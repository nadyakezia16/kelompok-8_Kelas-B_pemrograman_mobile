import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/app_notification.dart';
import '../../repositories/interfaces/notification_repository.dart';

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

  late final NotificationRepository _notificationRepository;

  List<AppNotification> _notifications = [];

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();

    _notificationRepository =
        context.read<NotificationRepository>();

    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final result =
          await _notificationRepository.getMyNotifications();

      if (!mounted) return;

      setState(() {
        _notifications = result;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = 'Gagal memuat notifikasi. Silakan coba lagi.';
        _isLoading = false;
      });
    }
  }

  Future<void> _markAsRead(AppNotification notification) async {
    if (notification.isRead) return;

    try {
      await _notificationRepository.markAsRead(notification.id);

      if (!mounted) return;

      setState(() {
        final index = _notifications.indexWhere(
          (item) => item.id == notification.id,
        );

        if (index != -1) {
          final old = _notifications[index];

          _notifications[index] = AppNotification(
            id: old.id,
            userId: old.userId,
            title: old.title,
            body: old.body,
            isRead: true,
            applicationId: old.applicationId,
            createdAt: old.createdAt,
          );
        }
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal memperbarui status notifikasi.'),
        ),
      );
    }
  }

  String _kategoriNotifikasi(AppNotification notification) {
    if (notification.applicationId != null) {
      return 'Lamaran';
    }

    final text =
        '${notification.title} ${notification.body}'.toLowerCase();

    if (text.contains('aktivitas') ||
        text.contains('akun') ||
        text.contains('profil')) {
      return 'Aktivitas';
    }

    return 'Informasi';
  }

  List<AppNotification> get _filteredNotifications {
    if (_filterAktif == 0) {
      return _notifications;
    }

    final kategori = _filterLabel[_filterAktif];

    return _notifications.where((notification) {
      return _kategoriNotifikasi(notification) == kategori;
    }).toList();
  }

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

  String _waktuNotifikasi(DateTime dateTime) {
    final waktu = dateTime.toLocal();
    final sekarang = DateTime.now();
    final selisih = sekarang.difference(waktu);

    if (selisih.inSeconds < 60) {
      return 'Baru saja';
    }

    if (selisih.inMinutes < 60) {
      return '${selisih.inMinutes} menit lalu';
    }

    if (selisih.inHours < 24) {
      return '${selisih.inHours} jam lalu';
    }

    if (selisih.inDays < 7) {
      return '${selisih.inDays} hari lalu';
    }

    final tanggal = waktu.day.toString().padLeft(2, '0');
    final bulan = waktu.month.toString().padLeft(2, '0');

    return '$tanggal/$bulan/${waktu.year}';
  }

  @override
  Widget build(BuildContext context) {
    final notifications = _filteredNotifications;

    return Scaffold(
      backgroundColor: _C.background,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildFilter(),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: _C.blue,
                      ),
                    )
                  : _errorMessage != null
                      ? _buildError()
                      : notifications.isEmpty
                          ? _buildKosong()
                          : _buildNotificationList(notifications),
            ),
          ],
        ),
      ),
    );
  }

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
          IconButton(
            onPressed: _loadNotifications,
            tooltip: 'Muat ulang',
            icon: const Icon(
              Icons.refresh_rounded,
              color: _C.navy,
            ),
          ),
        ],
      ),
    );
  }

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

  Widget _buildNotificationList(
    List<AppNotification> notifications,
  ) {
    return RefreshIndicator(
      color: _C.blue,
      onRefresh: _loadNotifications,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: notifications.length,
        separatorBuilder: (_, __) =>
            const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final notification = notifications[index];

          return _buildNotificationCard(notification);
        },
      ),
    );
  }

  Widget _buildNotificationCard(
    AppNotification notification,
  ) {
    return InkWell(
      onTap: () => _markAsRead(notification),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: notification.isRead
              ? _C.white
              : const Color(0xFFEAF2FF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _C.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(
                color: _C.background,
                shape: BoxShape.circle,
              ),
              child: Icon(
                notification.applicationId != null
                    ? Icons.work_outline_rounded
                    : Icons.notifications_none_rounded,
                color: _C.blue,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          notification.title,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _C.navy,
                          ),
                        ),
                      ),
                      if (!notification.isRead) ...[
                        const SizedBox(width: 8),
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(top: 5),
                          decoration: const BoxDecoration(
                            color: _C.blue,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    notification.body,
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      height: 1.5,
                      color: _C.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _waktuNotifikasi(notification.createdAt),
                    style: const TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 10,
                      color: _C.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 48,
              color: _C.textSecondary,
            ),
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 13,
                color: _C.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadNotifications,
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }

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
            Text(
              _filterAktif == 0
                  ? 'Belum Ada Notifikasi'
                  : 'Tidak Ada Notifikasi ${_filterLabel[_filterAktif]}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Poppins',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _C.navy,
              ),
            ),
            const SizedBox(height: 8),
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
                    Icon(Icons.search, size: 18),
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
