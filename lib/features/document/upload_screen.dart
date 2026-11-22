import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../stamping/stamp_positioning_screen.dart';
import 'document_repository.dart';

/// Implementasi nyata SCR-020 (Upload Document) — memilih file PDF asli
/// dari perangkat dan mengunggahnya ke POST /api/v1/documents (Phase 7.8).
class UploadDocumentScreen extends StatefulWidget {
  const UploadDocumentScreen({super.key});

  @override
  State<UploadDocumentScreen> createState() => _UploadDocumentScreenState();
}

class _UploadDocumentScreenState extends State<UploadDocumentScreen> {
  final _repo = DocumentRepository();
  bool _uploading = false;
  String? _error;
  String? _successFileName;

  Future<void> _pickAndUpload() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true, // penting untuk web/mobile agar bytes langsung tersedia
    );
    if (result == null || result.files.single.bytes == null) return;

    final file = result.files.single;
    setState(() {
      _uploading = true;
      _error = null;
      _successFileName = null;
    });

    try {
      final doc = await _repo.upload(fileName: file.name, bytes: file.bytes!);
      setState(() => _successFileName = doc['file_name'] as String);
      if (!mounted) return;
      // Alur end-to-end: setelah upload sukses, lanjut langsung ke
      // Stamp Positioning (SCR-024) — konsisten dengan UXD-001 (Phase 3.26).
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => StampPositioningScreen(documentId: doc['id'] as String)),
      );
    } on ApiException catch (e) {
      // Menampilkan pesan spesifik dari backend, mis. UNSUPPORTED_FORMAT,
      // FILE_TOO_LARGE — sesuai kontrak error Phase 7.11.
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Gagal mengunggah dokumen. Periksa koneksi Anda.');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Upload Dokumen'), backgroundColor: AppColors.background, elevation: 0),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Text('Pilih dokumen PDF yang ingin Anda bubuhkan e-Meterai.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(height: 24),
            Expanded(
              child: DottedBox(
                child: Center(
                  child: _uploading
                      ? const CircularProgressIndicator()
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.upload_file, size: 40, color: AppColors.primary),
                            const SizedBox(height: 12),
                            const Text('Ketuk untuk memilih file PDF',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            const Text('Maks. 10MB', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                          ],
                        ),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 12.5)),
            ],
            if (_successFileName != null) ...[
              const SizedBox(height: 12),
              Text('✓ "$_successFileName" berhasil diunggah',
                  style: const TextStyle(color: AppColors.success, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _uploading ? null : _pickAndUpload,
              child: const Text('Pilih File'),
            ),
          ],
        ),
      ),
    );
  }
}

class DottedBox extends StatelessWidget {
  final Widget child;
  const DottedBox({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.border, width: 2),
        borderRadius: BorderRadius.circular(20),
        color: Colors.white,
      ),
      child: child,
    );
  }
}
