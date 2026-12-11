import 'dart:convert';
import 'dart:typed_data';

import 'package:absensi_app/api/api.service.dart';
import 'package:absensi_app/screens/home/hrd_approval_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('shows pending count and employee approval requests', (
    tester,
  ) async {
    final api = ApiService.withDio(
      Dio(BaseOptions(baseUrl: 'https://api.example.test/api/v1/'))
        ..httpClientAdapter = _ApprovalQueueAdapter(),
    );

    await tester.pumpWidget(
      Provider<ApiService>.value(
        value: api,
        child: const MaterialApp(home: HrdApprovalScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Approval HRD'), findsOneWidget);
    expect(find.text('Pusat persetujuan HRD'), findsOneWidget);
    expect(find.text('Menunggu'), findsWidgets);
    expect(find.text('Karyawan A'), findsOneWidget);
    expect(find.text('Cuti'), findsOneWidget);
  });
}

class _ApprovalQueueAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await requestStream?.drain<void>();
    return ResponseBody.fromString(
      jsonEncode({
        'success': true,
        'data': [
          {
            'subject_type': 'absensi',
            'subject_id': 12,
            'user_id': 2,
            'employee_name': 'Karyawan A',
            'request_type': 'cuti',
            'status': 'pending',
            'starts_at': '2026-11-18 00:00:00',
          },
        ],
        'meta': {
          'pending_count': 3,
          'current_page': 1,
          'last_page': 1,
          'per_page': 20,
          'total': 1,
        },
      }),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
