import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';
import 'stamp_confirmation_screen.dart';
import 'stamp_mark.dart';
import 'stamping_repository.dart';

/// SCR-024 (Posisikan stempel) — FR-021, FR-025.
/// Menampilkan halaman PDF yang sebenarnya; pengguna memilih halaman
/// lalu menggeser tanda ke posisi yang diinginkan. Koordinat dikirim
/// ternormalisasi 0..1 terhadap halaman (titik asal kiri-atas).
class StampPositioningScreen extends StatefulWidget {
  final String documentId;
  const StampPositioningScreen({super.key, required this.documentId});

  @override
  State<StampPositioningScreen> createState() => _StampPositioningScreenState();
}

class _StampPositioningScreenState extends State<StampPositioningScreen> {
  // Harus sama dengan backend (stamping/repository.go).
  static const double _signatureZoneX = 0.6;
  static const double _signatureZoneY = 0.7;
  static const double _stampWidth = 0.22; // terhadap lebar halaman

  final _repo = StampingRepository();
  PdfDocument? _document;
  Uint8List? _pageImage;
  double _pageAspect = 595 / 842; // lebar : tinggi (A4) sampai halaman dimuat
  int _page = 1;
  int _pageCount = 1;
  bool _loading = true;
  String? _loadError;

  Offset _position = const Offset(0.08, 0.68);
  bool _submitting = false;
  String? _error;

  /// Tinggi tanda terhadap tinggi halaman.
  double get _stampHeight => _stampWidth / StampMark.aspectRatio * _pageAspect;

  bool get _overlapsSignature =>
      _position.dx + _stampWidth > _signatureZoneX && _position.dy + _stampHeight > _signatureZoneY;

  @override
  void initState() {
    super.initState();
    _loadDocument();
  }

  @override
  void dispose() {
    _document?.close();
    super.dispose();
  }

  Future<void> _loadDocument() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final bytes = await ApiClient().getBytes('/documents/${widget.documentId}/file?variant=original');
      final document = await PdfDocument.openData(bytes);
      _document = document;
      _pageCount = document.pagesCount;
      await _renderPage(1);
    } on ApiException catch (e) {
      if (mounted) setState(() => _loadError = e.message);
    } catch (_) {
      if (mounted) setState(() => _loadError = 'Dokumen tidak dapat ditampilkan.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _renderPage(int number) async {
    final document = _document;
    if (document == null) return;
    final page = await document.getPage(number);
    final aspect = page.width / page.height;
    final image = await page.render(
      width: page.width * 2,
      height: page.height * 2,
      format: PdfPageImageFormat.png,
      backgroundColor: '#FFFFFF',
    );
    await page.close();
    if (!mounted) return;
    setState(() {
      _page = number;
      _pageAspect = aspect;
      _pageImage = image?.bytes;
      _position = _clamp(_position);
      _error = null;
    });
  }

  Offset _clamp(Offset p) {
    final maxX = 1.0 - _stampWidth;
    final maxY = 1.0 - _stampHeight;
    return Offset(
      p.dx.clamp(0.0, maxX < 0 ? 0.0 : maxX).toDouble(),
      p.dy.clamp(0.0, maxY < 0 ? 0.0 : maxY).toDouble(),
    );
  }

  Future<void> _confirmPosition() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await _repo.setPosition(
        documentId: widget.documentId,
        pageNumber: _page,
        x: _position.dx,
        y: _position.dy,
        width: _stampWidth,
        height: _stampHeight,
      );
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => StampConfirmationScreen(
            documentId: widget.documentId,
            stampPositionId: result['stamp_position_id'] as String,
            pageNumber: _page,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Posisikan Stempel'), backgroundColor: AppColors.background, elevation: 0),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _loadError != null
                  ? _loadFailed()
                  : _content(),
        ),
      ),
    );
  }

  Widget _loadFailed() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 40, color: AppColors.error),
          const SizedBox(height: 12),
          Text(_loadError!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 16),
          OutlinedButton(onPressed: _loadDocument, child: const Text('Coba lagi')),
        ],
      ),
    );
  }

  Widget _content() {
    final blocked = _overlapsSignature;
    return Column(
      children: [
        _pageSelector(),
        const SizedBox(height: 8),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: _pageAspect,
              child: LayoutBuilder(builder: (context, constraints) => _canvas(constraints.biggest)),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _statusBar(blocked),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 12.5)),
        ],
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: (_submitting || blocked) ? null : _confirmPosition,
            child: _submitting
                ? const SizedBox(
                    width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Lanjut'),
          ),
        ),
      ],
    );
  }

  Widget _pageSelector() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          tooltip: 'Halaman sebelumnya',
          onPressed: _page > 1 ? () => _renderPage(_page - 1) : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Text('Halaman $_page dari $_pageCount', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        IconButton(
          tooltip: 'Halaman berikutnya',
          onPressed: _page < _pageCount ? () => _renderPage(_page + 1) : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }

  Widget _canvas(Size size) {
    final image = _pageImage;
    return Container(
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: AppColors.border)),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          if (image != null) Positioned.fill(child: Image.memory(image, fit: BoxFit.fill, gaplessPlayback: true)),
          // Area tanda tangan yang tidak boleh ditimpa (BRULE-STAMP-01).
          Positioned(
            left: size.width * _signatureZoneX,
            top: size.height * _signatureZoneY,
            width: size.width * (1 - _signatureZoneX),
            height: size.height * (1 - _signatureZoneY),
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.error.withOpacity(0.08),
                  border: Border.all(color: AppColors.error.withOpacity(0.7), width: 1.2),
                ),
                alignment: Alignment.center,
                child: const Text('Area tanda tangan',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 9.5, color: AppColors.error, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
          Positioned(
            left: _position.dx * size.width,
            top: _position.dy * size.height,
            child: GestureDetector(
              onPanUpdate: (details) {
                setState(() {
                  _position = _clamp(Offset(
                    _position.dx + details.delta.dx / size.width,
                    _position.dy + details.delta.dy / size.height,
                  ));
                });
              },
              child: Semantics(
                label: 'Stempel, geser untuk memindahkan',
                child: Opacity(opacity: 0.92, child: StampMark(width: size.width * _stampWidth)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusBar(bool blocked) {
    final color = blocked ? AppColors.error : AppColors.success;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: blocked ? AppColors.errorTint : AppColors.successTint,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(blocked ? Icons.warning_amber_rounded : Icons.check_circle, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              blocked ? 'Menimpa area tanda tangan. Geser stempel ke tempat lain.' : 'Posisi valid. Geser stempel bila perlu.',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
            ),
          ),
        ],
      ),
    );
  }
}
