import 'dart:typed_data';
import '../../core/network/api_client.dart';

class ApiReportRepository {
  final ApiClient apiClient;

  ApiReportRepository({required this.apiClient});

  String _buildQuery({
    required String period,
    required String environment,
    String? startDate,
    String? endDate,
    String? format,
    int? perPage,
  }) {
    final params = <String, String>{
      'period': period,
      'environment': environment,
    };
    if (startDate != null && startDate.isNotEmpty) {
      params['start_date'] = startDate;
    }
    if (endDate != null && endDate.isNotEmpty) {
      params['end_date'] = endDate;
    }
    if (format != null && format.isNotEmpty) {
      params['format'] = format;
    }
    if (perPage != null) {
      params['per_page'] = perPage.toString();
    }
    return Uri(queryParameters: params).query;
  }

  Future<Map<String, dynamic>> getSalesReport({
    String period = 'month',
    String environment = 'sandbox',
    String? startDate,
    String? endDate,
  }) async {
    final q = _buildQuery(
      period: period,
      environment: environment,
      startDate: startDate,
      endDate: endDate,
    );
    final res = await apiClient.get('/super-admin/reports/sales?$q');
    return res['data'] is Map<String, dynamic>
        ? res['data'] as Map<String, dynamic>
        : const {};
  }

  Future<List<Map<String, dynamic>>> getTransactions({
    String period = 'month',
    String environment = 'sandbox',
    String? startDate,
    String? endDate,
    int perPage = 30,
  }) async {
    final q = _buildQuery(
      period: period,
      environment: environment,
      startDate: startDate,
      endDate: endDate,
      perPage: perPage,
    );
    final res = await apiClient.get('/super-admin/reports/transactions?$q');
    final raw = res['data'];
    if (raw is! List) return const [];
    return raw.whereType<Map<String, dynamic>>().toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> getBestSellingProducts({
    String period = 'month',
    String environment = 'sandbox',
    String? startDate,
    String? endDate,
  }) async {
    final q = _buildQuery(
      period: period,
      environment: environment,
      startDate: startDate,
      endDate: endDate,
    );
    final res =
        await apiClient.get('/super-admin/reports/best-selling-products?$q');
    final data = res['data'];
    if (data is Map<String, dynamic> && data['data'] is List) {
      return (data['data'] as List)
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);
    }
    return const [];
  }

  Future<Map<String, dynamic>> getInventoryReport() async {
    final res = await apiClient.get('/super-admin/reports/inventory');
    return res['data'] is Map<String, dynamic>
        ? res['data'] as Map<String, dynamic>
        : const {};
  }

  Future<Uint8List> exportSalesReportBytes({
    required String format,
    String period = 'month',
    String environment = 'sandbox',
    String? startDate,
    String? endDate,
  }) async {
    final q = _buildQuery(
      period: period,
      environment: environment,
      startDate: startDate,
      endDate: endDate,
      format: format,
    );
    return apiClient.getBytes(
      '/super-admin/reports/sales/export?$q',
      accept: format == 'pdf' ? 'application/pdf' : 'text/csv',
    );
  }
}
