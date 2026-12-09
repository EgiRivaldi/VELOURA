import 'dart:typed_data';
import 'file_downloader_stub.dart'
    if (dart.library.html) 'file_downloader_web.dart';

Future<bool> downloadReportFile({
  required Uint8List bytes,
  required String filename,
  required String mimeType,
}) {
  return platformDownloadFile(
    bytes: bytes,
    filename: filename,
    mimeType: mimeType,
  );
}
