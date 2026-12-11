// lib/pages/notifications_page.dart

import 'package:flutter/material.dart';

import '../api/api.service.dart';
import '../models/notification_model.dart';
import '../screens/home/absensi_pulang_screen.dart';
import '../screens/home/payroll_slips_screen.dart';
import '../core/constants/app_theme.dart';
import '../core/constants/demo_preview.dart';

class NotificationsPage extends StatefulWidget {
  final ApiService apiService;
  final bool isActive;

  const NotificationsPage({
    super.key,
    required this.apiService,
    this.isActive = true,
  });

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late Future<List<NotificationModel>> _notificationsFuture;
  bool _isRefreshing = false;

  // Warna-warna utama untuk tema modern premium
  static const Color _primaryColor = FollowMeTokens.primary;
  static const Color _backgroundColor = FollowMeTokens.canvas;
  static const Color _shadowLight = Color(0xFFFFFFFF);
  static const Color _shadowDark = Color(0xFFD9DCE2);

  @override
  void initState() {
    super.initState();
    _notificationsFuture = _emptyOrLoadNotifications();
  }

  @override
  void didUpdateWidget(covariant NotificationsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _loadNotifications();
    }
  }

  Future<List<NotificationModel>> _emptyOrLoadNotifications() {
    if (DemoPreview.enabled || !widget.isActive) {
      return Future<List<NotificationModel>>.value(const []);
    }

    return widget.apiService.fetchNotifications();
  }

  void _loadNotifications() {
    if (DemoPreview.enabled) return;
    setState(() {
      _notificationsFuture = widget.apiService.fetchNotifications();
    });
  }

  Future<void> _refreshNotifications() async {
    if (DemoPreview.enabled) return;
    setState(() {
      _isRefreshing = true;
      _notificationsFuture = widget.apiService.fetchNotifications();
    });
    try {
      await _notificationsFuture;
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  void _navigateToTargetPage(NotificationModel notif) {
    final type = notif.type.toLowerCase();
    final targetId = notif.targetId;

    if (type.startsWith('alfa_hrd_call_')) {
      return;
    }

    if (type == 'payroll_slip') {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => const PayrollSlipsScreen(),
        ),
      );
      return;
    }

    // Reminder lembur hari ini → ke absen pulang lembur
    if (type.contains('lembur_reminder') || type == 'lembur') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const AbsensiPulangScreen(lembur: true),
        ),
      );
      return;
    }

    // Untuk tipe lainnya, gunakan named route
    String route = '/home'; // default fallback

    if (type.contains('sakit')) {
      route = '/sakit_detail';
    } else if (type.contains('izin')) {
      route = '/izin_detail';
    } else if (type.startsWith('hrd_approval') ||
        notif.targetPage == '/hrd/approval-requests') {
      route = '/hrd/approval-requests';
    } else if (type.contains('absensi')) {
      route = '/absensi_detail';
    } else if (notif.targetPage != null && notif.targetPage!.isNotEmpty) {
      route = notif.targetPage!;
    }

    // Gunakan try-catch untuk handle route yang tidak terdaftar
    try {
      Navigator.pushNamed(context, route, arguments: targetId);
    } catch (e) {
      debugPrint('Notification route $route is unavailable: $e');
      Navigator.pushReplacementNamed(context, '/home');
    }
  }

  void _handleNotificationTap(NotificationModel notif) async {
    try {
      // Optimistic UI: navigasi dulu
      _navigateToTargetPage(notif);

      // Tandai sebagai dibaca di background
      final result = await widget.apiService.markNotificationAsRead(notif.id);
      if (result['success'] == true) {
        // Refresh list setelah berhasil
        _loadNotifications();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result['message'] ?? 'Gagal memproses notifikasi.'),
              backgroundColor: Colors.red.shade600,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('❌ Error handling notification: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Terjadi kesalahan koneksi.'),
            backgroundColor: Colors.red.shade600,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    }
  }

  IconData _getNotificationIcon(NotificationModel notif) {
    final title = notif.title.toLowerCase();
    if (notif.type.toLowerCase().startsWith('alfa_hrd_call_')) {
      return Icons.person_search_rounded;
    } else if (title.contains('pembayaran') || title.contains('gaji')) {
      return Icons.account_balance_wallet_rounded;
    } else if (title.contains('pesanan') || title.contains('order')) {
      return Icons.shopping_cart_rounded;
    } else if (title.contains('promo') || title.contains('diskon')) {
      return Icons.local_activity_rounded;
    } else if (title.contains('lembur')) {
      return Icons.access_alarms_rounded;
    } else if (title.contains('sakit') || title.contains('cuti')) {
      return Icons.medical_services_rounded;
    } else if (title.contains('izin')) {
      return Icons.event_busy_rounded;
    }
    return Icons.info_outline_rounded;
  }

  List<Color> _getNotificationGradient(NotificationModel notif) {
    final title = notif.title.toLowerCase();
    if (notif.type.toLowerCase().startsWith('alfa_hrd_call_')) {
      return [
        FollowMeTokens.absent,
        FollowMeTokens.absent.withValues(alpha: 0.8),
      ];
    } else if (title.contains('pembayaran') || title.contains('gaji')) {
      return [const Color(0xFF1ABC9C), const Color(0xFF16A085)];
    } else if (title.contains('pesanan') || title.contains('order')) {
      return [const Color(0xFF3498DB), const Color(0xFF2980B9)];
    } else if (title.contains('promo') || title.contains('diskon')) {
      return [const Color(0xFFF39C12), const Color(0xFFE67E22)];
    } else if (title.contains('lembur')) {
      return [
        FollowMeTokens.overtime,
        FollowMeTokens.overtime.withValues(alpha: 0.8),
      ];
    } else if (title.contains('telat') || title.contains('terlambat')) {
      return [FollowMeTokens.late, FollowMeTokens.late.withValues(alpha: 0.8)];
    } else if (title.contains('sakit') ||
        title.contains('cuti') ||
        title.contains('izin')) {
      return [
        FollowMeTokens.leave,
        FollowMeTokens.leave.withValues(alpha: 0.8),
      ];
    } else if (title.contains('alpa') || title.contains('tanpa keterangan')) {
      return [
        FollowMeTokens.absent,
        FollowMeTokens.absent.withValues(alpha: 0.8),
      ];
    } else if (title.contains('hadir') || title.contains('absensi')) {
      return [
        FollowMeTokens.present,
        FollowMeTokens.present.withValues(alpha: 0.8),
      ];
    }
    return [const Color(0xFF95A5A6), const Color(0xFF7F8C8D)];
  }

  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'Baru saja';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} menit lalu';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} jam lalu';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} hari lalu';
    } else {
      return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // AppBar Dinamis Premium
          SliverAppBar(
            expandedHeight: 140,
            floating: true,
            pinned: true,
            elevation: 0,
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            flexibleSpace: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [_primaryColor, _primaryColor.withValues(alpha: 0.8)],
                ),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(20),
                ),
              ),
              child: const FlexibleSpaceBar(
                centerTitle: false,
                titlePadding: EdgeInsets.only(left: 24, bottom: 20),
                title: Text(
                  'Inbox & Notifikasi',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 28,
                  ),
                ),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: IconButton(
                  icon: _isRefreshing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      : const Icon(
                          Icons.refresh_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                  onPressed: _isRefreshing ? null : _refreshNotifications,
                ),
              ),
            ],
          ),

          // Daftar Notifikasi
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            sliver: FutureBuilder<List<NotificationModel>>(
              future: _notificationsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SliverFillRemaining(
                    child: Center(
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _primaryColor,
                        ),
                      ),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return SliverFillRemaining(
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 80,
                            color: Colors.red.shade300,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            '❌ Gagal memuat notifikasi',
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.grey[700],
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton.icon(
                            onPressed: _refreshNotifications,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final notifications = snapshot.data;

                if (notifications == null || notifications.isEmpty) {
                  return SliverFillRemaining(
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.inbox_rounded,
                            size: 80,
                            color: Colors.grey[300],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Kotak masuk masih kosong! ✨',
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return SliverList(
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final notif = notifications[index];
                    final gradientColors = _getNotificationGradient(notif);
                    final icon = _getNotificationIcon(notif);
                    final isRead = notif.isRead;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 15),
                      child: InkWell(
                        onTap: () => _handleNotificationTap(notif),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          decoration: BoxDecoration(
                            color: isRead ? _backgroundColor : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: _shadowDark.withValues(
                                  alpha: isRead ? 0.8 : 0.5,
                                ),
                                offset: const Offset(4, 4),
                                blurRadius: 10,
                              ),
                              BoxShadow(
                                color: _shadowLight.withValues(
                                  alpha: isRead ? 0.5 : 1.0,
                                ),
                                offset: const Offset(-4, -4),
                                blurRadius: 10,
                              ),
                            ],
                            border: isRead
                                ? null
                                : Border.all(
                                    color: gradientColors[0].withValues(
                                      alpha: 0.2,
                                    ),
                                    width: 1,
                                  ),
                          ),
                          child: Stack(
                            children: [
                              // Garis indikator belum dibaca
                              if (!isRead)
                                Positioned(
                                  left: 0,
                                  top: 0,
                                  bottom: 0,
                                  child: Container(
                                    width: 4,
                                    decoration: BoxDecoration(
                                      color: gradientColors[0],
                                      borderRadius: const BorderRadius.only(
                                        topLeft: Radius.circular(20),
                                        bottomLeft: Radius.circular(20),
                                      ),
                                    ),
                                  ),
                                ),
                              Padding(
                                padding: const EdgeInsets.all(18),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Icon dengan Gradient
                                    Container(
                                      width: 50,
                                      height: 50,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: isRead
                                              ? [
                                                  Colors.grey.shade400,
                                                  Colors.grey.shade300,
                                                ]
                                              : gradientColors,
                                        ),
                                        borderRadius: BorderRadius.circular(15),
                                        boxShadow: isRead
                                            ? null
                                            : [
                                                BoxShadow(
                                                  color: gradientColors[1]
                                                      .withValues(alpha: 0.4),
                                                  blurRadius: 10,
                                                  offset: const Offset(0, 5),
                                                ),
                                              ],
                                      ),
                                      child: Icon(
                                        icon,
                                        color: Colors.white,
                                        size: 26,
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            notif.title,
                                            style: TextStyle(
                                              fontSize: 17,
                                              fontWeight: isRead
                                                  ? FontWeight.w600
                                                  : FontWeight.w800,
                                              color: isRead
                                                  ? Colors.grey[700]
                                                  : Colors.grey[900],
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            notif.message,
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: isRead
                                                  ? Colors.grey[500]
                                                  : Colors.grey[700],
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              Icon(
                                                Icons
                                                    .access_time_filled_rounded,
                                                size: 14,
                                                color: Colors.grey[400],
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                _formatDateTime(
                                                  notif.createdAt,
                                                ),
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey[500],
                                                  fontWeight: isRead
                                                      ? FontWeight.normal
                                                      : FontWeight.w600,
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
                            ],
                          ),
                        ),
                      ),
                    );
                  }, childCount: notifications.length),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
