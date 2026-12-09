import '../../core/network/api_client.dart';

class ApiDashboardRepository {
  final ApiClient apiClient;

  ApiDashboardRepository({required this.apiClient});

  Future<Map<String, dynamic>> getAdminOperationalDashboard() async {
    final response = await apiClient.get('/admin/dashboard');
    final data = response['data'];
    return data is Map<String, dynamic> ? data : const {};
  }

  Future<Map<String, dynamic>> getSuperAdminDashboard({
    String period = 'month',
    String environment = 'sandbox',
    String? startDate,
    String? endDate,
  }) async {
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
    final query = Uri(queryParameters: params).query;
    final response = await apiClient.get('/super-admin/dashboard?$query');
    final data = response['data'];
    return data is Map<String, dynamic> ? data : const {};
  }

  Future<List<Map<String, dynamic>>> getAuditLogs({int perPage = 25}) async {
    final response =
        await apiClient.get('/super-admin/audit-logs?per_page=$perPage');
    final raw = response['data'];
    if (raw is! List) return const [];
    return raw.whereType<Map<String, dynamic>>().toList(growable: false);
  }
}
