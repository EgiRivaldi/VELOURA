import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/user_model.dart';

class StoreAdminsNotifier extends StateNotifier<List<UserModel>> {
  StoreAdminsNotifier() : super([]);

  void addAdminByName(String name) {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) return;

    final slug = trimmedName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '')
        .trim();
    final email = '${slug.isEmpty ? "admin" : slug}@veloura.test';

    final newAdmin = UserModel(
      id: 'usr_admin_${DateTime.now().millisecondsSinceEpoch}',
      name: trimmedName,
      email: email,
      role: UserRole.admin,
      phone: '0812${DateTime.now().millisecondsSinceEpoch % 100000000}',
    );

    state = [...state, newAdmin];
  }

  void removeAdmin(String idAdmin) {
    state = state.where((admin) => admin.id != idAdmin).toList();
  }
}

final storeAdminsProvider =
    StateNotifierProvider<StoreAdminsNotifier, List<UserModel>>((ref) {
  return StoreAdminsNotifier();
});

