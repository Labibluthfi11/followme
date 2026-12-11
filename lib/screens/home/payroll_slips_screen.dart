import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../api/api.service.dart';
import '../../core/constants/demo_preview.dart';
import '../../core/exceptions/app_exception.dart';
import '../../models/payroll_slip_model.dart';

class PayrollSlipsScreen extends StatefulWidget {
  const PayrollSlipsScreen({super.key});

  @override
  State<PayrollSlipsScreen> createState() => _PayrollSlipsScreenState();
}

class _PayrollSlipsScreenState extends State<PayrollSlipsScreen> {
  late Future<List<PayrollSlipModel>> _slipsFuture;
  final Set<int> _downloadingIds = {};
  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    _slipsFuture = _loadSlips();
  }

  Future<List<PayrollSlipModel>> _loadSlips() async {
    if (DemoPreview.enabled) return const [];
    final data = await context.read<ApiService>().fetchPayrollSlips();
    return data.map(PayrollSlipModel.fromJson).toList(growable: false);
  }

  Future<void> _refresh() async {
    setState(() => _slipsFuture = _loadSlips());
    await _slipsFuture;
  }

  Future<void> _download(PayrollSlipModel slip) async {
    final api = context.read<ApiService>();
    setState(() => _downloadingIds.add(slip.id));
    try {
      if (!slip.isSigned) {
        final signature = await showDialog<Uint8List>(
          context: context,
          builder: (_) => _SignPayrollDialog(periodLabel: slip.periodLabel),
        );
        if (signature == null || !mounted) return;

        await api.signPayrollSlip(slip.id, signature);
        if (!mounted) return;
        await _refresh();
        if (!mounted) return;
      }

      final bytes = await api.downloadPayrollSlip(slip.id);
      final path = await FilePicker.saveFile(
        dialogTitle: 'Simpan slip gaji',
        fileName: '${slip.slipNumber}.pdf',
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        bytes: bytes,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            path == null
                ? 'Penyimpanan slip dibatalkan.'
                : 'Slip gaji berhasil disimpan.',
          ),
        ),
      );
    } on AppException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan slip gaji: $error')),
      );
    } finally {
      if (mounted) setState(() => _downloadingIds.remove(slip.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Slip Gaji'),
        actions: [
          IconButton(
            onPressed: _refresh,
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FutureBuilder<List<PayrollSlipModel>>(
        future: _slipsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            return _MessageState(
              message: error is AppException
                  ? error.message
                  : 'Slip gaji gagal dimuat. Coba lagi.',
              actionLabel: 'Coba lagi',
              onAction: _refresh,
            );
          }

          final slips = snapshot.data ?? const [];
          if (slips.isEmpty) {
            return const _MessageState(
              message: 'Slip gaji yang dikirim HRD akan muncul di sini.',
            );
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: slips.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) => _slipCard(slips[index]),
            ),
          );
        },
      ),
    );
  }

  Widget _slipCard(PayrollSlipModel slip) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.receipt_long_rounded),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    slip.periodLabel,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const Icon(Icons.check_circle, color: Colors.green),
              ],
            ),
            const SizedBox(height: 8),
            Text('${slip.slipNumber} • ${slip.workDays} hari kerja'),
            const SizedBox(height: 8),
            Text(
              slip.isSigned
                  ? 'Sudah ditandatangani ${DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(slip.signedAt!.toLocal())}'
                  : 'Tanda tangan diperlukan sebelum slip dibuka.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: slip.isSigned ? Colors.green : Colors.orange.shade800,
              ),
            ),
            const SizedBox(height: 12),
            if (slip.isSigned && slip.netPay != null) ...[
              Text(
                _currency.format(slip.netPay),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ] else ...[
              const Row(
                children: [
                  Icon(Icons.lock_outline_rounded, size: 20),
                  SizedBox(width: 8),
                  Text('Nominal gaji tersembunyi'),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Tanda tangani untuk melihat nominal dan rincian slip.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 4),
            Text(
              slip.isApproved
                  ? 'Disetujui • belum dibayar'
                  : slip.paidAt == null
                  ? 'Status pembayaran belum tercatat'
                  : 'Dibayar ${DateFormat('d MMM yyyy', 'id_ID').format(slip.paidAt!.toLocal())}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (slip.isSigned) ...[
              const SizedBox(height: 12),
              Text(
                'Rincian gaji per hari',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              if (slip.dailyDetails.isEmpty)
                Text(
                  'Tidak ada hari kerja tercatat.',
                  style: Theme.of(context).textTheme.bodySmall,
                )
              else
                ...slip.dailyDetails.map((detail) {
                  final date = DateFormat(
                    'd MMM yyyy',
                    'id_ID',
                  ).format(detail.workDate.toLocal());
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          date,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          'Gaji harian ${_currency.format(detail.dailyRate)}',
                        ),
                        Text(
                          'Terlambat ${detail.lateMinutes} menit • Potongan ${_currency.format(detail.lateDeduction)}',
                        ),
                        Text(
                          'Gaji hari itu ${_currency.format(detail.netPay)}',
                        ),
                      ],
                    ),
                  );
                }),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _downloadingIds.contains(slip.id)
                    ? null
                    : () => _download(slip),
                icon: _downloadingIds.contains(slip.id)
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        slip.isSigned
                            ? Icons.download_rounded
                            : Icons.draw_rounded,
                      ),
                label: Text(
                  slip.isSigned ? 'Unduh PDF' : 'Tanda tangani & unduh PDF',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SignPayrollDialog extends StatefulWidget {
  const _SignPayrollDialog({required this.periodLabel});

  final String periodLabel;

  @override
  State<_SignPayrollDialog> createState() => _SignPayrollDialogState();
}

class _SignPayrollDialogState extends State<_SignPayrollDialog> {
  final _signaturePadKey = GlobalKey<_SignaturePadState>();
  bool _acknowledged = false;
  bool _saving = false;

  Future<void> _submit() async {
    final signaturePad = _signaturePadKey.currentState!;
    if (!signaturePad.hasSignature || !_acknowledged) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Buat tanda tangan dan centang pernyataan terlebih dahulu.',
          ),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final signature = await signaturePad.toPngBytes();
      if (mounted) Navigator.of(context).pop(signature);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Tanda tangan gagal diproses: $error')),
      );
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tanda tangan slip gaji'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.periodLabel),
            const SizedBox(height: 8),
            const Text('Tanda tangan dengan jari di area berikut:'),
            const SizedBox(height: 8),
            _SignaturePad(
              key: _signaturePadKey,
              onChanged: () => setState(() {}),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _saving
                    ? null
                    : _signaturePadKey.currentState?.clear,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Ulangi'),
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _acknowledged,
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _acknowledged = value ?? false),
              title: const Text(
                'Saya menyatakan tanda tangan ini digunakan sebagai bukti persetujuan untuk membuka slip gaji periode ini.',
              ),
              controlAffinity: ListTileControlAffinity.leading,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Tanda tangani & unduh PDF'),
        ),
      ],
    );
  }
}

class _SignaturePad extends StatefulWidget {
  const _SignaturePad({super.key, required this.onChanged});

  final VoidCallback onChanged;

  @override
  State<_SignaturePad> createState() => _SignaturePadState();
}

class _SignaturePadState extends State<_SignaturePad> {
  final List<List<Offset>> _strokes = [];
  Size _size = Size.zero;

  bool get hasSignature => _strokes.any((stroke) => stroke.isNotEmpty);

  void clear() {
    setState(_strokes.clear);
    widget.onChanged();
  }

  Future<Uint8List> toPngBytes() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(2);
    canvas.drawRect(Offset.zero & _size, Paint()..color = Colors.white);
    _paintStrokes(canvas, _strokes);
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      (_size.width * 2).ceil(),
      (_size.height * 2).ceil(),
    );
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    if (byteData == null) {
      throw StateError('Tidak dapat membuat gambar tanda tangan.');
    }
    return byteData.buffer.asUint8List();
  }

  void _startStroke(Offset point) {
    setState(() => _strokes.add([point]));
    widget.onChanged();
  }

  void _extendStroke(Offset point) {
    if (_strokes.isEmpty) return;
    setState(() => _strokes.last.add(point));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _size = Size(constraints.maxWidth, 160);
        return GestureDetector(
          onPanStart: (details) => _startStroke(details.localPosition),
          onPanUpdate: (details) => _extendStroke(details.localPosition),
          child: SizedBox(
            width: double.infinity,
            height: _size.height,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Theme.of(context).dividerColor),
                borderRadius: BorderRadius.circular(8),
              ),
              child: CustomPaint(
                painter: _SignaturePainter(_strokes),
                size: _size,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SignaturePainter extends CustomPainter {
  const _SignaturePainter(this.strokes);

  final List<List<Offset>> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    _paintStrokes(canvas, strokes);
  }

  @override
  bool shouldRepaint(_SignaturePainter oldDelegate) => true;
}

void _paintStrokes(Canvas canvas, List<List<Offset>> strokes) {
  final paint = Paint()
    ..color = Colors.black
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;

  for (final stroke in strokes) {
    if (stroke.length == 1) {
      canvas.drawCircle(stroke.single, 1.5, paint..style = PaintingStyle.fill);
      paint.style = PaintingStyle.stroke;
      continue;
    }
    for (var index = 1; index < stroke.length; index++) {
      canvas.drawLine(stroke[index - 1], stroke[index], paint);
    }
  }
}

class _MessageState extends StatelessWidget {
  const _MessageState({required this.message, this.actionLabel, this.onAction});

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.receipt_long_outlined, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            if (actionLabel != null) ...[
              const SizedBox(height: 12),
              TextButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
