import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/address_model.dart';

class AddressNotifier extends StateNotifier<List<AddressModel>> {
  AddressNotifier()
      : super([
          const AddressModel(
            idAddress: 'addr_01',
            label: 'Rumah (Utama)',
            receiverName: 'Egi Rivaldi',
            phoneNumber: '081234567890',
            fullAddress:
                'Jl. Teuku Umar No. 88, RT 02 / RW 01, Kel. Sidodadi',
            district: 'Kedaton',
            city: 'Bandar Lampung',
            postalCode: '35141',
            isPrimary: true,
            notes: 'Pagar warna putih, samping minimarket',
          ),
          const AddressModel(
            idAddress: 'addr_02',
            label: 'Kantor / Tempat Kerja',
            receiverName: 'Egi Rivaldi',
            phoneNumber: '081987654321',
            fullAddress:
                'Jl. ZA. Pagar Alam No. 12B, Gedong Meneng',
            district: 'Rajabasa',
            city: 'Bandar Lampung',
            postalCode: '35145',
            isPrimary: false,
            notes: 'Lantai 2, Ruang Operasional',
          ),
        ]);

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
  return AddressNotifier();
});

final primaryAddressProvider = Provider<AddressModel?>((ref) {
  final addresses = ref.watch(addressListProvider);
  final primaryList = addresses.where((a) => a.isPrimary);
  return primaryList.isNotEmpty
      ? primaryList.first
      : (addresses.isNotEmpty ? addresses.first : null);
});

