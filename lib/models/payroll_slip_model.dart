class PayrollSlipModel {
  const PayrollSlipModel({
    required this.id,
    required this.slipNumber,
    required this.year,
    required this.month,
    required this.periodNumber,
    required this.startDate,
    required this.endDate,
    required this.workDays,
    required this.grossPay,
    required this.lateDeduction,
    required this.otherDeductions,
    required this.netPay,
    this.dailyDetails = const [],
    this.status = 'paid',
    this.paidAt,
    this.paymentReference,
    this.signedAt,
  });

  final int id;
  final String slipNumber;
  final int year;
  final int month;
  final int periodNumber;
  final DateTime startDate;
  final DateTime endDate;
  final int workDays;
  final int? grossPay;
  final int? lateDeduction;
  final int? otherDeductions;
  final int? netPay;
  final List<PayrollSlipDailyDetail> dailyDetails;
  final String status;
  final DateTime? paidAt;
  final String? paymentReference;
  final DateTime? signedAt;

  bool get isSigned => signedAt != null;
  bool get isApproved => status == 'approved';

  String get periodLabel => 'Periode $month/$year • Minggu $periodNumber';

  factory PayrollSlipModel.fromJson(Map<String, dynamic> json) {
    return PayrollSlipModel(
      id: int.parse(json['id'].toString()),
      slipNumber: json['slip_number'].toString(),
      year: int.parse(json['year'].toString()),
      month: int.parse(json['month'].toString()),
      periodNumber: int.parse(json['period_number'].toString()),
      startDate: DateTime.parse(json['start_date'].toString()),
      endDate: DateTime.parse(json['end_date'].toString()),
      workDays: int.parse(json['work_days'].toString()),
      grossPay: json['gross_pay'] == null
          ? null
          : int.parse(json['gross_pay'].toString()),
      lateDeduction: json['late_deduction'] == null
          ? null
          : int.parse(json['late_deduction'].toString()),
      otherDeductions: json['other_deductions'] == null
          ? null
          : int.parse(json['other_deductions'].toString()),
      netPay: json['net_pay'] == null
          ? null
          : int.parse(json['net_pay'].toString()),
      dailyDetails: (json['daily_details'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PayrollSlipDailyDetail.fromJson)
          .toList(growable: false),
      status: json['status']?.toString() ?? 'paid',
      paidAt: json['paid_at'] == null
          ? null
          : DateTime.parse(json['paid_at'].toString()),
      paymentReference: json['payment_reference']?.toString(),
      signedAt: json['signed_at'] == null
          ? null
          : DateTime.parse(json['signed_at'].toString()),
    );
  }
}

class PayrollSlipDailyDetail {
  const PayrollSlipDailyDetail({
    required this.workDate,
    required this.dailyRate,
    required this.lateMinutes,
    required this.lateDeduction,
    required this.netPay,
  });

  final DateTime workDate;
  final int dailyRate;
  final int lateMinutes;
  final int lateDeduction;
  final int netPay;

  factory PayrollSlipDailyDetail.fromJson(Map<String, dynamic> json) {
    return PayrollSlipDailyDetail(
      workDate: DateTime.parse(json['work_date'].toString()),
      dailyRate: int.parse(json['daily_rate'].toString()),
      lateMinutes: int.parse(json['late_minutes'].toString()),
      lateDeduction: int.parse(json['late_deduction'].toString()),
      netPay: int.parse(json['net_pay'].toString()),
    );
  }
}
