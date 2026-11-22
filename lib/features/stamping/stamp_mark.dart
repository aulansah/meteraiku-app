import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/theme/app_colors.dart';

/// Tanda "Bukti Pembubuhan" MeteraiKu — desain orisinal (bukan meterai
/// resmi negara). Proporsi 4:5, sama dengan tanda yang ditanam backend
/// ke PDF (providers.RenderStampMark: 480×600).
///
/// [verifyUrl] null → pratinjau (ikon QR), dipakai saat memposisikan.
class StampMark extends StatelessWidget {
  static const double aspectRatio = 480 / 600; // lebar : tinggi

  final double width;
  final String? verifyUrl;
  final String? code;
  const StampMark({super.key, required this.width, this.verifyUrl, this.code});

  @override
  Widget build(BuildContext context) {
    final height = width / aspectRatio;
    final qrSize = width * 0.80;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.primaryDark,
        border: Border.all(color: AppColors.secondary, width: width * 0.02),
        borderRadius: BorderRadius.circular(width * 0.04),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Text('METERAIKU',
              style: TextStyle(
                  color: AppColors.secondary, fontSize: width * 0.085, fontWeight: FontWeight.w800, letterSpacing: 1)),
          Container(
            width: qrSize,
            height: qrSize,
            color: Colors.white,
            alignment: Alignment.center,
            child: verifyUrl == null
                ? Icon(Icons.qr_code_2, size: qrSize * 0.9, color: AppColors.primaryDark)
                : QrImageView(
                    data: verifyUrl!,
                    version: QrVersions.auto,
                    size: qrSize,
                    padding: EdgeInsets.all(qrSize * 0.06),
                    backgroundColor: Colors.white,
                  ),
          ),
          if (code != null)
            FittedBox(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: width * 0.05),
                child: Text(code!,
                    style: TextStyle(color: Colors.white, fontSize: width * 0.065, fontWeight: FontWeight.w600)),
              ),
            ),
        ],
      ),
    );
  }
}
