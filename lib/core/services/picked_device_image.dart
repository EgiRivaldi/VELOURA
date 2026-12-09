import 'dart:typed_data';

class PickedDeviceImage {
  final Uint8List bytes;
  final String filename;
  final String mimeType;
  final String previewDataUrl;

  const PickedDeviceImage({
    required this.bytes,
    required this.filename,
    required this.mimeType,
    required this.previewDataUrl,
  });
}
