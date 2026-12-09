import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/repositories/api_dashboard_repository.dart';
import '../../../data/repositories/api_report_repository.dart';
import '../../../data/repositories/api_store_admin_repository.dart';
import '../../../data/repositories/api_store_settings_repository.dart';
import '../../auth/auth_provider.dart';

final storeAdminRepositoryProvider = Provider<ApiStoreAdminRepository>((ref) {
  return ApiStoreAdminRepository(apiClient: ref.watch(apiClientProvider));
});

final dashboardRepositoryProvider = Provider<ApiDashboardRepository>((ref) {
  return ApiDashboardRepository(apiClient: ref.watch(apiClientProvider));
});

final reportRepositoryProvider = Provider<ApiReportRepository>((ref) {
  return ApiReportRepository(apiClient: ref.watch(apiClientProvider));
});

final storeSettingsRepositoryProvider =
    Provider<ApiStoreSettingsRepository>((ref) {
  return ApiStoreSettingsRepository(apiClient: ref.watch(apiClientProvider));
});

final storeAdminSearchProvider = StateProvider<String>((ref) => '');

/// Daftar Admin Toko nyata dari MariaDB (khusus Super Admin).
final storeAdminsListProvider =
    FutureProvider<List<StoreAdminAccount>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null || !user.isSuperAdmin) return const [];
  final search = ref.watch(storeAdminSearchProvider);
  final repo = ref.watch(storeAdminRepositoryProvider);
  return repo.listAdmins(search: search);
});

/// Dashboard operasional nyata Admin Toko (`GET /api/v1/admin/dashboard`).
final adminOperationalDashboardProvider =
    FutureProvider<Map<String, dynamic>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null || (!user.isAdmin && !user.isSuperAdmin)) return const {};
  return ref.watch(dashboardRepositoryProvider).getAdminOperationalDashboard();
});

/// Filter environment & periode Dashboard Super Admin.
final saDashboardEnvironmentProvider =
    StateProvider<String>((ref) => 'sandbox');
final saDashboardPeriodProvider = StateProvider<String>((ref) => 'month');

/// Dashboard bisnis nyata Super Admin (`GET /api/v1/super-admin/dashboard`).
final superAdminBusinessDashboardProvider =
    FutureProvider<Map<String, dynamic>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null || !user.isSuperAdmin) return const {};
  final env = ref.watch(saDashboardEnvironmentProvider);
  final period = ref.watch(saDashboardPeriodProvider);
  return ref.watch(dashboardRepositoryProvider).getSuperAdminDashboard(
        period: period,
        environment: env,
      );
});

/// Pengaturan toko Click & Collect nyata (`GET /api/v1/admin/store-settings`).
final storeSettingsProvider = FutureProvider<StoreSettingsModel>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null || (!user.isAdmin && !user.isSuperAdmin)) {
    return const StoreSettingsModel();
  }
  return ref.watch(storeSettingsRepositoryProvider).getAdminSettings();
});

/// Log audit administratif Super Admin (`GET /api/v1/super-admin/audit-logs`).
final saAuditLogsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null || !user.isSuperAdmin) return const [];
  return ref.watch(dashboardRepositoryProvider).getAuditLogs(perPage: 30);
});
