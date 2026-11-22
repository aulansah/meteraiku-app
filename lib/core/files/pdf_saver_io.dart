import 'dart:io';
import 'dart:typed_data';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Menyimpan [bytes] sebagai [fileName] lalu membukanya dengan aplikasi PDF.
/// Mengembalikan pesan untuk pengguna jika berkas tersimpan tetapi tidak bisa dibuka.
Future<String?> savePdf(Uint8List bytes, String fileName) async {
  final dir = await getApplicationDocumentsDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsBytes(bytes, flush: true);
  final result = await OpenFilex.open(file.path, type: 'application/pdf');
  if (result.type != ResultType.done) {
    return 'Tersimpan di ${file.path}. Tidak ada aplikasi pembuka PDF di perangkat ini.';
  }
  return null;
}
