import 'dart:convert';
import 'dart:typed_data';
import 'picked_device_image.dart';

const String _stubPngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

Future<String?> pickImageFromDevice({bool fromCamera = false}) async {
  return 'data:image/png;base64,$_stubPngBase64';
}

Future<PickedDeviceImage?> pickImageFileFromDevice({
  bool fromCamera = false,
}) async {
  return PickedDeviceImage(
    bytes: Uint8List.fromList(base64Decode(_stubPngBase64)),
    filename: 'sample_product.png',
    mimeType: 'image/png',
    previewDataUrl: 'data:image/png;base64,$_stubPngBase64',
  );
}
