import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../api/api.service.dart';

const _indonesianMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String _formatApprovalDate(dynamic value, {bool includeTime = false}) {
  if (value == null || value.toString().isEmpty) return '—';
  final date = DateTime.tryParse(value.toString());
  if (date == null) return value.toString();
  final local = date.toLocal();
  final dateLabel =
      '${local.day} ${_indonesianMonths[local.month - 1]} ${local.year}';
  if (!includeTime) return dateLabel;
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$dateLabel, $hour:$minute';
}

class HrdApprovalScreen extends StatefulWidget {
  const HrdApprovalScreen({super.key});

  @override
  State<HrdApprovalScreen> createState() => _HrdApprovalScreenState();
}

class _HrdApprovalScreenState extends State<HrdApprovalScreen> {
  static const _statuses = {
    'all': 'Semua status',
    'pending': 'Menunggu',
    'approved': 'Disetujui',
    'rejected': 'Ditolak',
    'cancelled': 'Dibatalkan',
  };
  static const _types = {
    'all': 'Semua jenis',
    'izin': 'Izin',
    'sakit': 'Sakit',
    'cuti': 'Cuti',
    'lembur': 'Lembur',
    'attendance_correction': 'Koreksi absensi',
  };

  final _employeeController = TextEditingController();
  final _selected = <String, Map<String, dynamic>>{};
  List<Map<String, dynamic>> _items = [];
  String _status = 'pending';
  String _type = 'all';
  String? _from;
  String? _to;
  String? _error;
  int _pendingCount = 0;
  int? _totalCount;
  int _page = 1;
  int _lastPage = 1;
  bool _loading = true;
  bool _bulkLoading = false;
  int _loadRequestId = 0;

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  @override
  void dispose() {
    _employeeController.dispose();
    super.dispose();
  }

  Future<void> _loadRequests({int page = 1}) async {
    final requestId = ++_loadRequestId;
    setState(() {
      _loading = true;
      _error = null;
      _page = page;
    });
    final result = await context.read<ApiService>().fetchHrdApprovalRequests(
      status: _status == 'all' ? null : _status,
      type: _type,
      from: _from,
      to: _to,
      employee: _employeeController.text,
      page: page,
    );
    if (!mounted || requestId != _loadRequestId) return;
    final dynamic data = result['data'];
    final dynamic meta = result['meta'];
    setState(() {
      _loading = false;
      if (result['success'] == true && data is List) {
        _items = data
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        final visibleKeys = _items.map(_itemKey).toSet();
        _selected.removeWhere((key, _) => !visibleKeys.contains(key));
        final metaMap = meta is Map<String, dynamic> ? meta : {};
        _pendingCount = int.tryParse('${metaMap['pending_count']}') ?? 0;
        _totalCount = int.tryParse('${metaMap['total']}');
        _lastPage = int.tryParse('${metaMap['last_page']}') ?? 1;
      } else {
        _items = [];
        _error = result['message']?.toString() ?? 'Gagal memuat pengajuan.';
      }
    });
  }

  String _itemKey(Map<String, dynamic> item) =>
      '${item['subject_type']}:${item['subject_id']}';

  bool _isOwnRequest(Map<String, dynamic> item) =>
      item['is_own_request'] == true;

  Future<void> _selectDateRange() async {
    final now = DateTime.now();
    final initialStart = _from == null ? now : DateTime.tryParse(_from!) ?? now;
    final initialEnd = _to == null ? now : DateTime.tryParse(_to!) ?? now;
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2018),
      lastDate: DateTime(now.year + 5),
      initialDateRange: DateTimeRange(
        start: initialStart.isAfter(initialEnd) ? initialEnd : initialStart,
        end: initialEnd.isBefore(initialStart) ? initialStart : initialEnd,
      ),
    );
    if (range == null || !mounted) return;
    setState(() {
      _from = DateFormat('yyyy-MM-dd').format(range.start);
      _to = DateFormat('yyyy-MM-dd').format(range.end);
    });
    await _loadRequests();
  }

  Future<void> _openDetail(Map<String, dynamic> item) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => HrdApprovalDetailScreen(item: item)),
    );
    if (changed == true && mounted) {
      setState(() => _selected.remove(_itemKey(item)));
      await _loadRequests(page: _page);
    }
  }

  Future<void> _bulkApprove() async {
    if (_selected.isEmpty || _bulkLoading) return;
    final shouldApprove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Setujui pengajuan terpilih?'),
        content: Text(
          '${_selected.length} pengajuan akan diproses mengikuti aturan yang sama seperti di web.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Setujui'),
          ),
        ],
      ),
    );
    if (shouldApprove != true || !mounted) return;
    setState(() => _bulkLoading = true);
    final result = await context.read<ApiService>().bulkApproveHrdRequests(
      _selected.values
          .map(
            (item) => {'type': item['subject_type'], 'id': item['subject_id']},
          )
          .toList(),
    );
    if (!mounted) return;
    setState(() => _bulkLoading = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result['message']?.toString() ?? 'Approval massal selesai.',
        ),
      ),
    );
    if (result['success'] == true) {
      final dynamic data = result['data'];
      if (data is List) {
        for (final entry in data.whereType<Map>()) {
          if (entry['success'] == true) {
            _selected.remove('${entry['type']}:${entry['id']}');
          }
        }
      }
      await _loadRequests(page: _page);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Approval'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _loading ? null : () => _loadRequests(page: _page),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadRequests(page: _page),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _buildOverview(theme),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Antrean pengajuan',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: const Color(0xFF18395B),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (!_loading && _error == null)
                  Text(
                    '${_totalCount ?? _items.length} total',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF78889A),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _statuses.entries.map((entry) {
                  final selected = _status == entry.key;
                  return Padding(
                    padding: const EdgeInsets.only(right: 7),
                    child: ChoiceChip(
                      label: Text(entry.value),
                      selected: selected,
                      showCheckmark: false,
                      selectedColor: const Color(0xFF18395B),
                      backgroundColor: Colors.white,
                      labelStyle: TextStyle(
                        color: selected
                            ? Colors.white
                            : const Color(0xFF65768A),
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                      side: BorderSide(
                        color: selected
                            ? const Color(0xFF18395B)
                            : const Color(0xFFE6EBF1),
                      ),
                      onSelected: (value) {
                        if (!value) return;
                        setState(() {
                          _status = entry.key;
                          _selected.clear();
                        });
                        _loadRequests();
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(
                labelText: 'Jenis pengajuan',
                prefixIcon: Icon(Icons.category_outlined),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                ),
              ),
              items: _types.entries
                  .map(
                    (entry) => DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  _type = value;
                  _selected.clear();
                });
                _loadRequests();
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _employeeController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _loadRequests(),
              decoration: InputDecoration(
                hintText: 'Cari nama karyawan atau alasan',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFFE8EDF3)),
                ),
                suffixIcon: IconButton(
                  tooltip: 'Cari',
                  onPressed: _loading ? null : () => _loadRequests(),
                  icon: const Icon(Icons.arrow_forward_rounded),
                ),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _loading ? null : _selectDateRange,
              icon: const Icon(Icons.date_range_rounded),
              label: Text(_dateFilterLabel),
            ),
            if (_hasActiveFilters)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _type = 'all';
                      _employeeController.clear();
                      _from = null;
                      _to = null;
                      _selected.clear();
                    });
                    _loadRequests();
                  },
                  icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                  label: const Text('Reset filter'),
                ),
              ),
            if (_selected.isNotEmpty && _status == 'pending')
              FilledButton.icon(
                onPressed: _bulkLoading || _loading ? null : _bulkApprove,
                icon: _bulkLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.done_all_rounded),
                label: Text('Setujui dipilih (${_selected.length})'),
              ),
            const SizedBox(height: 10),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_error != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const Icon(Icons.cloud_off_rounded, size: 32),
                      const SizedBox(height: 8),
                      Text(_error!, textAlign: TextAlign.center),
                      TextButton.icon(
                        onPressed: () => _loadRequests(page: _page),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              )
            else if (_items.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Icon(Icons.inbox_outlined, size: 36),
                      SizedBox(height: 8),
                      Text(
                        'Tidak ada pengajuan untuk filter ini.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            else
              ..._items.map(_buildRequestTile),
            if (_lastPage > 1)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: _page > 1 && !_loading
                        ? () => _loadRequests(page: _page - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('Halaman $_page / $_lastPage'),
                  IconButton(
                    onPressed: _page < _lastPage && !_loading
                        ? () => _loadRequests(page: _page + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  bool get _hasActiveFilters =>
      _type != 'all' ||
      _employeeController.text.trim().isNotEmpty ||
      _from != null ||
      _to != null;

  String get _dateFilterLabel {
    if (_from == null || _to == null) return 'Filter rentang tanggal';
    return '${_formatDate(_from)} — ${_formatDate(_to)}';
  }

  String _formatDate(String? value) {
    return _formatApprovalDate(value);
  }

  Widget _buildOverview(ThemeData theme) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: const LinearGradient(
        colors: [Color(0xFF1D568D), Color(0xFF2C83D3)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF1C5D98).withValues(alpha: 0.18),
          blurRadius: 20,
          offset: const Offset(0, 9),
        ),
      ],
    ),
    child: Stack(
      children: [
        Positioned(
          right: -52,
          top: -85,
          child: Container(
            width: 170,
            height: 170,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'PERLU DITINJAU',
                    style: TextStyle(
                      color: Color(0xFFDCEEFF),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$_pendingCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 38,
                      height: 1,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'pengajuan menunggu keputusan',
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ],
              ),
            ),
            Container(
              width: 45,
              height: 45,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(
                Icons.fact_check_rounded,
                color: Colors.white,
                size: 23,
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _buildRequestTile(Map<String, dynamic> item) {
    final ownRequest = _isOwnRequest(item);
    final key = _itemKey(item);
    final status = item['status']?.toString() ?? 'pending';
    final startDate = item['starts_at']?.toString();
    final endDate = item['ends_at']?.toString();
    final canSelect =
        _status == 'pending' && status == 'pending' && !ownRequest;
    final employeeName = item['employee_name']?.toString() ?? 'Karyawan';
    final initials = employeeName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: const BorderSide(color: Color(0xFFE8EDF3)),
      ),
      child: InkWell(
        onTap: () => _openDetail(item),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: const Color(0xFFE9F1FB),
                foregroundColor: const Color(0xFF356A9D),
                child: Text(
                  initials.isEmpty ? 'K' : initials,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            employeeName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  color: const Color(0xFF26394D),
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                        if (canSelect)
                          SizedBox(
                            height: 28,
                            width: 28,
                            child: Checkbox(
                              value: _selected.containsKey(key),
                              visualDensity: VisualDensity.compact,
                              onChanged: (selected) {
                                setState(() {
                                  if (selected == true) {
                                    _selected[key] = item;
                                  } else {
                                    _selected.remove(key);
                                  }
                                });
                              },
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${_types[item['request_type']] ?? item['request_type'] ?? 'Pengajuan'} · ${_statuses[status] ?? status}',
                      style: const TextStyle(
                        color: Color(0xFF78889A),
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Text(
                      item['reason']?.toString().trim().isNotEmpty == true
                          ? item['reason'].toString()
                          : 'Tidak ada keterangan',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF53677D),
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 9),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _dateRange(startDate, endDate),
                            style: const TextStyle(
                              color: Color(0xFF8996A4),
                              fontSize: 10,
                            ),
                          ),
                        ),
                        const Text(
                          'Lihat detail  ›',
                          style: TextStyle(
                            color: Color(0xFF2874C6),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    if (ownRequest)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Pengajuan sendiri — tidak dapat diproses',
                          style: TextStyle(
                            color: Color(0xFF9A5A00),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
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
  }

  String _dateRange(String? start, String? end) {
    final startLabel = _formatDate(start);
    if (end == null || end.isEmpty || end == start) return startLabel;
    return '$startLabel — ${_formatDate(end)}';
  }
}

class HrdApprovalDetailScreen extends StatefulWidget {
  const HrdApprovalDetailScreen({required this.item, super.key});

  final Map<String, dynamic> item;

  @override
  State<HrdApprovalDetailScreen> createState() =>
      _HrdApprovalDetailScreenState();
}

class _HrdApprovalDetailScreenState extends State<HrdApprovalDetailScreen> {
  Map<String, dynamic>? _detail;
  bool _loading = true;
  bool _processing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    final result = await context.read<ApiService>().fetchHrdApprovalDetail(
      type: widget.item['subject_type'].toString(),
      id: int.parse(widget.item['subject_id'].toString()),
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result['success'] == true && result['data'] is Map<String, dynamic>) {
        _detail = result['data'] as Map<String, dynamic>;
      } else {
        _error = result['message']?.toString() ?? 'Gagal memuat detail.';
      }
    });
  }

  Future<void> _decide(String action) async {
    final apiService = context.read<ApiService>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    String? note;
    if (action == 'reject') {
      final controller = TextEditingController();
      final result = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Tolak pengajuan'),
          content: TextField(
            controller: controller,
            minLines: 2,
            maxLines: 4,
            maxLength: 2000,
            decoration: const InputDecoration(
              labelText: 'Catatan penolakan (wajib)',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (controller.text.trim().length < 5) return;
                Navigator.pop(context, controller.text.trim());
              },
              child: const Text('Tolak'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (result == null) return;
      note = result;
    }

    setState(() => _processing = true);
    final result = await apiService.decideHrdApproval(
      type: widget.item['subject_type'].toString(),
      id: int.parse(widget.item['subject_id'].toString()),
      action: action,
      note: note,
    );
    if (!mounted) return;
    setState(() => _processing = false);
    messenger.showSnackBar(
      SnackBar(
        content: Text(result['message']?.toString() ?? 'Pengajuan diproses.'),
      ),
    );
    if (result['success'] == true) {
      navigator.pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.item['subject_type']?.toString() ?? '';
    final detailOwnRequest = _detail?['is_own_request'] == true;
    final canProcess =
        widget.item['status'] == 'pending' && detailOwnRequest == false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail pengajuan'),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text(_error!))
          : _buildContent(type),
      bottomNavigationBar: !_loading && _error == null && canProcess
          ? _buildDecisionBar()
          : null,
    );
  }

  Widget _buildDecisionBar() => SafeArea(
    top: false,
    child: Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: Color(0xFFE8EDF3))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _processing ? null : () => _decide('reject'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFB64E55),
                side: const BorderSide(color: Color(0xFFF0C9CC)),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text('Tolak'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              onPressed: _processing ? null : () => _decide('approve'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF2874C6),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _processing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Setujui'),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildContent(String type) {
    final detail = _detail!;
    final user = detail['user'] is Map
        ? Map<String, dynamic>.from(detail['user'] as Map)
        : <String, dynamic>{};
    final history = detail['history'] is List
        ? (detail['history'] as List)
              .whereType<Map>()
              .map((entry) => Map<String, dynamic>.from(entry))
              .toList()
        : <Map<String, dynamic>>[];
    final status = detail['status']?.toString() ?? 'pending';
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user['name']?.toString() ?? 'Karyawan',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                if (user['departemen'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(user['departemen'].toString()),
                  ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Chip(
                      avatar: const Icon(Icons.assignment_outlined, size: 18),
                      label: Text(
                        _HrdApprovalScreenState._types[widget
                                .item['request_type']] ??
                            detail['type']?.toString() ??
                            'Pengajuan',
                      ),
                    ),
                    Chip(
                      avatar: const Icon(Icons.circle, size: 12),
                      label: Text(
                        _HrdApprovalScreenState._statuses[status] ?? status,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        _detailRow('Tanggal pengajuan', _formatDetailDate(detail['date'])),
        if (detail['end_date'] != null)
          _detailRow('Sampai', _formatDetailDate(detail['end_date'])),
        if (detail['created_at'] != null)
          _detailRow(
            'Diajukan pada',
            _formatDetailDate(detail['created_at'], includeTime: true),
          ),
        _detailRow('Alasan', detail['reason']?.toString() ?? '—'),
        if (detail['attachment'] != null)
          _detailRow('Lampiran', detail['attachment'].toString()),
        if (type == 'absensi') ...[
          _detailRow(
            'Jam masuk',
            _formatDetailDate(detail['check_in_at'], includeTime: true),
          ),
          _detailRow(
            'Jam pulang',
            _formatDetailDate(detail['check_out_at'], includeTime: true),
          ),
          if (detail['lembur_start'] != null)
            _detailRow(
              'Mulai lembur',
              _formatDetailDate(detail['lembur_start'], includeTime: true),
            ),
          if (detail['lembur_end'] != null)
            _detailRow(
              'Selesai lembur',
              _formatDetailDate(detail['lembur_end'], includeTime: true),
            ),
        ],
        if (type == 'attendance_correction') ...[
          _detailRow(
            'Clock in diminta',
            _formatDetailDate(detail['requested_check_in'], includeTime: true),
          ),
          _detailRow(
            'Clock out diminta',
            _formatDetailDate(detail['requested_check_out'], includeTime: true),
          ),
          _detailRow(
            'Clock in saat ini',
            _formatDetailDate(detail['current_check_in'], includeTime: true),
          ),
          _detailRow(
            'Clock out saat ini',
            _formatDetailDate(detail['current_check_out'], includeTime: true),
          ),
        ],
        const SizedBox(height: 16),
        Text('Riwayat status', style: Theme.of(context).textTheme.titleMedium),
        if (history.isEmpty)
          const ListTile(
            leading: Icon(Icons.history),
            title: Text('Belum ada tindakan approval tercatat.'),
          )
        else
          ...history.map(
            (entry) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.history),
              title: Text(
                '${_HrdApprovalScreenState._statuses[entry['status_before']] ?? entry['status_before'] ?? '—'} → ${_HrdApprovalScreenState._statuses[entry['status_after']] ?? entry['status_after'] ?? entry['action'] ?? '—'}',
              ),
              subtitle: Text(
                [
                  if (entry['approver'] != null) entry['approver'].toString(),
                  if (entry['note'] != null) entry['note'].toString(),
                  if (entry['acted_at'] != null)
                    _formatDetailDate(entry['acted_at'], includeTime: true),
                ].join('\n'),
              ),
            ),
          ),
      ],
    );
  }

  String _formatDetailDate(dynamic value, {bool includeTime = false}) {
    return _formatApprovalDate(value, includeTime: includeTime);
  }

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE8EDF3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF78889A),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          SelectableText(
            value,
            style: const TextStyle(
              color: Color(0xFF26394D),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}
