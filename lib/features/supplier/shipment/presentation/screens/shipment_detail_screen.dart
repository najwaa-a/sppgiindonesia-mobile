import 'package:flutter/material.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';

class ShipmentItemDetail {
  final String name;
  final String quantityText;

  const ShipmentItemDetail({
    required this.name,
    required this.quantityText,
  });
}

/// Memecah teks metadata PoD & pengiriman dari kolom
/// `transactions.shipping_details` dan `shipment_confirmations.keterangan`.
class ParsedPodInfo {
  final String? photoUrl;
  final String? photoFallbackName;
  final String? recipientName;
  final String? courierInfo;
  final List<String> notes;
  final List<String> extraLines;

  const ParsedPodInfo({
    this.photoUrl,
    this.photoFallbackName,
    this.recipientName,
    this.courierInfo,
    this.notes = const [],
    this.extraLines = const [],
  });

  bool get hasPhotoUrl => photoUrl != null && photoUrl!.trim().isNotEmpty;

  static ParsedPodInfo parse({
    String? shippingDetails,
    Iterable<String> confirmationNotes = const [],
  }) {
    final allParts = <String>[
      if (shippingDetails != null && shippingDetails.trim().isNotEmpty)
        shippingDetails.trim(),
      ...confirmationNotes.where((s) => s.trim().isNotEmpty),
    ];
    final combined = allParts.join(' | ');

    String? photoUrl;
    String? photoFallbackName;
    String? recipientName;
    String? courierInfo;
    final notes = <String>[];
    final extraLines = <String>[];

    // 1. Cari URL dari format utama "Foto PoD: https://..."
    final podUrlMatch = RegExp(
      r'Foto PoD:\s*(https?://[^\s|]+)',
      caseSensitive: false,
    ).firstMatch(combined);

    if (podUrlMatch != null) {
      photoUrl = podUrlMatch.group(1)?.trim();
    } else {
      // Fallback jika URL gambar disimpan langsung tanpa awalan "Foto PoD:"
      final fallbackUrlMatch = RegExp(
        r'(https?://[^\s|]*(?:pod-photos|\.(?:jpg|jpeg|png|webp))[^\s|]*)',
        caseSensitive: false,
      ).firstMatch(combined);
      if (fallbackUrlMatch != null) {
        photoUrl = fallbackUrlMatch.group(1)?.trim();
      }
    }

    // 2. Pisahkan tiap bagian berdasarkan tanda "|"
    final seenNotes = <String>{};
    final seenExtra = <String>{};

    for (final rawBlock in allParts) {
      for (final rawSeg in rawBlock.split('|')) {
        final seg = rawSeg.trim();
        if (seg.isEmpty) continue;

        final lower = seg.toLowerCase();

        // Penerima dapur (format: "PoD Supplier • Penerima Dapur: Nama")
        final recipientMatch = RegExp(
          r'Penerima Dapur:\s*(.+)$',
          caseSensitive: false,
        ).firstMatch(seg);
        if (recipientMatch != null) {
          final value = recipientMatch.group(1)?.trim();
          if (value != null && value.isNotEmpty) {
            recipientName = value;
          }
          continue;
        }

        if (lower.startsWith('foto pod:') || lower == 'tanpa lampiran foto') {
          continue;
        }

        if (lower.startsWith('foto terlampir:')) {
          final val = seg.substring('foto terlampir:'.length).trim();
          if (val.isNotEmpty) photoFallbackName = val;
          continue;
        }

        // Info kurir dari shipment_screen.dart
        if (lower.startsWith('kurir:')) {
          final val = seg.split('•').first.substring('kurir:'.length).trim();
          if (val.isNotEmpty) courierInfo = val;
          continue;
        }

        if (lower.startsWith('catatan:')) {
          final val = seg.substring('catatan:'.length).trim();
          if (val.isNotEmpty && seenNotes.add(val.toLowerCase())) {
            notes.add(val);
          }
          continue;
        }

        if (photoUrl != null && seg == photoUrl) continue;

        if (seenExtra.add(seg.toLowerCase())) {
          extraLines.add(seg);
        }
      }
    }

    return ParsedPodInfo(
      photoUrl: photoUrl,
      photoFallbackName: photoFallbackName,
      recipientName: recipientName,
      courierInfo: courierInfo,
      notes: notes,
      extraLines: extraLines,
    );
  }
}

/// Halaman Detail Riwayat Pengiriman beserta pratinjau foto Bukti Serah Terima (PoD)
class ShipmentDetailScreen extends StatelessWidget {
  final String poNumber;
  final String statusLabel;
  final String kitchenName;
  final String supplierName;
  final String orderDateText;
  final String? confirmationDateText;
  final String? receivedQtyText;
  final int? attendeeCount;
  final ParsedPodInfo podInfo;
  final List<ShipmentItemDetail> items;

  const ShipmentDetailScreen({
    super.key,
    required this.poNumber,
    required this.statusLabel,
    required this.kitchenName,
    required this.supplierName,
    required this.orderDateText,
    this.confirmationDateText,
    this.receivedQtyText,
    this.attendeeCount,
    this.podInfo = const ParsedPodInfo(),
    this.items = const [],
  });

  void _openFullImage(BuildContext context, String url) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Center(
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  loadingBuilder: (_, child, progress) {
                    if (progress == null) return child;
                    return const CircularProgressIndicator(color: Colors.white);
                  },
                  errorBuilder: (_, _, _) => const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Foto bukti serah terima gagal dimuat.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                icon: const Icon(Icons.close, color: Colors.white),
                tooltip: 'Tutup',
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primaryNavy,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.darkNavy,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0x33E0E0FF)),
            ),
            child: const Icon(Icons.arrow_back, size: 20, color: Colors.white),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        titleSpacing: 4,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Detail Riwayat Pengiriman',
              style: TextStyle(
                fontFamily: 'RedHatText',
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Ringkasan pesanan & bukti serah terima',
              style: TextStyle(
                fontFamily: 'InstrumentSans',
                fontSize: 12,
                color: Color(0xFFE0E0FF),
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeaderCard(),
                const SizedBox(height: 14),
                _buildPodPhotoCard(context),
                const SizedBox(height: 14),
                _buildShipmentInfoCard(),
                const SizedBox(height: 14),
                _buildItemsCard(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    return _sectionCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'NOMOR PURCHASE ORDER',
                  style: TextStyle(
                    fontFamily: 'InstrumentSans',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  poNumber,
                  style: const TextStyle(
                    fontFamily: 'RedHatText',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  kitchenName,
                  style: const TextStyle(
                    fontFamily: 'InstrumentSans',
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.successGreen.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.successGreen.withValues(alpha: 0.35),
              ),
            ),
            child: Text(
              statusLabel,
              style: const TextStyle(
                fontFamily: 'InstrumentSans',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.successGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPodPhotoCard(BuildContext context) {
    final photoUrl = podInfo.photoUrl;

    return _sectionCard(
      title: 'Bukti Serah Terima (PoD)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (photoUrl != null && photoUrl.isNotEmpty) ...[
            GestureDetector(
              onTap: () => _openFullImage(context, photoUrl),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 16 / 10,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(
                        photoUrl,
                        fit: BoxFit.cover,
                        loadingBuilder: (_, child, progress) {
                          if (progress == null) return child;
                          return Container(
                            color: AppColors.surfaceSecondary,
                            child: const Center(
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          );
                        },
                        errorBuilder: (_, _, _) => Container(
                          color: AppColors.surfaceSecondary,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.all(16),
                          child: const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.broken_image_outlined,
                                size: 32,
                                color: AppColors.textSecondary,
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Foto gagal dimuat.\nPastikan bucket pod-photos bersifat publik dan koneksi stabil.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        right: 10,
                        bottom: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.zoom_in, size: 15, color: Colors.white),
                              SizedBox(width: 4),
                              Text(
                                'Perbesar',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
          ] else if (podInfo.photoFallbackName != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.accentAmber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.accentAmber.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 20,
                    color: Color(0xFF8A5A00),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Nama file foto tercatat (${podInfo.photoFallbackName}), tetapi gambar belum tersimpan di server storage.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textPrimary,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.surfaceSecondary,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.divider),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.image_not_supported_outlined,
                    size: 30,
                    color: AppColors.textSecondary,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Belum ada foto bukti serah terima',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          _infoRow('Penerima Dapur', podInfo.recipientName ?? '-'),
          _infoRow('Tanggal Konfirmasi', confirmationDateText ?? '-'),
          if (receivedQtyText != null && receivedQtyText!.isNotEmpty)
            _infoRow('Total Kuantitas', receivedQtyText!),
          if (attendeeCount != null && attendeeCount! > 0)
            _infoRow('Penerima Hadir', '$attendeeCount orang'),
          if (podInfo.notes.isNotEmpty)
            _infoRow('Catatan PoD', podInfo.notes.join('\n')),
          if (podInfo.extraLines.isNotEmpty)
            _infoRow('Keterangan Lain', podInfo.extraLines.join('\n')),
        ],
      ),
    );
  }

  Widget _buildShipmentInfoCard() {
    return _sectionCard(
      title: 'Informasi Pengiriman',
      child: Column(
        children: [
          _infoRow('Supplier', supplierName),
          _infoRow('Tujuan Dapur', kitchenName),
          _infoRow('Tanggal Order', orderDateText),
          if (podInfo.courierInfo != null && podInfo.courierInfo!.isNotEmpty)
            _infoRow('Kurir / Armada', podInfo.courierInfo!),
        ],
      ),
    );
  }

  Widget _buildItemsCard() {
    return _sectionCard(
      title: 'Rincian Bahan Pangan (${items.length})',
      child: items.isEmpty
          ? const Text(
              'Rincian bahan belum tercatat.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            )
          : Column(
              children: List.generate(items.length, (index) {
                final item = items[index];
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              item.name,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            item.quantityText.isNotEmpty
                                ? item.quantityText
                                : '-',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primaryNavy,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (index < items.length - 1)
                      const Divider(height: 1, color: AppColors.divider),
                  ],
                );
              }),
            ),
    );
  }

  Widget _sectionCard({String? title, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'InstrumentSans',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}