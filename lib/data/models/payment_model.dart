class PaymentModel {
  final String idPayment;
  final String idOrder;
  final String idPaymentMethod;
  final String paymentCode;
  final String? proofImageUrl;
  final int amountToPay;
  final String paymentStatus; // 'unpaid', 'pending_verification', 'paid', 'rejected', 'expired'
  final DateTime? paidAt;
  final DateTime expiredAt;

  const PaymentModel({
    required this.idPayment,
    required this.idOrder,
    required this.idPaymentMethod,
    required this.paymentCode,
    this.proofImageUrl,
    required this.amountToPay,
    this.paymentStatus = 'unpaid',
    this.paidAt,
    required this.expiredAt,
  });

  bool get isPaid => paymentStatus == 'paid';
  bool get isPendingVerification => paymentStatus == 'pending_verification';
  bool get isUnpaid => paymentStatus == 'unpaid';
  bool get isExpired =>
      paymentStatus == 'expired' ||
      (!isPaid && DateTime.now().isAfter(expiredAt));

  String get formattedAmountToPay {
    final str = amountToPay.toString();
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

  String get statusLabel {
    switch (paymentStatus) {
      case 'paid':
        return 'Sudah Dibayar';
      case 'pending_verification':
        return 'Menunggu Verifikasi Toko';
      case 'rejected':
        return 'Verifikasi Ditolak';
      case 'expired':
        return 'Kedaluwarsa';
      case 'unpaid':
      default:
        return 'Belum Dibayar';
    }
  }

  PaymentModel copyWith({
    String? idPayment,
    String? idOrder,
    String? idPaymentMethod,
    String? paymentCode,
    String? proofImageUrl,
    int? amountToPay,
    String? paymentStatus,
    DateTime? paidAt,
    DateTime? expiredAt,
  }) {
    return PaymentModel(
      idPayment: idPayment ?? this.idPayment,
      idOrder: idOrder ?? this.idOrder,
      idPaymentMethod: idPaymentMethod ?? this.idPaymentMethod,
      paymentCode: paymentCode ?? this.paymentCode,
      proofImageUrl: proofImageUrl ?? this.proofImageUrl,
      amountToPay: amountToPay ?? this.amountToPay,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paidAt: paidAt ?? this.paidAt,
      expiredAt: expiredAt ?? this.expiredAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id_payment': idPayment,
      'id_order': idOrder,
      'id_payment_method': idPaymentMethod,
      'payment_code': paymentCode,
      'proof_image_url': proofImageUrl,
      'amount_to_pay': amountToPay,
      'payment_status': paymentStatus,
      'paid_at': paidAt?.toIso8601String(),
      'expired_at': expiredAt.toIso8601String(),
    };
  }

  factory PaymentModel.fromMap(Map<String, dynamic> map) {
    return PaymentModel(
      idPayment: map['id_payment']?.toString() ?? '',
      idOrder: map['id_order']?.toString() ?? '',
      idPaymentMethod: map['id_payment_method']?.toString() ?? '',
      paymentCode: map['payment_code']?.toString() ?? '',
      proofImageUrl: map['proof_image_url']?.toString(),
      amountToPay: map['amount_to_pay'] is int
          ? map['amount_to_pay'] as int
          : int.tryParse(map['amount_to_pay']?.toString() ?? '0') ?? 0,
      paymentStatus: map['payment_status']?.toString() ?? 'unpaid',
      paidAt: map['paid_at'] != null ? DateTime.tryParse(map['paid_at'].toString()) : null,
      expiredAt: map['expired_at'] != null
          ? DateTime.tryParse(map['expired_at'].toString()) ??
              DateTime.now().add(const Duration(hours: 24))
          : DateTime.now().add(const Duration(hours: 24)),
    );
  }
}

