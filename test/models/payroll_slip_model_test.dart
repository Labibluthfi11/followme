import 'package:flutter_test/flutter_test.dart';

import 'package:absensi_app/models/payroll_slip_model.dart';

void main() {
  test('parses an approved slip without marking it as paid', () {
    final slip = PayrollSlipModel.fromJson({
      'id': 42,
      'slip_number': 'SLIP-42',
      'year': 2026,
      'month': 10,
      'period_number': 1,
      'start_date': '2026-10-01',
      'end_date': '2026-10-15',
      'work_days': 10,
      'gross_pay': null,
      'late_deduction': null,
      'other_deductions': null,
      'net_pay': null,
      'daily_details': null,
      'status': 'approved',
      'approved_at': '2026-10-16T08:00:00Z',
      'paid_at': null,
    });

    expect(slip.status, 'approved');
    expect(slip.isApproved, isTrue);
    expect(slip.paidAt, isNull);
  });
}
