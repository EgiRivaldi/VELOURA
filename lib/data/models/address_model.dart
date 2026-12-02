class AddressModel {
  final String idAddress;
  final String label;
  final String receiverName;
  final String phoneNumber;
  final String fullAddress;
  final String district;
  final String city;
  final String postalCode;
  final bool isPrimary;
  final String? notes;

  const AddressModel({
    required this.idAddress,
    required this.label,
    required this.receiverName,
    required this.phoneNumber,
    required this.fullAddress,
    required this.district,
    required this.city,
    required this.postalCode,
    this.isPrimary = false,
    this.notes,
  });

  AddressModel copyWith({
    String? idAddress,
    String? label,
    String? receiverName,
    String? phoneNumber,
    String? fullAddress,
    String? district,
    String? city,
    String? postalCode,
    bool? isPrimary,
    String? notes,
  }) {
    return AddressModel(
      idAddress: idAddress ?? this.idAddress,
      label: label ?? this.label,
      receiverName: receiverName ?? this.receiverName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      fullAddress: fullAddress ?? this.fullAddress,
      district: district ?? this.district,
      city: city ?? this.city,
      postalCode: postalCode ?? this.postalCode,
      isPrimary: isPrimary ?? this.isPrimary,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id_address': idAddress,
      'label': label,
      'receiver_name': receiverName,
      'phone_number': phoneNumber,
      'full_address': fullAddress,
      'district': district,
      'city': city,
      'postal_code': postalCode,
      'is_primary': isPrimary,
      'notes': notes,
    };
  }

  factory AddressModel.fromMap(Map<String, dynamic> map) {
    return AddressModel(
      idAddress: map['id_address'] as String? ?? '',
      label: map['label'] as String? ?? 'Rumah',
      receiverName: map['receiver_name'] as String? ?? '',
      phoneNumber: map['phone_number'] as String? ?? '',
      fullAddress: map['full_address'] as String? ?? '',
      district: map['district'] as String? ?? 'Kedaton',
      city: map['city'] as String? ?? 'Bandar Lampung',
      postalCode: map['postal_code'] as String? ?? '35141',
      isPrimary: map['is_primary'] == true,
      notes: map['notes'] as String?,
    );
  }
}

