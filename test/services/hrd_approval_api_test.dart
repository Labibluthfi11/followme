import 'dart:convert';
import 'dart:typed_data';

import 'package:absensi_app/api/api.service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('fetches the filtered HRD approval queue and counter', () async {
    final adapter = _RecordingAdapter([
      const _MockResponse(200, {
        'success': true,
        'data': [
          {
            'subject_type': 'absensi',
            'subject_id': 12,
            'employee_name': 'Karyawan A',
            'request_type': 'cuti',
            'status': 'pending',
          },
        ],
        'meta': {
          'pending_count': 4,
          'current_page': 1,
          'last_page': 2,
          'per_page': 20,
          'total': 24,
        },
      }),
    ]);

    final result = await _createApi(adapter).fetchHrdApprovalRequests(
      status: 'pending',
      type: 'cuti',
      from: '2026-11-01',
      to: '2026-11-30',
      employee: 'Karyawan A',
      page: 1,
    );

    expect(result['success'], isTrue);
    expect((result['meta'] as Map<String, dynamic>)['pending_count'], 4);
    expect(
      adapter.requests.single.uri.path,
      endsWith('/hrd/approval-requests'),
    );
    expect(adapter.requests.single.queryParameters, {
      'status': 'pending',
      'type': 'cuti',
      'from': '2026-11-01',
      'to': '2026-11-30',
      'employee': 'Karyawan A',
      'page': 1,
    });
  });

  test('omits status filter when showing all approval statuses', () async {
    final adapter = _RecordingAdapter([
      const _MockResponse(200, {
        'success': true,
        'data': [],
        'meta': {
          'pending_count': 2,
          'current_page': 1,
          'last_page': 1,
          'per_page': 20,
          'total': 0,
        },
      }),
    ]);

    final result = await _createApi(
      adapter,
    ).fetchHrdApprovalRequests(status: null);

    expect(result['success'], isTrue);
    expect(adapter.requests.single.queryParameters, {'type': 'all', 'page': 1});
  });

  test(
    'loads detail and submits approve/reject decisions with notes',
    () async {
      final adapter = _RecordingAdapter([
        const _MockResponse(200, {
          'success': true,
          'data': {'id': 12, 'history': []},
        }),
        const _MockResponse(200, {
          'success': true,
          'message': 'Pengajuan berhasil ditolak.',
          'data': {'id': 12, 'status': 'rejected'},
        }),
      ]);
      final api = _createApi(adapter);

      final detail = await api.fetchHrdApprovalDetail(type: 'absensi', id: 12);
      final decision = await api.decideHrdApproval(
        type: 'absensi',
        id: 12,
        action: 'reject',
        note: 'Bukti belum sesuai.',
      );

      expect(detail['success'], isTrue);
      expect(decision['success'], isTrue);
      expect(
        adapter.requests.first.uri.path,
        endsWith('/hrd/approval-requests/absensi/12'),
      );
      expect(adapter.requests.last.data, {
        'action': 'reject',
        'note': 'Bukti belum sesuai.',
      });
    },
  );

  test(
    'sends bulk approvals and employee correction requests to new endpoints',
    () async {
      final adapter = _RecordingAdapter([
        const _MockResponse(200, {
          'success': true,
          'message': 'Berhasil menyetujui 1 dari 1 pengajuan.',
          'data': [
            {'type': 'attendance_correction', 'id': 8, 'success': true},
          ],
        }),
        const _MockResponse(201, {
          'success': true,
          'message': 'Pengajuan koreksi absensi berhasil dikirim ke HRD.',
          'data': {'id': 8, 'status': 'pending'},
        }),
      ]);
      final api = _createApi(adapter);

      final bulk = await api.bulkApproveHrdRequests([
        {'type': 'attendance_correction', 'id': 8},
      ]);
      final correction = await api.submitAttendanceCorrection(
        absensiId: 31,
        requestedCheckIn: '2026-11-12 08:00:00',
        reason: 'Lupa melakukan clock in.',
      );

      expect(bulk['success'], isTrue);
      expect(correction['success'], isTrue);
      expect(
        adapter.requests.first.uri.path,
        endsWith('/hrd/approval-requests/bulk-approve'),
      );
      expect(adapter.requests.first.data, {
        'items': [
          {'type': 'attendance_correction', 'id': 8},
        ],
      });
      expect(
        adapter.requests.last.uri.path,
        endsWith('/attendance-corrections'),
      );
      expect(adapter.requests.last.data, {
        'absensi_id': 31,
        'requested_check_in': '2026-11-12 08:00:00',
        'reason': 'Lupa melakukan clock in.',
      });
    },
  );
}

ApiService _createApi(_RecordingAdapter adapter) {
  final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test/api/v1/'))
    ..httpClientAdapter = adapter;
  return ApiService.withDio(dio);
}

class _MockResponse {
  const _MockResponse(this.statusCode, this.body);

  final int statusCode;
  final Map<String, dynamic> body;
}

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this._responses);

  final List<_MockResponse> _responses;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    await requestStream?.drain<void>();
    final response = _responses.removeAt(0);
    return ResponseBody.fromString(
      jsonEncode(response.body),
      response.statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
