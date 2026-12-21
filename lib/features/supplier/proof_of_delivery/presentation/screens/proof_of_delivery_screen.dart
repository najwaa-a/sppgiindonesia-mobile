import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:posmbg_mobile/core/constants/app_constants.dart';
import 'package:posmbg_mobile/core/constants/supabase_tables.dart';
import 'package:posmbg_mobile/core/network/supabase_service.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';
import 'package:posmbg_mobile/core/theme/app_text_styles.dart';
import 'package:posmbg_mobile/core/widgets/custom_button.dart';
import 'package:posmbg_mobile/core/widgets/custom_card.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _PodOrderOption {
  final int id;
  final int businessId;
  final String poCode;
  final String kitchenName;
  final String supplierName;
  final double totalQty;
  final String itemsSummary;

  const _PodOrderOption({
    required this.id,
    required this.businessId,
    required this.poCode,
    required this.kitchenName,
    required this.supplierName,
    required this.totalQty,
    required this.itemsSummary,
  });
}

/// Layar Bukti Serah Terima (Proof of Delivery) dengan upload foto asli ke Supabase
class ProofOfDeliveryScreen extends StatefulWidget {
  final int? transactionId;

  const ProofOfDeliveryScreen({
    super.key,
    this.transactionId,
  });

  @override
  State<ProofOfDeliveryScreen> createState() => _ProofOfDeliveryScreenState();
}

class _ProofOfDeliveryScreenState extends State<ProofOfDeliveryScreen> {
  final _recipientController = TextEditingController();
  final _notesController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  bool _isLoading = true;
  bool _isSubmitting = false;

  Uint8List? _photoBytes;
  String? _photoName;

  List<_PodOrderOption> _orders = [];
  int? _selectedTxId;

  @override
  void initState() {
    super.initState();
    _loadPodData();
  }

  @override
  void dispose() {
    _recipientController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      if (bytes.lengthInBytes > 5 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ukuran foto melebihi batas maksimal 5MB.'),
            backgroundColor: AppColors.errorRed,
          ),
        );
        return;
      }

      if (!mounted) return;
      setState(() {
        _photoBytes = bytes;
        _photoName = picked.name;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memilih foto: $e'),
          backgroundColor: AppColors.errorRed,
        ),
      );
    }
  }

  void _showPhotoSourceOptions() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.primaryNavy,
                ),
                title: const Text('Pilih Foto dari Galeri / File'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickPhoto(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  color: AppColors.primaryNavy,
                ),
                title: const Text('Ambil Foto dari Kamera'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickPhoto(ImageSource.camera);
                },
              ),
              if (_photoBytes != null)
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline,
                    color: AppColors.errorRed,
                  ),
                  title: const Text(
                    'Hapus Foto',
                    style: TextStyle(color: AppColors.errorRed),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    setState(() {
                      _photoBytes = null;
                      _photoName = null;
                    });
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _loadPodData() async {
    if (!SupabaseService.isInitialized) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      final client = SupabaseService.client;

      final results = await Future.wait([
        client
            .from(SupabaseTables.transactions)
            .select(
              'id, business_id, type, status, shipping_status, '
              'invoice_no, ref_no, contact_id, created_at',
            )
            .eq('type', 'purchase')
            .order('id', ascending: false)
            .limit(30),
        client
            .from(SupabaseTables.contacts)
            .select('id, supplier_business_name, name'),
        client.from(SupabaseTables.products).select('id, name, unit_id'),
        client.from(SupabaseTables.units).select('id, short_name, actual_name'),
      ]);

      final txRows = List.from(results[0] as List);
      final contactRows = List.from(results[1] as List);
      final productRows = List.from(results[2] as List);
      final unitRows = List.from(results[3] as List);

      String kitchenLabel = 'Dapur MBG Sentra';
      try {
        final kitchenProfiles = List.from(
          await client
              .from(SupabaseTables.profiles)
              .select('full_name, entity_code, email')
              .eq('role', AppConstants.roleKitchen),
        );
        if (kitchenProfiles.isNotEmpty) {
          final kp = kitchenProfiles.firstWhere(
            (p) =>
                (p['entity_code'] ?? '').toString().trim().isNotEmpty ||
                (p['email'] ?? '').toString().trim().isNotEmpty,
            orElse: () => kitchenProfiles.first,
          );
          final code = (kp['entity_code'] ?? '').toString().trim();
          final name = (kp['full_name'] ?? '').toString().trim();
          if (name.isNotEmpty && code.isNotEmpty) {
            kitchenLabel = 'Dapur MBG ($name • $code)';
          } else if (name.isNotEmpty) {
            kitchenLabel = 'Dapur MBG ($name)';
          } else if (code.isNotEmpty) {
            kitchenLabel = 'Dapur MBG ($code)';
          }
          if (name.isNotEmpty && _recipientController.text.isEmpty) {
            _recipientController.text = name;
          }
        }
      } catch (_) {}

      final contactMap = <int, String>{};
      for (final c in contactRows) {
        final id = _toInt(c['id']);
        if (id != null) {
          final business = (c['supplier_business_name'] ?? '').toString().trim();
          final person = (c['name'] ?? '').toString().trim();
          contactMap[id] = business.isNotEmpty
              ? business
              : (person.isNotEmpty ? person : 'Supplier #$id');
        }
      }

      final unitMap = <int, String>{};
      for (final u in unitRows) {
        final id = _toInt(u['id']);
        if (id != null) {
          final shortName = (u['short_name'] ?? '').toString().trim();
          final actualName = (u['actual_name'] ?? '').toString().trim();
          unitMap[id] = shortName.isNotEmpty ? shortName : actualName;
        }
      }

      final productMap = <int, Map<String, dynamic>>{};
      for (final p in productRows) {
        final id = _toInt(p['id']);
        if (id != null) productMap[id] = p;
      }

      final activeTxRows = txRows.where((tx) {
        final id = _toInt(tx['id']);
        if (widget.transactionId != null && id == widget.transactionId) {
          return true;
        }
        final status = (tx['status'] ?? '').toString().toLowerCase();
        final shipStatus =
            (tx['shipping_status'] ?? '').toString().toLowerCase();
        return status != 'received' && shipStatus != 'delivered';
      }).toList();

      final txIds = activeTxRows
          .map((t) => _toInt(t['id']))
          .whereType<int>()
          .toList();

      final linesByTx = <int, List<String>>{};
      final qtyByTx = <int, double>{};
      if (txIds.isNotEmpty) {
        final lineRows = List.from(
          await client
              .from(SupabaseTables.purchaseLines)
              .select('transaction_id, product_id, quantity, po_quantity_purchased')
              .inFilter('transaction_id', txIds),
        );

        for (final line in lineRows) {
          final txId = _toInt(line['transaction_id']);
          final prodId = _toInt(line['product_id']);
          if (txId == null) continue;

          final prod = prodId != null ? productMap[prodId] : null;
          final prodName = (prod?['name'] ?? 'Bahan #$prodId').toString();
          final unitId = _toInt(prod?['unit_id']);
          final unitLabel = unitId != null ? (unitMap[unitId] ?? '') : '';

          final qty = _toDouble(
            line['quantity'] ?? line['po_quantity_purchased'] ?? 0,
          );
          qtyByTx[txId] = (qtyByTx[txId] ?? 0) + qty;

          final qtyFormatted =
              qty == qty.toInt() ? qty.toInt().toString() : qty.toStringAsFixed(1);
          linesByTx
              .putIfAbsent(txId, () => [])
              .add('$prodName $qtyFormatted $unitLabel'.trim());
        }
      }

      final parsed = activeTxRows.map((tx) {
        final id = _toInt(tx['id']) ?? 0;
        final businessId = _toInt(tx['business_id']) ?? 1;
        final refNo = (tx['ref_no'] ?? '').toString().trim();
        final invoiceNo = (tx['invoice_no'] ?? '').toString().trim();
        final poCode = refNo.isNotEmpty
            ? refNo
            : (invoiceNo.isNotEmpty ? invoiceNo : 'PO-$id');

        final contactId = _toInt(tx['contact_id']);
        final supplierName = contactId != null
            ? (contactMap[contactId] ?? 'Supplier Mitra')
            : 'Supplier Mitra';

        final itemList = linesByTx[id] ?? [];

        return _PodOrderOption(
          id: id,
          businessId: businessId,
          poCode: poCode,
          kitchenName: kitchenLabel,
          supplierName: supplierName,
          totalQty: qtyByTx[id] ?? 0,
          itemsSummary: itemList.isNotEmpty
              ? itemList.join(', ')
              : 'Rincian bahan belum tercatat',
        );
      }).toList();

      int? initialId;
      if (widget.transactionId != null &&
          parsed.any((o) => o.id == widget.transactionId)) {
        initialId = widget.transactionId;
      } else if (parsed.isNotEmpty) {
        initialId = parsed.first.id;
      }

      if (!mounted) return;
      setState(() {
        _orders = parsed;
        _selectedTxId = initialId;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memuat data PoD: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  _PodOrderOption? get _selectedOrder {
    if (_selectedTxId == null) return null;
    for (final o in _orders) {
      if (o.id == _selectedTxId) return o;
    }
    return null;
  }

  Future<void> _submitProofOfDelivery() async {
    final order = _selectedOrder;
    if (order == null || _isSubmitting) return;

    final recipient = _recipientController.text.trim();
    if (recipient.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nama petugas dapur penerima wajib diisi.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final client = SupabaseService.client;
      final todayDate = DateTime.now().toIso8601String().split('T').first;
      final extraNote = _notesController.text.trim();

      // 1. Unggah foto ke Supabase Storage bucket 'pod-photos' jika dipilih
      String? uploadedPhotoUrl;
      if (_photoBytes != null && _photoName != null) {
        final ext = _photoName!.contains('.')
            ? _photoName!.split('.').last.toLowerCase()
            : 'jpg';
        final contentType = ext == 'png' ? 'image/png' : 'image/jpeg';
        final filePath =
            'pod_${order.id}_${DateTime.now().millisecondsSinceEpoch}.$ext';

        try {
          await client.storage.from('pod-photos').uploadBinary(
                filePath,
                _photoBytes!,
                fileOptions: FileOptions(
                  contentType: contentType,
                  upsert: true,
                ),
              );
          uploadedPhotoUrl =
              client.storage.from('pod-photos').getPublicUrl(filePath);
        } catch (storageErr) {
          debugPrint('Storage upload fallback: $storageErr');
        }
      }

      final photoNote = uploadedPhotoUrl != null
          ? 'Foto PoD: $uploadedPhotoUrl'
          : (_photoBytes != null
              ? 'Foto terlampir: ${_photoName ?? "bukti_timbangan.jpg"}'
              : 'Tanpa lampiran foto');

      final podInfo = [
        'PoD Supplier • Penerima Dapur: $recipient',
        photoNote,
        if (extraNote.isNotEmpty) 'Catatan: $extraNote',
      ].join(' | ');

      // 2. Simpan berita acara ke shipment_confirmations
      final existingConf = await client
          .from(SupabaseTables.shipmentConfirmations)
          .select('id, keterangan')
          .eq('transaction_id', order.id)
          .limit(1);

      if (existingConf.isEmpty) {
        await client.from(SupabaseTables.shipmentConfirmations).insert({
          'transaction_id': order.id,
          'jumlah_diterima': order.totalQty,
          'jumlah_penerima_hadir': 0,
          'tanggal_konfirmasi': todayDate,
          'keterangan': podInfo,
          'business_id': order.businessId,
        });
      } else {
        final existingNote =
            (existingConf.first['keterangan'] ?? '').toString().trim();
        await client
            .from(SupabaseTables.shipmentConfirmations)
            .update({
              'keterangan': existingNote.isNotEmpty
                  ? '$existingNote | $podInfo'
                  : podInfo,
            })
            .eq('id', existingConf.first['id']);
      }

      // 3. Perbarui status transaksi menjadi received & delivered
      //    sambil tetap menyimpan info kurir/armada sebelumnya jika ada
      final currentTx = await client
          .from(SupabaseTables.transactions)
          .select('shipping_details')
          .eq('id', order.id)
          .maybeSingle();
      final prevShip =
          (currentTx?['shipping_details'] ?? '').toString().trim();
      final mergedShippingDetails = prevShip.toLowerCase().startsWith('kurir:')
          ? '${prevShip.split('|').first.split('•').first.trim()} | $podInfo'
          : podInfo;

      await client
          .from(SupabaseTables.transactions)
          .update({
            'status': 'received',
            'shipping_status': 'delivered',
            'shipping_details': mergedShippingDetails,
          })
          .eq('id', order.id);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Bukti serah terima ${order.poCode} berhasil diunggah! Pengiriman selesai.',
          ),
          backgroundColor: AppColors.successGreen,
        ),
      );
      context.go('/supplier/dashboard');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengunggah bukti serah terima: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  int? _toInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    return int.tryParse(value.toString());
  }

  double _toDouble(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final order = _selectedOrder;

    return Scaffold(
      backgroundColor: AppColors.surface,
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
          onPressed: () => context.pop(),
        ),
        titleSpacing: 4,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Bukti Serah Terima (PoD)',
              style: TextStyle(
                fontFamily: 'RedHatText',
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Unggah foto timbangan & surat jalan',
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
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _orders.isEmpty || order == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 24,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSecondary,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.assignment_turned_in_outlined,
                            size: 24,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Tidak ada pengiriman yang menunggu PoD',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'InstrumentSans',
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Semua pesanan dari dapur sudah selesai dikonfirmasi.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'InstrumentSans',
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 44,
                          child: ElevatedButton(
                            onPressed: () => context.go('/supplier/dashboard'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryNavy,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text(
                              'Kembali ke Beranda',
                              style: TextStyle(
                                fontFamily: 'InstrumentSans',
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_orders.length > 1) ...[
                        DropdownButtonFormField<int>(
                          key: ValueKey(_selectedTxId),
                          initialValue: _selectedTxId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Pilih Nomor PO Pengiriman',
                          ),
                          items: _orders
                              .map(
                                (o) => DropdownMenuItem<int>(
                                  value: o.id,
                                  child: Text(
                                    '${o.poCode} — ${o.kitchenName}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) =>
                              setState(() => _selectedTxId = val),
                        ),
                        const SizedBox(height: 16),
                      ],

                      CustomCard(
                        color: AppColors.primaryNavy.withValues(alpha: 0.05),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Nomor PO: ${order.poCode}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tujuan: ${order.kitchenName}',
                              style: const TextStyle(fontSize: 13),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Barang: ${order.itemsSummary}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      Text(
                        'Dokumentasi Penyerahan Bahan',
                        style: AppTextStyles.headingSmall,
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Unggah foto bukti timbangan fisik di dapur dan catat nama petugas penerima.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Area Upload & Pratinjau Foto Bukti Fisik
                      InkWell(
                        onTap: _showPhotoSourceOptions,
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          width: double.infinity,
                          height: 210,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: _photoBytes != null
                                ? AppColors.successGreen.withValues(alpha: 0.08)
                                : AppColors.surfaceSecondary,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _photoBytes != null
                                  ? AppColors.successGreen
                                  : AppColors.divider,
                              width: 2,
                            ),
                          ),
                          child: _photoBytes != null
                              ? Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Image.memory(
                                      _photoBytes!,
                                      fit: BoxFit.cover,
                                    ),
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        color: Colors.black54,
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.check_circle,
                                              color: Colors.lightGreenAccent,
                                              size: 16,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                _photoName ?? 'Foto terlampir',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                            const Text(
                                              'Ganti',
                                              style: TextStyle(
                                                color: Colors.amberAccent,
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : const Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.add_a_photo_outlined,
                                        size: 44,
                                        color: AppColors.primaryNavy,
                                      ),
                                      SizedBox(height: 10),
                                      Text(
                                        'Ketuk untuk Pilih / Ambil Foto Timbangan',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.primaryNavy,
                                          fontSize: 13,
                                        ),
                                      ),
                                      SizedBox(height: 4),
                                      Text(
                                        'Format JPG/PNG maks. 5MB',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Nama Penerima
                      TextFormField(
                        controller: _recipientController,
                        decoration: const InputDecoration(
                          labelText: 'Nama Petugas Dapur Penerima',
                          prefixIcon: Icon(Icons.person_pin_outlined),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Catatan Tambahan
                      TextFormField(
                        controller: _notesController,
                        textInputAction: TextInputAction.done,
                        decoration: const InputDecoration(
                          labelText: 'Catatan Serah Terima (Opsional)',
                          hintText:
                              'Contoh: Karung beras dalam kondisi kering dan rapi.',
                          prefixIcon: Icon(Icons.note_alt_outlined),
                        ),
                      ),
                      const SizedBox(height: 32),

                      CustomButton(
                        label: _isSubmitting
                            ? 'Mengunggah PoD...'
                            : 'Kirim Bukti Serah Terima',
                        icon: Icons.cloud_upload_outlined,
                        backgroundColor: AppColors.primaryNavy,
                        onPressed: _submitProofOfDelivery,
                      ),
                    ],
                  ),
                ),
    );
  }
}