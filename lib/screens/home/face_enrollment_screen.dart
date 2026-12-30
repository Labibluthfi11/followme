import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:universal_io/io.dart';

import '../../api/api.service.dart';
import 'custom_camera_screen.dart';

class FaceEnrollmentScreen extends StatefulWidget {
  const FaceEnrollmentScreen({super.key});

  @override
  State<FaceEnrollmentScreen> createState() => _FaceEnrollmentScreenState();
}

class _FaceEnrollmentScreenState extends State<FaceEnrollmentScreen> {
  late Future<Map<String, dynamic>> _statusFuture;
  File? _photo;
  bool _consent = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _statusFuture = _loadStatus();
  }

  Future<Map<String, dynamic>> _loadStatus() async {
    final result = await context.read<ApiService>().getFaceEnrollmentStatus();
    if (result['success'] != true) {
      throw Exception(result['message'] ?? 'Gagal memuat status wajah.');
    }

    return Map<String, dynamic>.from(result['data'] as Map);
  }

  Future<void> _capturePhoto() async {
    final photo = await Navigator.of(
      context,
    ).push<File>(MaterialPageRoute(builder: (_) => const CustomCameraScreen()));
    if (photo != null && mounted) {
      final previousPhoto = _photo;
      setState(() => _photo = photo);
      if (previousPhoto != null && previousPhoto.path != photo.path) {
        final cleanupError = await _deleteTemporaryPhoto(previousPhoto);
        if (cleanupError != null && mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(cleanupError)));
        }
      }
    }
  }

  Future<void> _submit() async {
    if (!_consent || _photo == null || _isSubmitting) return;
    final photo = _photo!;
    setState(() => _isSubmitting = true);
    final result = await context.read<ApiService>().submitFaceEnrollment(
      photo: photo,
    );
    final cleanupError = await _deleteTemporaryPhoto(photo);
    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      _photo = null;
      if (result['success'] == true) {
        _consent = false;
        _statusFuture = _loadStatus();
      }
    });
    final message = cleanupError == null
        ? result['message'] ?? 'Pendaftaran diproses.'
        : '${result['message'] ?? 'Pendaftaran diproses.'} $cleanupError';
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message.toString())));
  }

  Future<String?> _deleteTemporaryPhoto(File photo) async {
    try {
      await photo.delete();
      return null;
    } on FileSystemException catch (error) {
      debugPrint('Failed to delete temporary face enrollment photo: $error');
      return 'Selfie sementara tidak dapat dihapus otomatis. Hapus file tersebut dari perangkat.';
    }
  }

  void _updateConsent(bool consent) {
    final photo = _photo;
    setState(() {
      _consent = consent;
      if (!consent) _photo = null;
    });
    if (!consent && photo != null) {
      unawaited(
        _deleteTemporaryPhoto(photo).then((cleanupError) {
          if (cleanupError != null && mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(cleanupError)));
          }
        }),
      );
    }
  }

  @override
  void dispose() {
    final photo = _photo;
    if (photo != null && !_isSubmitting) {
      unawaited(_deleteTemporaryPhoto(photo));
    }
    super.dispose();
  }

  Future<void> _withdraw() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cabut persetujuan wajah?'),
        content: const Text(
          'Template wajah akan dihapus. Setelah ini, absensi digital perlu diproses manual oleh HR.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cabut persetujuan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isSubmitting = true);
    final result = await context.read<ApiService>().withdrawFaceEnrollment();
    if (!mounted) return;
    setState(() {
      _isSubmitting = false;
      if (result['success'] == true) {
        _statusFuture = _loadStatus();
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result['message'] ?? 'Permintaan diproses.')),
    );
  }

  String _statusLabel(String status) => switch (status) {
    'pending' => 'Menunggu pemeriksaan HR',
    'approved' => 'Terdaftar dan disetujui HR',
    'rejected' => 'Pendaftaran ditolak',
    'expired' => 'Pendaftaran kedaluwarsa',
    'withdrawn' => 'Persetujuan sudah dicabut',
    _ => 'Belum terdaftar',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pendaftaran Wajah')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _statusFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Status tidak dapat dimuat: ${snapshot.error}'),
              ),
            );
          }

          final status =
              snapshot.data?['status'] as String? ?? 'not_registered';
          final canEnroll = !{'pending', 'approved'}.contains(status);

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.verified_user_outlined),
                  title: const Text('Status pendaftaran'),
                  subtitle: Text(_statusLabel(status)),
                ),
              ),
              if (status == 'rejected' &&
                  snapshot.data?['review_notes'] is String)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    'Catatan HR: ${snapshot.data!['review_notes']}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              const Text(
                'Sebelum menyetujui, baca penggunaan data ini:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                '• Selfie dikirim ke server Sistem Absensi dan disimpan terenkripsi di database hanya sampai HR menyetujui atau menolak pendaftaran. Jika belum ditinjau dalam 7 hari, selfie dan template sementara dihapus.\n'
                '• Setelah disetujui, selfie pendaftaran langsung dihapus. Template biometrik terenkripsi digunakan untuk membandingkan wajah saat absen dan disimpan selama persetujuan berlaku.\n'
                '• Persetujuan dapat dicabut kapan saja dan template akan dihapus. Jika verifikasi diwajibkan untuk akun Anda, hubungi HR untuk proses manual.\n'
                '• Foto selfie yang dikirim sebagai bukti absensi tetap mengikuti kebijakan penyimpanan bukti absensi yang sudah berlaku.',
              ),
              const SizedBox(height: 12),
              const Text(
                'Pencocokan wajah ini bukan pemeriksaan keaktifan (liveness) dan tidak menjamin foto/video palsu dapat dicegah.',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              if (canEnroll) ...[
                const SizedBox(height: 20),
                CheckboxListTile(
                  value: _consent,
                  onChanged: _isSubmitting
                      ? null
                      : (value) => _updateConsent(value ?? false),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Saya telah membaca penjelasan dan secara sukarela menyetujui pemrosesan data wajah untuk verifikasi absensi.',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _isSubmitting || !_consent ? null : _capturePhoto,
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: Text(
                    _photo == null
                        ? 'Ambil selfie pendaftaran'
                        : 'Ambil ulang selfie',
                  ),
                ),
                if (_photo case final photo?) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(photo, height: 260, fit: BoxFit.cover),
                  ),
                ],
                FilledButton(
                  onPressed: _consent && _photo != null && !_isSubmitting
                      ? _submit
                      : null,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Kirim untuk diperiksa HR'),
                ),
              ],
              if (status == 'approved' || status == 'pending') ...[
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: _isSubmitting ? null : _withdraw,
                  child: const Text('Cabut persetujuan dan hapus template'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
