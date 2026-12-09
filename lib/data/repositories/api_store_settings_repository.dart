import '../../core/network/api_client.dart';

class StoreSettingsModel {
  final String storeName;
  final String pickupAddress;
  final String contactPhone;
  final String contactEmail;
  final String operatingHours;
  final String pickupInstructions;
  final int lowStockThreshold;
  final bool isConfigured;
  final String statusMessage;

  const StoreSettingsModel({
    this.storeName = 'VELOURA',
    this.pickupAddress = '',
    this.contactPhone = '',
    this.contactEmail = '',
    this.operatingHours = '',
    this.pickupInstructions = '',
    this.lowStockThreshold = 5,
    this.isConfigured = false,
    this.statusMessage =
        'Konfigurasi alamat dan jam operasional toko belum diatur oleh pengelola.',
  });

  factory StoreSettingsModel.fromMap(Map<String, dynamic> map) {
    return StoreSettingsModel(
      storeName: map['name']?.toString() ?? 'VELOURA',
      pickupAddress: map['address']?.toString() ?? '',
      contactPhone: map['phone']?.toString() ?? '',
      contactEmail: map['email']?.toString() ?? '',
      operatingHours: map['hours']?.toString() ?? '',
      pickupInstructions: map['pickup_instructions']?.toString() ?? '',
      lowStockThreshold: (map['low_stock_threshold'] as num?)?.toInt() ?? 5,
      isConfigured: map['is_configured'] == true || map['is_configured'] == 1,
      statusMessage: map['status_message']?.toString() ?? '',
    );
  }
}

class ApiStoreSettingsRepository {
  final ApiClient apiClient;

  ApiStoreSettingsRepository({required this.apiClient});

  Future<StoreSettingsModel> getAdminSettings() async {
    final res = await apiClient.get('/admin/store-settings');
    final data = res['data'];
    if (data is Map<String, dynamic>) {
      return StoreSettingsModel.fromMap(data);
    }
    return const StoreSettingsModel();
  }

  Future<StoreSettingsModel> updateSettings({
    required String storeName,
    required String pickupAddress,
    required String contactPhone,
    required String contactEmail,
    required String operatingHours,
    required String pickupInstructions,
    required int lowStockThreshold,
  }) async {
    final res = await apiClient.put(
      '/super-admin/store-settings',
      body: {
        'store_name': storeName.trim(),
        'pickup_address': pickupAddress.trim(),
        'contact_phone': contactPhone.trim(),
        'contact_email': contactEmail.trim().isEmpty ? null : contactEmail.trim(),
        'operating_hours': operatingHours.trim(),
        'pickup_instructions': pickupInstructions.trim(),
        'low_stock_threshold': lowStockThreshold,
      },
    );
    final data = res['data'];
    if (data is Map<String, dynamic>) {
      return StoreSettingsModel.fromMap(data);
    }
    return const StoreSettingsModel();
  }
}
