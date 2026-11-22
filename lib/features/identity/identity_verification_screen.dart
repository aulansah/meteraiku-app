import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';
import 'identity_repository.dart';
import 'pin_setup_screen.dart';

/// Implementasi nyata SCR-007 (Identity Verification). Untuk kickoff ini
/// pakai file picker (galeri) alih-alih kamera langsung — kamera native
/// integration adalah pekerjaan platform-specific terpisah.
class IdentityVerificationScreen extends StatefulWidget {
  const IdentityVerificationScreen({super.key});

  @override
  State<IdentityVerificationScreen> createState() => _IdentityVerificationScreenState();
}

class _IdentityVerificationScreenState extends State<IdentityVerificationScreen> {
  final _repo = IdentityRepository();
  Uint8List? _ktpBytes;
  Uint8List? _selfieBytes;
  bool _submitting = false;
  String? _error;

  Future<void> _pickImage(bool isKtp) async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    if (result == null || result.files.single.bytes == null) return;
    setState(() {
      if (isKtp) {
        _ktpBytes = result.files.single.bytes;
      } else {
        _selfieBytes = result.files.single.bytes;
      }
    });
  }

  Future<void> _submit() async {
    if (_ktpBytes == null || _selfieBytes == null) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await _repo.submit(ktpBytes: _ktpBytes!, selfieBytes: _selfieBytes!);
      if (!mounted) return;
      // MockIdentityVerifier langsung approve secara sinkron (lihat backend),
      // jadi bisa langsung lanjut ke setup PIN.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const PinSetupScreen()),
      );
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Gagal mengirim verifikasi. Coba lagi.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSubmit = _ktpBytes != null && _selfieBytes != null && !_submitting;
    return Scaffold(
      appBar: AppBar(title: const Text('Verifikasi Identitas'), backgroundColor: AppColors.background, elevation: 0),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            _photoTile('Foto KTP', _ktpBytes, () => _pickImage(true)),
            const SizedBox(height: 16),
            _photoTile('Foto Selfie', _selfieBytes, () => _pickImage(false)),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 12.5)),
            ],
            const Spacer(),
            ElevatedButton(
              onPressed: canSubmit ? _submit : null,
              child: _submitting
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Kirim Verifikasi'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _photoTile(String label, Uint8List? bytes, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 140,
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: bytes != null ? AppColors.success : AppColors.border, width: bytes != null ? 2 : 1),
          borderRadius: BorderRadius.circular(16),
        ),
        child: bytes != null
            ? ClipRRect(borderRadius: BorderRadius.circular(15), child: Image.memory(bytes, fit: BoxFit.cover))
            : Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.camera_alt_outlined, color: AppColors.primary),
                    const SizedBox(height: 6),
                    Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
      ),
    );
  }
}
