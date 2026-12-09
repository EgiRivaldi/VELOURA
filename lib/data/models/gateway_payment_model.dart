class GatewayPaymentModel {
  final String idPayment;
  final String idOrder;
  final String gatewayProvider;
  final String gatewayEnvironment;
  final bool isSandbox;
  final String externalOrderId;
  final String? externalTransactionId;
  final String paymentType;
  final String acquirer;
  final int amountToPay;
  final String currency;
  final int attemptNumber;
  final String attemptStatus;
  final String paymentStatus;
  final String? gatewayStatus;
  final String? fraudStatus;
  final String reconciliationStatus;
  final bool hasQrImage;
  final String? qrProxyUrl;
  final String? sandboxQrSimulatorUrl;
  final DateTime? expiredAt;
  final DateTime? paidAt;
  final DateTime? settledAt;
  final DateTime? lastStatusCheckedAt;

  const GatewayPaymentModel({
    required this.idPayment,
    required this.idOrder,
    this.gatewayProvider = 'midtrans',
    this.gatewayEnvironment = 'sandbox',
    this.isSandbox = true,
    required this.externalOrderId,
    this.externalTransactionId,
    this.paymentType = 'qris',
    this.acquirer = 'gopay',
    required this.amountToPay,
    this.currency = 'IDR',
    this.attemptNumber = 1,
    required this.attemptStatus,
    required this.paymentStatus,
    this.gatewayStatus,
    this.fraudStatus,
    this.reconciliationStatus = 'none',
    this.hasQrImage = false,
    this.qrProxyUrl,
    this.sandboxQrSimulatorUrl,
    this.expiredAt,
    this.paidAt,
    this.settledAt,
    this.lastStatusCheckedAt,
  });

  bool get isSettled =>
      attemptStatus == 'settled' || paymentStatus == 'paid';

  bool get isPending => attemptStatus == 'pending';

  bool get isReconciling =>
      attemptStatus == 'unknown' ||
      attemptStatus == 'creating' ||
      attemptStatus == 'reconciliation_required' ||
      attemptStatus == 'refund_review' ||
      reconciliationStatus == 'required';

  bool get isTerminal =>
      attemptStatus == 'settled' ||
      attemptStatus == 'expired' ||
      attemptStatus == 'cancelled' ||
      attemptStatus == 'denied';

  factory GatewayPaymentModel.fromMap(Map<String, dynamic> map) {
    return GatewayPaymentModel(
      idPayment: map['id_payment']?.toString() ?? '',
      idOrder: map['id_order']?.toString() ?? '',
      gatewayProvider: map['gateway_provider']?.toString() ?? 'midtrans',
      gatewayEnvironment: map['gateway_environment']?.toString() ?? 'sandbox',
      isSandbox: map['is_sandbox'] == null
          ? true
          : (map['is_sandbox'] == true || map['is_sandbox'] == 1),
      externalOrderId: map['external_order_id']?.toString() ?? '',
      externalTransactionId: map['external_transaction_id']?.toString(),
      paymentType: map['payment_type']?.toString() ?? 'qris',
      acquirer: map['acquirer']?.toString() ?? 'gopay',
      amountToPay: (map['amount_to_pay'] as num?)?.toInt() ?? 0,
      currency: map['currency']?.toString() ?? 'IDR',
      attemptNumber: (map['attempt_number'] as num?)?.toInt() ?? 1,
      attemptStatus: map['attempt_status']?.toString() ?? 'creating',
      paymentStatus: map['payment_status']?.toString() ?? 'unpaid',
      gatewayStatus: map['gateway_status']?.toString(),
      fraudStatus: map['fraud_status']?.toString(),
      reconciliationStatus: map['reconciliation_status']?.toString() ?? 'none',
      hasQrImage: map['has_qr_image'] == true || map['has_qr_image'] == 1,
      qrProxyUrl: map['qr_proxy_url']?.toString(),
      sandboxQrSimulatorUrl: map['sandbox_qr_simulator_url']?.toString(),
      expiredAt: map['expired_at'] != null
          ? DateTime.tryParse(map['expired_at'].toString())
          : null,
      paidAt: map['paid_at'] != null
          ? DateTime.tryParse(map['paid_at'].toString())
          : null,
      settledAt: map['settled_at'] != null
          ? DateTime.tryParse(map['settled_at'].toString())
          : null,
      lastStatusCheckedAt: map['last_status_checked_at'] != null
          ? DateTime.tryParse(map['last_status_checked_at'].toString())
          : null,
    );
  }
}
