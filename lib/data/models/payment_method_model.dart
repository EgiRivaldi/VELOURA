class PaymentMethodModel {
  final String idPaymentMethod;
  final String methodName;
  final String methodType; // 'ewallet', 'qris', 'bank_transfer'
  final String? bankCode;
  final int adminFee;
  final String logoUrl;
  final bool isActive;

  const PaymentMethodModel({
    required this.idPaymentMethod,
    required this.methodName,
    required this.methodType,
    this.bankCode,
    required this.adminFee,
    required this.logoUrl,
    this.isActive = true,
  });

  String get formattedAdminFee {
    if (adminFee <= 0) return 'Gratis';
    final str = adminFee.toString();
    final buffer = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buffer.write(str[i]);
      count++;
      if (count % 3 == 0 && i > 0) {
        buffer.write('.');
      }
    }
    return 'Rp ${buffer.toString().split('').reversed.join()}';
  }

  Map<String, dynamic> toMap() {
    return {
      'id_payment_method': idPaymentMethod,
      'method_name': methodName,
      'method_type': methodType,
      'bank_code': bankCode,
      'admin_fee': adminFee,
      'logo_url': logoUrl,
      'is_active': isActive ? 1 : 0,
    };
  }

  factory PaymentMethodModel.fromMap(Map<String, dynamic> map) {
    return PaymentMethodModel(
      idPaymentMethod: map['id_payment_method']?.toString() ?? '',
      methodName: map['method_name']?.toString() ?? '',
      methodType: map['method_type']?.toString() ?? 'bank_transfer',
      bankCode: map['bank_code']?.toString(),
      adminFee: map['admin_fee'] is int
          ? map['admin_fee'] as int
          : int.tryParse(map['admin_fee']?.toString() ?? '0') ?? 0,
      logoUrl: map['logo_url']?.toString() ?? '',
      isActive: map['is_active'] == 1 || map['is_active'] == true,
    );
  }
}

