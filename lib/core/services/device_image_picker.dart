import 'picked_device_image.dart';
import 'device_image_picker_stub.dart'
    if (dart.library.html) 'device_image_picker_web.dart' as impl;

export 'picked_device_image.dart';

class DeviceImagePicker {
  DeviceImagePicker._();

  /// Membuka file dialog sistem pada perangkat untuk memilih foto/gambar (Data URL).
  static Future<String?> pickImage({bool fromCamera = false}) {
    return impl.pickImageFromDevice(fromCamera: fromCamera);
  }

  /// Membuka file dialog sistem dan mengembalikan binary bytes + filename untuk upload multipart nyata.
  static Future<PickedDeviceImage?> pickImageFile({bool fromCamera = false}) {
    return impl.pickImageFileFromDevice(fromCamera: fromCamera);
  }
}
