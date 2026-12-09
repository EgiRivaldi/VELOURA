// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';
import 'picked_device_image.dart';

Future<String?> pickImageFromDevice({bool fromCamera = false}) async {
  final picked = await pickImageFileFromDevice(fromCamera: fromCamera);
  return picked?.previewDataUrl;
}

Future<PickedDeviceImage?> pickImageFileFromDevice({
  bool fromCamera = false,
}) {
  final completer = Completer<PickedDeviceImage?>();
  final html.FileUploadInputElement uploadInput = html.FileUploadInputElement();
  uploadInput.accept = 'image/jpeg,image/png,image/webp';
  if (fromCamera) {
    uploadInput.setAttribute('capture', 'environment');
  }

  uploadInput.onChange.listen((_) {
    final files = uploadInput.files;
    if (files != null && files.isNotEmpty) {
      final file = files[0];
      final reader = html.FileReader();
      reader.onLoadEnd.listen((_) {
        final result = reader.result;
        if (result is String) {
          final commaIndex = result.indexOf(',');
          if (commaIndex > 0) {
            try {
              final rawBase64 = result.substring(commaIndex + 1);
              final bytes = Uint8List.fromList(base64Decode(rawBase64));
              final mimeType =
                  file.type.isNotEmpty ? file.type : 'image/jpeg';
              final filename =
                  file.name.isNotEmpty ? file.name : 'product_image.jpg';
              if (!completer.isCompleted) {
                completer.complete(
                  PickedDeviceImage(
                    bytes: bytes,
                    filename: filename,
                    mimeType: mimeType,
                    previewDataUrl: result,
                  ),
                );
              }
              return;
            } catch (_) {
              // fallback null below
            }
          }
        }
        if (!completer.isCompleted) {
          completer.complete(null);
        }
      });
      reader.onError.listen((_) {
        if (!completer.isCompleted) {
          completer.complete(null);
        }
      });
      reader.readAsDataUrl(file);
    } else {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    }
  });

  html.window.addEventListener('focus', (_) {
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!completer.isCompleted &&
          (uploadInput.files == null || uploadInput.files!.isEmpty)) {
        completer.complete(null);
      }
    });
  });

  uploadInput.click();
  return completer.future;
}
