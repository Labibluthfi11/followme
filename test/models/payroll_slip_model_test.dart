import 'package:absensi_app/models/payroll_slip_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('labels monthly payroll slips as Bulanan', () {
    final slip = PayrollSlipModel.fromJson({
      'id': 42,
      'slip_number': 'FM-202610-M-000042',
      'year': 2026,
      'month': 10,
      'period_number': PayrollSlipModel.monthlyPeriodNumber,
      'start_date': '2026-10-01',
      'end_date': '2026-10-31',
      'work_days': 20,
      'gross_pay': 3000000,
      'late_deduction': 0,
      'other_deductions': 0,
      'net_pay': 3000000,
    });

    expect(slip.periodLabel, 'Periode 10/2026 • Bulanan');
  });

  test('keeps freelance payroll slips labeled by week number', () {
    final slip = PayrollSlipModel.fromJson({
      'id': 42,
      'slip_number': 'FM-202610-W1-000042',
      'year': 2026,
      'month': 10,
      'period_number': 1,
      'start_date': '2026-10-01',
      'end_date': '2026-10-15',
      'work_days': 10,
      'gross_pay': 1200000,
      'late_deduction': 0,
      'other_deductions': 0,
      'net_pay': 1200000,
    });

    expect(slip.periodLabel, 'Periode 10/2026 • Minggu 1');
  });
}
