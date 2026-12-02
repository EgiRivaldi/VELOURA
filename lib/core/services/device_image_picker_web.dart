// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;

Future<String?> pickImageFromDevice({bool fromCamera = false}) {
  final completer = Completer<String?>();
  final html.FileUploadInputElement uploadInput = html.FileUploadInputElement();
  uploadInput.accept = 'image/*';
  if (fromCamera) {
    uploadInput.setAttribute('capture', 'user');
  }

  uploadInput.onChange.listen((e) {
    final files = uploadInput.files;
    if (files != null && files.isNotEmpty) {
      final file = files[0];
      final reader = html.FileReader();
      reader.onLoadEnd.listen((e) {
        final result = reader.result;
        if (result is String) {
          if (!completer.isCompleted) {
            completer.complete(result);
          }
        } else {
          if (!completer.isCompleted) {
            completer.complete(null);
          }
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

  // Listener saat jendela mendapatkan fokus kembali jika pengguna membatalkan dialog file
  html.window.addEventListener('focus', (event) {
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!completer.isCompleted && (uploadInput.files == null || uploadInput.files!.isEmpty)) {
        completer.complete(null);
      }
    });
  });

  uploadInput.click();
  return completer.future;
}
