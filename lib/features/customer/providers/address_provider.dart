import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/address_model.dart';
import '../../auth/auth_provider.dart';

class AddressNotifier extends StateNotifier<List<AddressModel>> {
  AddressNotifier({bool seedDemo = false})
      : super(
          seedDemo
              ? const [
                  AddressModel(
                    idAddress: 'addr_01',
                    label: 'Rumah (Utama)',
                    receiverName: 'Pelanggan Uji',
                    phoneNumber: '081234567890',
                    fullAddress:
                        'Jl. Teuku Umar No. 88, RT 02 / RW 01, Kel. Sidodadi',
                    district: 'Kedaton',
                    city: 'Bandar Lampung',
                    postalCode: '35141',
                    isPrimary: true,
                    notes: 'Pagar warna putih, samping minimarket',
                  ),
                ]
              : const [],
        );

  void addAddress(AddressModel newAddress) {
    if (newAddress.isPrimary) {
      state = [
        ...state.map((a) => a.copyWith(isPrimary: false)),
        newAddress,
      ];
    } else {
      state = [...state, newAddress];
    }
  }

  void updateAddress(AddressModel updated) {
    if (updated.isPrimary) {
      state = state.map((a) {
        if (a.idAddress == updated.idAddress) {
          return updated;
        }
        return a.copyWith(isPrimary: false);
      }).toList();
    } else {
      state = state.map((a) {
        return a.idAddress == updated.idAddress ? updated : a;
      }).toList();
    }
  }

  void deleteAddress(String idAddress) {
    state = state.where((a) => a.idAddress != idAddress).toList();
    if (state.isNotEmpty && !state.any((a) => a.isPrimary)) {
      state = [
        state.first.copyWith(isPrimary: true),
        ...state.sublist(1),
      ];
    }
  }

  void setPrimary(String idAddress) {
    state = state.map((a) {
      return a.copyWith(isPrimary: a.idAddress == idAddress);
    }).toList();
  }
}

final addressListProvider =
    StateNotifierProvider<AddressNotifier, List<AddressModel>>((ref) {
  final user = ref.watch(currentUserProvider);
  // Isolasi data: pengguna nyata tidak menerima alamat dummy
  final useDemoFixture = user != null && !user.isBackendSynced;
  return AddressNotifier(seedDemo: useDemoFixture);
});

final primaryAddressProvider = Provider<AddressModel?>((ref) {
  final addresses = ref.watch(addressListProvider);
  final primaryList = addresses.where((a) => a.isPrimary);
  return primaryList.isNotEmpty
      ? primaryList.first
      : (addresses.isNotEmpty ? addresses.first : null);
});

