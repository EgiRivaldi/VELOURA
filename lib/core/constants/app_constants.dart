class AppConstants {
  AppConstants._();

  static const String appName = 'VELOURA';
  static const String appFullName = 'VELOURA – Click & Collect Fashion';
  static const String appTagline = 'Click & Collect Fashion';
  static const String appVersion = '1.0.0';

  // Store identity
  static const String storeName = 'Toko VELOURA';
  static const String storeDisplayName = 'Toko Fisik VELOURA';
  static const String storeAddress =
      'Jl. Teuku Umar No. 12, Kedaton, Bandar Lampung';
  static const String storeFullLocation =
      'Toko VELOURA, Jl. Teuku Umar No. 12, Kedaton, Bandar Lampung';

  // Brand asset paths
  static const String brandLogoPath = 'assets/branding/veloura_logo.png';
  static const String brandLogoMarkPath =
      'assets/branding/veloura_logo_mark.png';
  static const String brandIconPath = 'assets/branding/veloura_icon.png';

  // Dummy demo credentials (NOT for production auth)
  static const String demoCustomerEmail = 'customer@demo.test';
  static const String demoAdminEmail = 'admin@demo.test';
  static const String demoSuperAdminEmail = 'superadmin@demo.test';
  static const String demoPassword = 'demo1234';

  // Categories
  static const List<String> categories = ['Tas', 'Sepatu', 'Sandal', 'Dompet'];

  // Roles
  static const String roleCustomer = 'customer';
  static const String roleAdmin = 'admin';
  static const String roleSuperAdmin = 'super_admin';
}
