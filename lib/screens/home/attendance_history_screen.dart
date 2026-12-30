import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:absensi_app/providers/absensi_provider.dart';
import 'package:absensi_app/models/absensi_model.dart';
import 'package:absensi_app/screens/home/absensi_telat_form_screen.dart';
import 'package:absensi_app/providers/auth_provider.dart';
import 'package:intl/intl.dart';
import 'package:absensi_app/core/constants/demo_preview.dart';
import 'package:absensi_app/core/theme/app_colors.dart';

class AttendanceHistoryScreen extends StatefulWidget {
  const AttendanceHistoryScreen({super.key});

  @override
  State<AttendanceHistoryScreen> createState() =>
      _AttendanceHistoryScreenState();
}

class _AttendanceHistoryScreenState extends State<AttendanceHistoryScreen> {
  DateTime? _selectedDate;
  int? _selectedMonth;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    if (!DemoPreview.enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshData();
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshData() async {
    if (DemoPreview.enabled) return;
    final provider = Provider.of<AbsensiProvider>(context, listen: false);

    String? searchDateStr;
    if (_selectedDate != null) {
      searchDateStr = DateFormat('yyyy-MM-dd').format(_selectedDate!);
    }

    // Gunakan tahun sekarang jika hanya pilih bulan
    int? year;
    if (_selectedMonth != null) {
      year = DateTime.now().year;
    }

    await provider.fetchHistoryAbsensi(
      searchDate: searchDateStr,
      month: _selectedMonth,
      year: year,
    );

    if (mounted) setState(() {});
  }

  Future<void> _pickDate() async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            primaryColor: AppColors.primary,
            colorScheme: const ColorScheme.light(primary: AppColors.primary),
            buttonTheme: const ButtonThemeData(
              textTheme: ButtonTextTheme.primary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _selectedMonth = null;
        _searchQuery = '';
        _searchController.clear();
      });
      _refreshData();
    }
  }

  List<Absensi> get _filteredList {
    final list = Provider.of<AbsensiProvider>(context).myAbsensiList;
    if (_searchQuery.isEmpty) return list;

    final query = _searchQuery.toLowerCase().trim();
    return list.where((absensi) {
      final dateString = absensi.checkInAt ?? absensi.createdAt;
      if (dateString == null) return false;

      final dateValue = DateTime.parse(dateString).toLocal();
      final tanggalFormatted = DateFormat(
        'dd-MM-yyyy',
      ).format(dateValue).toLowerCase();
      final namaHari = DateFormat(
        'EEEE',
        'id_ID',
      ).format(dateValue).toLowerCase();
      final namaBulan = DateFormat(
        'MMMM',
        'id_ID',
      ).format(dateValue).toLowerCase();

      final status = (absensi.status).toLowerCase();
      final tipe = (absensi.tipe ?? '').toLowerCase();

      return tanggalFormatted.contains(query) ||
          namaHari.contains(query) ||
          namaBulan.contains(query) ||
          status.contains(query) ||
          tipe.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final absensiProvider = Provider.of<AbsensiProvider>(context);
    final userType =
        Provider.of<AuthProvider>(
          context,
          listen: false,
        ).user?.employmentType.toLowerCase() ??
        'freelance';
    final filteredList = _filteredList;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: RefreshIndicator(
        onRefresh: _refreshData,
        color: AppColors.primary,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            SliverAppBar(
              expandedHeight: 176,
              pinned: true,
              backgroundColor: AppColors.primaryDark,
              elevation: 0,
              surfaceTintColor: Colors.transparent,
              flexibleSpace: FlexibleSpaceBar(
                titlePadding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 18,
                ),
                title: const Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Riwayat Absensi',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        fontSize: 18,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Pantau catatan kehadiranmu',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
                background: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: AppColors.brandGradient,
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        top: -54,
                        right: -24,
                        child: Container(
                          width: 176,
                          height: 176,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.06),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 28,
                        right: 68,
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: AppColors.accent.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                if (_selectedDate != null ||
                    _selectedMonth != null ||
                    _searchQuery.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: IconButton(
                      tooltip: 'Hapus filter',
                      icon: const Icon(
                        Icons.restart_alt_rounded,
                        color: Colors.white,
                      ),
                      onPressed: () {
                        setState(() {
                          _selectedDate = null;
                          _selectedMonth = null;
                          _searchQuery = '';
                          _searchController.clear();
                        });
                        _refreshData();
                      },
                    ),
                  ),
              ],
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20.0,
                  vertical: 24.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFilterRow(),
                    const SizedBox(height: 28),
                    _buildHistoryHeader(filteredList.length),
                    const SizedBox(height: 14),

                    if (absensiProvider.isLoading)
                      _buildLoadingSkeleton()
                    else if (filteredList.isEmpty)
                      _buildEmptyState()
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: filteredList.length,
                        itemBuilder: (context, index) => _buildHistoryCard(
                          filteredList[index],
                          absensiProvider,
                          userType,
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

  Widget _buildFilterRow() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 2, bottom: 10),
          child: Text(
            'Cari riwayat',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: TextField(
            controller: _searchController,
            onChanged: (val) => setState(() => _searchQuery = val),
            style: const TextStyle(color: AppColors.ink, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Cari tanggal, hari, atau status',
              hintStyle: TextStyle(
                color: AppColors.mutedInk.withValues(alpha: 0.72),
                fontSize: 14,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppColors.primary,
              ),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.mutedInk,
                      ),
                      tooltip: 'Hapus pencarian',
                      onPressed: () => setState(() {
                        _searchController.clear();
                        _searchQuery = '';
                      }),
                    )
                  : null,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 15,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _selectedMonth,
                    hint: const Text(
                      'Pilih bulan',
                      style: TextStyle(fontSize: 14, color: AppColors.mutedInk),
                    ),
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.primary,
                    ),
                    isExpanded: true,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                    dropdownColor: AppColors.surface,
                    items: List.generate(
                      12,
                      (index) => DropdownMenuItem(
                        value: index + 1,
                        child: Text(
                          DateFormat(
                            'MMMM',
                            'id_ID',
                          ).format(DateTime(2024, index + 1)),
                        ),
                      ),
                    ),
                    onChanged: (val) {
                      setState(() {
                        _selectedMonth = val;
                        _selectedDate = null;
                        _searchQuery = '';
                        _searchController.clear();
                      });
                      _refreshData();
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Material(
              color: AppColors.surface,
              borderRadius: const BorderRadius.all(Radius.circular(14)),
              child: InkWell(
                borderRadius: const BorderRadius.all(Radius.circular(14)),
                onTap: _pickDate,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 52),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _selectedDate == null
                          ? AppColors.border
                          : AppColors.primary.withValues(alpha: 0.35),
                    ),
                    color: _selectedDate == null
                        ? AppColors.surface
                        : AppColors.primary.withValues(alpha: 0.06),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.calendar_month_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _selectedDate == null
                            ? 'Tanggal'
                            : DateFormat('dd MMM').format(_selectedDate!),
                        style: const TextStyle(
                          color: AppColors.primaryDark,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHistoryHeader(int totalRecords) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Aktivitas terbaru',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 3),
            Text(
              'Catatan kehadiranmu',
              style: TextStyle(color: AppColors.mutedInk, fontSize: 12),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.surfaceTint,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '$totalRecords catatan',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryDark,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryCard(
    Absensi absensi,
    AbsensiProvider provider,
    String userType,
  ) {
    final String? checkInAt = absensi.checkInAt;
    final String? checkOutAt = absensi.checkOutAt;
    final String status = absensi.status;
    final String? keterangan = absensi.keterangan;
    final String? statusApproval = absensi.statusApproval;
    final DateTime? checkInDate = checkInAt != null
        ? DateTime.parse(checkInAt).toLocal()
        : null;

    final String tanggal = checkInDate != null
        ? DateFormat('EEEE, dd MMM yyyy').format(checkInDate)
        : 'Tanggal Tidak Tersedia';
    final String jamMasuk = checkInAt != null
        ? DateFormat('HH:mm').format(checkInDate!)
        : '--:--';
    final String jamPulang = checkOutAt != null
        ? DateFormat('HH:mm').format(DateTime.parse(checkOutAt).toLocal())
        : '--:--';

    final Color statusColor = _getStatusColor(status);
    final bool isLeaveRecord =
        status.toLowerCase() == 'sakit' || status.toLowerCase() == 'izin';
    final bool needsApprovalDisplay =
        isLeaveRecord || absensi.tipe == 'lembur' || absensi.tipe == 'telat';

    String displayedStatusText = absensi.statusLabel.toUpperCase();
    Color displayedStatusColor = statusColor;

    if (needsApprovalDisplay) {
      final String approval = statusApproval?.toLowerCase() ?? 'pending';
      if (['pending', 'menunggu', 'waiting'].contains(approval)) {
        displayedStatusText = 'DI PROSES';
        displayedStatusColor = AppColors.warning;
      } else if (['approved', 'disetujui'].contains(approval)) {
        displayedStatusText = 'DISETUJUI';
        displayedStatusColor = AppColors.success;
      } else if (['rejected', 'ditolak'].contains(approval)) {
        displayedStatusText = 'DITOLAK';
        displayedStatusColor = AppColors.error;
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.035),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
        border: Border.all(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceTint,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.event_available_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    tanggal,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: displayedStatusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    displayedStatusText,
                    style: TextStyle(
                      color: displayedStatusColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.25,
                    ),
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Divider(height: 1, color: AppColors.border),
            ),
            if (isLeaveRecord) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surfaceTint.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.notes_rounded,
                      color: AppColors.primary,
                      size: 18,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        keterangan ?? 'Tanpa keterangan khusus.',
                        style: const TextStyle(
                          color: AppColors.mutedInk,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _buildTimeDetail(
                Icons.access_time_rounded,
                'WAKTU PENGAJUAN',
                jamMasuk,
                AppColors.primary,
              ),
            ] else
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: _buildTimeDetail(
                        Icons.login_rounded,
                        'MASUK',
                        jamMasuk,
                        AppColors.success,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: _buildTimeDetail(
                        Icons.logout_rounded,
                        'PULANG',
                        jamPulang,
                        AppColors.error,
                      ),
                    ),
                  ),
                ],
              ),
            if ([
                  'rejected',
                  'ditolak',
                ].contains(statusApproval?.toLowerCase()) &&
                absensi.catatanAdmin?.trim().isNotEmpty == true) ...[
              const SizedBox(height: 13),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.16),
                  ),
                ),
                child: Text(
                  'Catatan HRD: ${absensi.catatanAdmin}',
                  style: const TextStyle(
                    color: AppColors.error,
                    fontSize: 12,
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            if (absensi.isLate == true &&
                userType != 'organik' &&
                userType != 'magang' &&
                absensi.lateDurationText != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E7),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFF2D28B)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          color: AppColors.warning,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Terlambat ${absensi.lateDurationText}',
                            style: const TextStyle(
                              color: AppColors.warning,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (absensi.tipe != 'telat' && userType != 'organik') ...[
                      const SizedBox(height: 9),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            foregroundColor: AppColors.primaryDark,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AbsensiTelatFormScreen(
                                absensiHariIni: absensi,
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.edit_note_rounded, size: 18),
                          label: const Text('Ajukan alasan'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (needsApprovalDisplay &&
                absensi.workflowStatus != null &&
                absensi.workflowStatus!.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Divider(height: 1, color: AppColors.border),
              ),
              const Text(
                'Proses validasi',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              _buildWorkflowWidget(absensi.workflowStatus!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildWorkflowWidget(Map<String, dynamic> workflow) {
    if (workflow.isEmpty) return const SizedBox.shrink();

    String prettyName(String key) {
      final normalized = key.toLowerCase();
      if (normalized.contains('supervisor') || normalized.contains('yuli')) {
        return 'Supervisor';
      }
      if (normalized.contains('manager') || normalized.contains('nu')) {
        return 'Manager';
      }
      if (normalized.contains('hrga') || normalized.contains('nadya')) {
        return 'HRGA';
      }
      return normalized[0].toUpperCase() + normalized.substring(1);
    }

    final Map<String, String> latestStatus = {};
    workflow.forEach((key, value) {
      latestStatus[key.split('.').first.toLowerCase()] = (value ?? '')
          .toString()
          .toLowerCase();
    });

    final order = ['supervisor', 'manager', 'hrga'];
    final sortedEntries = order
        .where((r) => latestStatus.containsKey(r))
        .map((r) => MapEntry(r, latestStatus[r]!))
        .toList();

    return Column(
      children: sortedEntries.map((entry) {
        final role = prettyName(entry.key);
        final status = entry.value;
        Color color = const Color(0xFFF59E0B);
        IconData icon = Icons.schedule_rounded;
        String text = 'Menunggu';

        if (status.contains('approve') || status.contains('disetujui')) {
          color = const Color(0xFF10B981);
          icon = Icons.check_circle_rounded;
          text = 'Disetujui';
        } else if (status.contains('reject') || status.contains('ditolak')) {
          color = const Color(0xFFEF4444);
          icon = Icons.cancel_rounded;
          text = 'Ditolak';
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  role,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTimeDetail(
    IconData icon,
    String label,
    String time,
    Color color,
  ) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.mutedInk,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                time,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color _getStatusColor(String? status) {
    switch (status?.toLowerCase()) {
      case 'hadir':
        return AppColors.success;
      case 'telat':
        return AppColors.warning;
      case 'izin':
        return AppColors.info;
      case 'sakit':
        return AppColors.info;
      case 'tanpa keterangan':
        return AppColors.error;
      case 'lembur':
        return AppColors.overtime;
      default:
        return AppColors.mutedInk;
    }
  }

  Widget _buildLoadingSkeleton() {
    return Column(
      children: List.generate(
        3,
        (index) => Container(
          margin: const EdgeInsets.only(bottom: 14),
          height: 162,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 135,
                      height: 13,
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      width: 70,
                      height: 25,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceTint,
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 58,
                        decoration: BoxDecoration(
                          color: AppColors.canvas,
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        height: 58,
                        decoration: BoxDecoration(
                          color: AppColors.canvas,
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Center(
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: AppColors.surfaceTint,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Icon(
                  Icons.event_note_rounded,
                  color: AppColors.primary,
                  size: 32,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                _searchQuery.isNotEmpty
                    ? 'Pencarian tidak ditemukan'
                    : 'Belum ada riwayat',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                _searchQuery.isNotEmpty
                    ? 'Coba kata kunci lain atau hapus filter yang dipilih.'
                    : 'Catatan kehadiranmu akan muncul di sini.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.mutedInk,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
