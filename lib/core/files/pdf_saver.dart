// Menyimpan PDF hasil ke perangkat. Implementasi dipilih saat kompilasi:
// - Android/iOS/desktop: simpan ke folder dokumen aplikasi lalu buka.
// - Web (flutter run -d chrome): unduh lewat browser.
export 'pdf_saver_io.dart' if (dart.library.js_interop) 'pdf_saver_web.dart';
