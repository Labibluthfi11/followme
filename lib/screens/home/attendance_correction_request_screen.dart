import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api.service.dart';
import '../../models/absensi_model.dart';

class AttendanceCorrectionRequestScreen extends StatefulWidget {
  const AttendanceCorrectionRequestScreen({super.key});

  @override
  State<AttendanceCorrectionRequestScreen> createState() =>
      _AttendanceCorrectionRequestScreenState();
}

class _AttendanceCorrectionRequestScreenState
    extends State<AttendanceCorrectionRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  late Future<List<Absensi>> _recordsFuture;
  late DateTime _selectedMonth;
  int? _selectedAbsensiId;
  TimeOfDay? _requestedCheckIn;
  TimeOfDay? _requestedCheckOut;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
    _recordsFuture = context.read<ApiService>().getHistoryAbsensi(
      month: now.month,
      year: now.year,
    );
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _selectTime({required bool checkIn}) async {
    final selected = await showTimePicker(
      context: context,
      initialTime: checkIn
          ? (_requestedCheckIn ?? const TimeOfDay(hour: 8, minute: 0))
          : (_requestedCheckOut ?? const TimeOfDay(hour: 17, minute: 0)),
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (checkIn) {
        _requestedCheckIn = selected;
      } else {
        _requestedCheckOut = selected;
      }
    });
  }

  DateTime? _attendanceDate(Absensi record) {
    final value = record.checkInAt ?? record.checkOutAt ?? record.createdAt;
    return value == null ? null : DateTime.tryParse(value);
  }

  String _formatTime(TimeOfDay? time) {
    if (time == null) return 'Pilih jam';
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  String? _toIsoDateTime(TimeOfDay? time, Absensi record) {
    if (time == null) return null;
    final date = _attendanceDate(record);
    if (date == null) return null;
    return DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    ).toIso8601String();
  }

  Future<void> _selectMonth() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedMonth,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      helpText: 'Pilih tanggal pada bulan absensi',
    );
    if (selected == null || !mounted) return;
    final month = DateTime(selected.year, selected.month);
    setState(() {
      _selectedMonth = month;
      _selectedAbsensiId = null;
      _requestedCheckIn = null;
      _requestedCheckOut = null;
      _recordsFuture = context.read<ApiService>().getHistoryAbsensi(
        month: month.month,
        year: month.year,
      );
    });
  }

  Future<void> _submit(List<Absensi> records) async {
    if (!_formKey.currentState!.validate()) return;
    final matches = records.where((record) => record.id == _selectedAbsensiId);
    if (matches.isEmpty) return;
    final selected = matches.first;

    setState(() => _submitting = true);
    final result = await context.read<ApiService>().submitAttendanceCorrection(
      absensiId: selected.id,
      requestedCheckIn: _toIsoDateTime(_requestedCheckIn, selected),
      requestedCheckOut: _toIsoDateTime(_requestedCheckOut, selected),
      reason: _reasonController.text.trim(),
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result['message']?.toString() ?? 'Pengajuan koreksi selesai.',
        ),
      ),
    );
    if (result['success'] == true) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Koreksi absensi')),
      body: Column(
        children: [
          ListTile(
            title: Text(
              'Bulan absensi: ${_selectedMonth.month.toString().padLeft(2, '0')}/${_selectedMonth.year}',
            ),
            trailing: IconButton(
              tooltip: 'Pilih bulan absensi',
              onPressed: _selectMonth,
              icon: const Icon(Icons.calendar_month),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Absensi>>(
              future: _recordsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Riwayat absensi gagal dimuat: ${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                final records = (snapshot.data ?? const <Absensi>[])
                    .where((record) => _attendanceDate(record) != null)
                    .toList();
                if (records.isEmpty) {
                  return const Center(
                    child: Text('Tidak ada data absensi pada bulan ini.'),
                  );
                }
                _selectedAbsensiId ??= records.first.id;
                return Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      DropdownButtonFormField<int>(
                        initialValue: _selectedAbsensiId,
                        decoration: const InputDecoration(
                          labelText: 'Tanggal absensi',
                          border: OutlineInputBorder(),
                        ),
                        items: records.map((record) {
                          final date = _attendanceDate(record);
                          final label = date == null
                              ? 'Absensi #${record.id}'
                              : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
                          return DropdownMenuItem(
                            value: record.id,
                            child: Text('$label • ${record.status}'),
                          );
                        }).toList(),
                        onChanged: (id) =>
                            setState(() => _selectedAbsensiId = id),
                      ),
                      const SizedBox(height: 16),
                      _timeTile(
                        title: 'Jam clock in yang benar',
                        time: _requestedCheckIn,
                        onTap: () => _selectTime(checkIn: true),
                        onClear: () => setState(() => _requestedCheckIn = null),
                      ),
                      _timeTile(
                        title: 'Jam clock out yang benar',
                        time: _requestedCheckOut,
                        onTap: () => _selectTime(checkIn: false),
                        onClear: () =>
                            setState(() => _requestedCheckOut = null),
                      ),
                      TextFormField(
                        controller: _reasonController,
                        minLines: 3,
                        maxLines: 5,
                        decoration: const InputDecoration(
                          labelText: 'Alasan koreksi',
                          alignLabelWithHint: true,
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (_requestedCheckIn == null &&
                              _requestedCheckOut == null) {
                            return 'Pilih setidaknya satu jam yang perlu dikoreksi.';
                          }
                          if ((value ?? '').trim().length < 5) {
                            return 'Alasan minimal 5 karakter.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _submitting ? null : () => _submit(records),
                        child: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Kirim pengajuan'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeTile({
    required String title,
    required TimeOfDay? time,
    required VoidCallback onTap,
    required VoidCallback onClear,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(_formatTime(time)),
      onTap: onTap,
      trailing: time == null
          ? const Icon(Icons.access_time)
          : IconButton(
              tooltip: 'Hapus pilihan jam',
              onPressed: onClear,
              icon: const Icon(Icons.close),
            ),
    );
  }
}
