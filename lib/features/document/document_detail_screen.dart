import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/api/api_client.dart';
import '../../core/files/pdf_saver.dart';
import '../../core/theme/app_colors.dart';
import '../stamping/stamp_mark.dart';
import '../stamping/stamp_positioning_screen.dart';
import 'document_repository.dart';

/// SCR-030 (Detail dokumen / hasil pembubuhan) — FR-022, FR-024, FR-029.
/// Untuk dokumen selesai: bukti pembubuhan dengan QR verifikasi yang
/// sama dengan yang tertanam di PDF, plus tombol unduh.
class DocumentDetailScreen extends StatefulWidget {
  final String documentId;
  final bool justStamped;
  const DocumentDetailScreen({super.key, required this.documentId, this.justStamped = false});

  @override
  State<DocumentDetailScreen> createState() => _DocumentDetailScreenState();
}

class _DocumentDetailScreenState extends State<DocumentDetailScreen> {
  final _repo = DocumentRepository();
  Map<String, dynamic>? _doc;
  Map<String, dynamic>? _stamp;
  bool _loading = true;
  bool _downloading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final doc = await _repo.get(widget.documentId);
      final stamp = await _repo.stampStatus(widget.documentId);
      if (!mounted) return;
      setState(() {
        _doc = doc;
        _stamp = stamp;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _download() async {
    setState(() => _downloading = true);
    try {
      final bytes = await _repo.downloadStamped(widget.documentId);
      final original = (_doc?['file_name'] as String?) ?? 'dokumen.pdf';
      final base = original.toLowerCase().endsWith('.pdf') ? original.substring(0, original.length - 4) : original;
      final safe = base.replaceAll(RegExp(r'[^A-Za-z0-9 _\-.]'), '_');
      final message = await savePdf(bytes, '$safe-bermeterai.pdf');
      if (!mounted) return;
      if (message != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gagal menyimpan berkas di perangkat.')));
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Dokumen'), backgroundColor: AppColors.background, elevation: 0),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_error!, style: const TextStyle(fontSize: 13)),
                      const SizedBox(height: 12),
                      OutlinedButton(onPressed: _load, child: const Text('Coba lagi')),
                    ]),
                  )
                : RefreshIndicator(onRefresh: _load, child: _content()),
      ),
    );
  }

  Widget _content() {
    final doc = _doc!;
    final status = doc['status'] as String;
    final stamp = _stamp;
    final verifyUrl = stamp?['verify_url'] as String?;
    final code = (doc['public_code'] ?? stamp?['public_code']) as String?;
    final completed = status == 'completed' && verifyUrl != null && code != null;
    final processing = status == 'stamping_in_progress';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (widget.justStamped && completed) ...[
          const Icon(Icons.check_circle, size: 52, color: AppColors.success),
          const SizedBox(height: 8),
          const Text('Dokumen berhasil dibubuhi',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
        ],
        Text(doc['file_name'] as String, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text('${doc['page_count']} halaman · ${_statusLabel(status)}',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        const SizedBox(height: 20),
        if (completed) ...[
          Center(child: StampMark(width: 200, verifyUrl: verifyUrl, code: code)),
          const SizedBox(height: 12),
          Center(
            child: TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: verifyUrl!));
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tautan verifikasi disalin')));
              },
              icon: const Icon(Icons.link, size: 18),
              label: const Text('Salin tautan verifikasi'),
            ),
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: _downloading ? null : _download,
            icon: _downloading
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.download),
            label: const Text('Unduh dokumen'),
          ),
          const SizedBox(height: 16),
          const Text(
            'QR ini juga tertanam di dokumen. Siapa pun dapat memindainya untuk memeriksa catatan pembubuhan di MeteraiKu. '
            'Ini bukan pengecekan keabsahan hukum meterai resmi.',
            style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
          ),
        ] else if (processing) ...[
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 12),
          const Text('Sedang diproses penyedia. Tarik ke bawah untuk memuat ulang.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        ] else ...[
          if (status == 'failed')
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(color: AppColors.errorTint, borderRadius: BorderRadius.circular(10)),
              child: Text(
                '${(stamp?['failure_reason'] as String?) ?? 'Pembubuhan sebelumnya gagal'}. Saldo Anda tidak terpotong.',
                style: const TextStyle(fontSize: 12, color: AppColors.error),
              ),
            ),
          ElevatedButton(
            onPressed: () async {
              await Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => StampPositioningScreen(documentId: widget.documentId)));
              if (mounted) _load();
            },
            child: Text(status == 'failed' ? 'Coba bubuhkan lagi' : 'Bubuhkan stempel'),
          ),
        ],
      ],
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'completed':
        return 'Selesai';
      case 'failed':
        return 'Gagal';
      case 'stamping_in_progress':
        return 'Sedang diproses';
      default:
        return 'Belum dibubuhi';
    }
  }
}
