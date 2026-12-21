import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Logo SPPGIndonesia dari asset assets/images/logo.jpeg.
///
/// Asset aslinya portrait (1131x1600) dengan banyak ruang kosong, sedangkan
/// isi logo hanya menempati area kecil di tengah (tidak simetris). Karena itu
/// widget ini menghitung sendiri skala + offset agar:
/// - tulisan logo terlihat besar (memenuhi [fill] dari lebar kotak), dan
/// - titik tengah tulisan logo tepat di tengah kotak.
class AppLogo extends StatelessWidget {
  /// Ukuran kotak logo (persegi).
  final double size;

  final double borderRadius;

  /// Warna latar kotak. Default disamakan dengan latar asset agar tidak
  /// terlihat ada kotak abu-abu di dalam badge putih.
  final Color backgroundColor;

  final Border? border;

  /// Proporsi lebar kotak yang dipakai tulisan logo (0.0 - 1.0).
  final double fill;

  const AppLogo({
    super.key,
    this.size = 36,
    this.borderRadius = 8,
    this.backgroundColor = const Color(0xFFF7F7F7),
    this.border,
    this.fill = 1.0,
  });

  // Geometri asset asli.
  static const double _imgW = 1131;
  static const double _imgH = 1600;

  /// Bounding box isi logo pada asset (hasil pengukuran piksel).
  static const double _contentLeft = 346;
  static const double _contentTop = 723;
  static const double _contentRight = 703;
  static const double _contentBottom = 885;

  static const double _contentW = _contentRight - _contentLeft;
  static const double _contentCx = (_contentLeft + _contentRight) / 2;
  static const double _contentCy = (_contentTop + _contentBottom) / 2;

  @override
  Widget build(BuildContext context) {
    final double box = size;
    final double fillRatio = fill.clamp(0.1, 1.0);

    // Skala supaya lebar isi logo = fillRatio * kotak.
    final double contentWTarget = box * fillRatio;
    final double imgW = contentWTarget * (_imgW / _contentW);
    final double imgH = imgW * (_imgH / _imgW);

    // Posisikan agar pusat isi logo jatuh tepat di pusat kotak.
    final double left = box / 2 - (_contentCx / _imgW) * imgW;
    final double top = box / 2 - (_contentCy / _imgH) * imgH;

    return SizedBox(
      width: box,
      height: box,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(borderRadius),
          border: border,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(
            math.max(0, borderRadius - (border == null ? 0 : 1)),
          ),
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                left: left,
                top: top,
                width: imgW,
                height: imgH,
                child: Image.asset(
                  'assets/images/logo.jpeg',
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (_, _, _) => Center(
                    child: Icon(
                      Icons.hub_rounded,
                      color: const Color(0xFF202878),
                      size: box * 0.6,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}