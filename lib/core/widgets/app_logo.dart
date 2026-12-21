import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Logo SPPGIndonesia / KAT dari asset assets/images/logo.jpeg.
///
/// Menggunakan [BoxFit.contain] agar seluruh logo selalu tampil utuh
/// dan berada di tengah kotak tanpa terpotong.
class AppLogo extends StatelessWidget {
  /// Ukuran kotak logo (persegi).
  final double size;

  final double borderRadius;

  /// Warna latar kotak.
  final Color backgroundColor;

  final Border? border;

  /// Proporsi ruang isi di dalam kotak (0.1 - 1.0).
  /// Nilai 1.0 = tanpa padding tambahan; lebih kecil = memberi ruang tepi.
  final double fill;

  const AppLogo({
    super.key,
    this.size = 36,
    this.borderRadius = 8,
    this.backgroundColor = Colors.white,
    this.border,
    this.fill = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final double box = size;
    final double fillRatio = fill.clamp(0.1, 1.0);
    final double pad = box * (1 - fillRatio) / 2;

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
          child: Padding(
            padding: EdgeInsets.all(pad),
            child: Center(
              child: Image.asset(
                'assets/images/logo.jpeg',
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
                errorBuilder: (_, _, _) => Icon(
                  Icons.hub_rounded,
                  color: const Color(0xFF202878),
                  size: box * 0.6,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}