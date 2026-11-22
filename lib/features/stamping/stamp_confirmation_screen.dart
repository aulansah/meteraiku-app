import 'package:flutter/material.dart';

import '../../core/api/api_client.dart';
import '../../core/navigation/root_shell.dart';
import '../../core/theme/app_colors.dart';
import '../document/document_detail_screen.dart';
import '../payment/purchase_screen.dart';
import 'stamping_repository.dart';

/// SCR-025..029 (Konfirmasi → PIN → Proses → Hasil) — FR-026..FR-029.
class StampConfirmationScreen extends StatefulWidget {
  final String documentId;
  final String stampPositionId;
  final int pageNumber;
  const StampConfirmationScreen({
    super.key,
    required this.documentId,
    required this.stampPositionId,
    this.pageNumber = 1,
  });

  @override
  State<StampConfirmationScreen> createState() => _StampConfirmationScreenState();
}

enum _Step { confirm, pin, processing, failed }

class _StampConfirmationScreenState extends State<StampConfirmationScreen> {
  final _repo = StampingRepository();

  /// Satu kunci per NIAT membubuhkan, bukan per ketukan (BRULE-STAMP-02):
  /// mengulang request yang sama (mis. setelah timeout) tidak memotong
  /// saldo dua kali. Kunci baru hanya dibuat setelah server memastikan
  /// percobaan sebelumnya tidak diproses (PIN salah, gagal & saldo kembali).
  late String _idempotencyKey;
  _Step _step = _Step.confirm;
  String _pin = '';
  String? _pinError;
  ApiException? _failure;

  @override
  void initState() {
    super.initState();
    _idempotencyKey = _repo.generateIdempotencyKey();
  }

  void _onDigit(String digit) {
    if (_pin.length >= 6 || _step != _Step.pin) return;
    setState(() {
      _pin += digit;
      _pinError = null;
    });
    if (_pin.length == 6) _executeStamp();
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _executeStamp() async {
    final pin = _pin;
    setState(() => _step = _Step.processing);
    try {
      await _repo.executeStamp(
        documentId: widget.documentId,
        stampPositionId: widget.stampPositionId,
        pin: pin,
        idempotencyKey: _idempotencyKey,
      );
      if (!mounted) return;
      // Sukses ATAU sedang diproses penyedia: layar detail menampilkan
      // status terkini, QR verifikasi, dan tombol unduh. Navigator diambil
      // sekali karena context layar ini tidak berlaku lagi setelah diganti.
      final navigator = Navigator.of(context);
      final documentId = widget.documentId;
      navigator.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const RootShell()), (r) => false);
      navigator.push(
        MaterialPageRoute(builder: (_) => DocumentDetailScreen(documentId: documentId, justStamped: true)),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      switch (e.code) {
        case 'PIN_INCORRECT':
          // Server menolak sebelum menyentuh saldo → aman memakai kunci baru.
          setState(() {
            _idempotencyKey = _repo.generateIdempotencyKey();
            _step = _Step.pin;
            _pin = '';
            _pinError = e.message;
          });
          break;
        case 'TIMEOUT':
        case 'NETWORK':
          // Hasil tidak diketahui: pertahankan kunci agar "Coba lagi"
          // mengembalikan hasil asli bila ternyata sudah diproses.
          setState(() {
            _step = _Step.failed;
            _failure = e;
          });
          break;
        default:
          setState(() {
            _idempotencyKey = _repo.generateIdempotencyKey();
            _step = _Step.failed;
            _failure = e;
            _pin = '';
          });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Konfirmasi'), backgroundColor: AppColors.background, elevation: 0),
      body: SafeArea(
        child: Padding(padding: const EdgeInsets.all(20), child: _buildBody()),
      ),
    );
  }

  Widget _buildBody() {
    switch (_step) {
      case _Step.confirm:
        return _confirmView();
      case _Step.pin:
        return _pinView();
      case _Step.processing:
        return const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Membubuhkan stempel…', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              SizedBox(height: 4),
              Text('Jangan tutup aplikasi.', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
        );
      case _Step.failed:
        return _failedView();
    }
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _confirmView() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
              color: Colors.white, border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(12)),
          child: Column(
            children: [
              _row('Halaman', '${widget.pageNumber}'),
              _row('Biaya', '1 e-Meterai'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.primaryTint, borderRadius: BorderRadius.circular(10)),
          child: const Text(
              'Tindakan ini tidak dapat dibatalkan setelah diproses. Pastikan posisi stempel sudah benar.',
              style: TextStyle(fontSize: 11.5, color: AppColors.primaryDark)),
        ),
        const Spacer(),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => setState(() => _step = _Step.pin),
            child: const Text('Konfirmasi & Lanjutkan'),
          ),
        ),
      ],
    );
  }

  Widget _pinView() {
    return Column(
      children: [
        const Icon(Icons.lock_outline, size: 40, color: AppColors.primary),
        const SizedBox(height: 12),
        const Text('Masukkan PIN Anda', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 20),
        Semantics(
          label: '${_pin.length} dari 6 digit terisi',
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: List.generate(6, (i) => _dot(i < _pin.length))),
        ),
        if (_pinError != null) ...[
          const SizedBox(height: 12),
          Text(_pinError!, style: const TextStyle(color: AppColors.error, fontSize: 12), textAlign: TextAlign.center),
        ],
        const Spacer(),
        _numpad(),
      ],
    );
  }

  Widget _dot(bool filled) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 8),
        width: 14,
        height: 14,
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? AppColors.primary : Colors.transparent,
            border: Border.all(color: AppColors.primary, width: 2)),
      );

  Widget _numpad() {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', '⌫'];
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.6,
      children: keys.map((k) {
        if (k.isEmpty) return const SizedBox();
        return TextButton(
          onPressed: () => k == '⌫' ? _onBackspace() : _onDigit(k),
          child: k == '⌫'
              ? const Icon(Icons.backspace_outlined, semanticLabel: 'Hapus')
              : Text(k, style: const TextStyle(fontSize: 20)),
        );
      }).toList(),
    );
  }

  Widget _failedView() {
    final e = _failure;
    final code = e?.code ?? '';
    final unknownOutcome = code == 'TIMEOUT' || code == 'NETWORK';
    final refunded = code == 'PROVIDER_UNAVAILABLE';
    final needsBalance = code == 'INSUFFICIENT_BALANCE';
    final title = unknownOutcome
        ? 'Koneksi terputus'
        : needsBalance
            ? 'Saldo tidak cukup'
            : code == 'PIN_LOCKED'
                ? 'PIN terkunci'
                : 'Pembubuhan gagal';
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(unknownOutcome ? Icons.wifi_off : Icons.cancel, size: 56, color: AppColors.error),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(
            unknownOutcome
                ? 'Kami belum tahu apakah permintaan sempat diproses. Coba lagi: saldo tidak akan terpotong dua kali.'
                : (e?.message ?? 'Terjadi kesalahan'),
            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
          if (refunded) ...[
            const SizedBox(height: 8),
            const Text('Saldo Anda tidak terpotong.',
                style: TextStyle(color: AppColors.success, fontSize: 12, fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 20),
          if (needsBalance)
            ElevatedButton(
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PurchaseScreen())),
              child: const Text('Beli e-Meterai'),
            )
          else if (unknownOutcome)
            ElevatedButton(onPressed: _executeStamp, child: const Text('Coba lagi'))
          else if (code != 'PIN_LOCKED' && code != 'DOCUMENT_ALREADY_STAMPED')
            ElevatedButton(
              onPressed: () => setState(() {
                _step = _Step.pin;
                _pin = '';
                _pinError = null;
              }),
              child: const Text('Coba lagi'),
            ),
          TextButton(
            onPressed: () => Navigator.of(context)
                .pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const RootShell()), (r) => false),
            child: const Text('Kembali ke Beranda'),
          ),
        ],
      ),
    );
  }
}
