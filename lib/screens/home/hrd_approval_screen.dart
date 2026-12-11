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
        title: const Text('Approval HRD'),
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
            const SizedBox(height: 18),
            Text(
              'Antrean pengajuan',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: _statuses.entries.map((entry) {
                final selected = _status == entry.key;
                return ChoiceChip(
                  label: Text(entry.value),
                  selected: selected,
                  onSelected: (value) {
                    if (!value) return;
                    setState(() {
                      _status = entry.key;
                      _selected.clear();
                    });
                    _loadRequests();
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(
                labelText: 'Jenis pengajuan',
                prefixIcon: Icon(Icons.category_outlined),
                border: OutlineInputBorder(),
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
                labelText: 'Cari nama karyawan',
                prefixIcon: const Icon(Icons.search_rounded),
                border: const OutlineInputBorder(),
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
            if (!_loading && _error == null)
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  '${_items.length} dari ${_totalCount ?? _items.length} pengajuan',
                  style: theme.textTheme.bodySmall,
                ),
              ),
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

  Widget _buildOverview(ThemeData theme) => Card(
    clipBehavior: Clip.antiAlias,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFE9F2FF), Color(0xFFF7FAFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 25,
            backgroundColor: Color(0xFFD4E5FF),
            child: Icon(Icons.fact_check_rounded, color: Color(0xFF245B9A)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pusat persetujuan HRD',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Antrean dari sistem yang sama dengan web.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            children: [
              Text(
                '$_pendingCount',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: const Color(0xFF245B9A),
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text('Menunggu', style: theme.textTheme.labelSmall),
            ],
          ),
        ],
      ),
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
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(item),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _statusIcon(status),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['employee_name']?.toString() ?? 'Karyawan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _labelChip(
                          _types[item['request_type']] ??
                              item['request_type']?.toString() ??
                              'Pengajuan',
                        ),
                        _labelChip(_statuses[status] ?? status),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _dateRange(startDate, endDate),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (item['reason']?.toString().trim().isNotEmpty == true)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          item['reason'].toString(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    if (ownRequest)
                      const Padding(
                        padding: EdgeInsets.only(top: 5),
                        child: Text(
                          'Pengajuan sendiri — tidak dapat diproses',
                          style: TextStyle(
                            color: Color(0xFF9A5A00),
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (canSelect)
                Checkbox(
                  value: _selected.containsKey(key),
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _labelChip(String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xFFF1F4F8),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
    ),
  );

  String _dateRange(String? start, String? end) {
    final startLabel = _formatDate(start);
    if (end == null || end.isEmpty || end == start) return startLabel;
    return '$startLabel — ${_formatDate(end)}';
  }

  Widget _statusIcon(String? status) {
    final color = switch (status) {
      'approved' => Colors.green,
      'rejected' => Colors.red,
      'cancelled' => Colors.grey,
      _ => Colors.orange,
    };
    return CircleAvatar(
      backgroundColor: color.withValues(alpha: 0.12),
      child: Icon(Icons.assignment_outlined, color: color),
    );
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
      appBar: AppBar(title: const Text('Detail pengajuan')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(child: Text(_error!))
          : _buildContent(type, canProcess),
    );
  }

  Widget _buildContent(String type, bool canProcess) {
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
        if (canProcess) ...[
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _processing ? null : () => _decide('reject'),
                  child: const Text('Tolak'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _processing ? null : () => _decide('approve'),
                  child: _processing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Setujui'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  String _formatDetailDate(dynamic value, {bool includeTime = false}) {
    return _formatApprovalDate(value, includeTime: includeTime);
  }

  Widget _detailRow(String label, String value) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 4),
          SelectableText(value),
        ],
      ),
    ),
  );
}
