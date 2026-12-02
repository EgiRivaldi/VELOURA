import 'device_image_picker_stub.dart'
    if (dart.library.html) 'device_image_picker_web.dart' as impl;

class DeviceImagePicker {
  DeviceImagePicker._();

  /// Membuka file dialog sistem pada perangkat untuk memilih foto/gambar
  static Future<String?> pickImage({bool fromCamera = false}) {
    return impl.pickImageFromDevice(fromCamera: fromCamera);
  }
}
