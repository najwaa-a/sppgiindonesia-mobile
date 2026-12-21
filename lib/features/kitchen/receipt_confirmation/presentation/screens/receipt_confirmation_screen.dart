import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:posmbg_mobile/core/constants/app_constants.dart';
import 'package:posmbg_mobile/core/constants/supabase_tables.dart';
import 'package:posmbg_mobile/core/network/supabase_service.dart';
import 'package:posmbg_mobile/core/theme/app_colors.dart';
import 'package:posmbg_mobile/core/theme/app_text_styles.dart';
import 'package:posmbg_mobile/core/widgets/custom_button.dart';
import 'package:posmbg_mobile/core/widgets/custom_card.dart';
import 'package:posmbg_mobile/features/profile/data/repositories/profile_repository_impl.dart';

class _IncomingLineItem {
  final int id;
  final String productName;
  final String unit;
  final double orderedQty;
  final TextEditingController receivedController;

  _IncomingLineItem({
    required this.id,
    required this.productName,
    required this.unit,
    required this.orderedQty,
    required this.receivedController,
  });
}

class _PendingShipmentPo {
  final int id;
  final int businessId;
  final String poCode;
  final String supplierName;
  final String statusBadge;
  final String shippingDetails;
  final List<_IncomingLineItem> lines;

  const _PendingShipmentPo({
    required this.id,
    required this.businessId,
    required this.poCode,
    required this.supplierName,
    required this.statusBadge,
    required this.shippingDetails,
    required this.lines,
  });
}

/// Layar Konfirmasi Penerimaan Bahan oleh Petugas Dapur MBG
class ReceiptConfirmationScreen extends StatefulWidget {
  final int? transactionId;

  const ReceiptConfirmationScreen({super.key, this.transactionId});

  @override
  State<ReceiptConfirmationScreen> createState() =>
      _ReceiptConfirmationScreenState();
}

class _ReceiptConfirmationScreenState extends State<ReceiptConfirmationScreen> {
  final _beneficiaryController = TextEditingController(text: '350');
  final _receiverController = TextEditingController();
  final _notesController = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;

  List<_PendingShipmentPo> _pendingPos = [];
  int? _selectedTxId;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  @override
  void dispose() {
    _beneficiaryController.dispose();
    _receiverController.dispose();
    _notesController.dispose();
    for (final po in _pendingPos) {
      for (final line in po.lines) {
        line.receivedController.dispose();
      }
    }
    super.dispose();
  }

  Future<void> _initData() async {
    // Isi nama petugas penerima otomatis dari akun dapur yang sedang login
    try {
      final profile = await ProfileRepositoryImpl().getProfile(
        fallbackRole: AppConstants.roleKitchen,
      );
      if (mounted && _receiverController.text.isEmpty) {
        _receiverController.text = profile.fullName;
      }
    } catch (_) {}

    if (!SupabaseService.isInitialized) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final client = SupabaseService.client;

      final results = await Future.wait([
        client
            .from(SupabaseTables.transactions)
            .select(
              'id, business_id, type, status, shipping_status, '
              'invoice_no, ref_no, shipping_details, contact_id, created_at',
            )
            .eq('type', 'purchase')
            .order('created_at', ascending: false)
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

      // Filter hanya PO yang belum berstatus received/delivered
      final activeTxRows = txRows.where((tx) {
        final status = (tx['status'] ?? '').toString().toLowerCase();
        final shipStatus = (tx['shipping_status'] ?? '')
            .toString()
            .toLowerCase();
        return status != 'received' && shipStatus != 'delivered';
      }).toList();

      final contactMap = <int, String>{};
      for (final c in contactRows) {
        final id = _toInt(c['id']);
        if (id != null) {
          final business = (c['supplier_business_name'] ?? '')
              .toString()
              .trim();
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

      final txIds = activeTxRows
          .map((t) => _toInt(t['id']))
          .whereType<int>()
          .toList();

      final linesByTx = <int, List<_IncomingLineItem>>{};
      if (txIds.isNotEmpty) {
        final lineRows = List.from(
          await client
              .from(SupabaseTables.purchaseLines)
              .select(
                'id, transaction_id, product_id, quantity, po_quantity_purchased',
              )
              .inFilter('transaction_id', txIds),
        );

        for (final line in lineRows) {
          final lineId = _toInt(line['id']) ?? 0;
          final txId = _toInt(line['transaction_id']);
          final prodId = _toInt(line['product_id']);
          if (txId == null) continue;

          final prod = prodId != null ? productMap[prodId] : null;
          final prodName = (prod?['name'] ?? 'Bahan #$prodId').toString();
          final unitId = _toInt(prod?['unit_id']);
          final unitLabel = unitId != null && (unitMap[unitId] ?? '').isNotEmpty
              ? unitMap[unitId]!
              : 'Kg';

          final qty = _toDouble(
            line['quantity'] ?? line['po_quantity_purchased'] ?? 0,
          );

          linesByTx
              .putIfAbsent(txId, () => [])
              .add(
                _IncomingLineItem(
                  id: lineId,
                  productName: prodName,
                  unit: unitLabel,
                  orderedQty: qty,
                  receivedController: TextEditingController(
                    text: _formatQty(qty),
                  ),
                ),
              );
        }
      }

      final parsedPos = activeTxRows.map((tx) {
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

        final shipStatus = (tx['shipping_status'] ?? '')
            .toString()
            .trim()
            .toUpperCase();
        final status = (tx['status'] ?? '').toString().trim().toUpperCase();
        final badge = shipStatus.isNotEmpty
            ? shipStatus
            : (status.isNotEmpty ? status : 'ORDERED');

        final shipDetails = (tx['shipping_details'] ?? '').toString().trim();

        return _PendingShipmentPo(
          id: id,
          businessId: businessId,
          poCode: poCode,
          supplierName: supplierName,
          statusBadge: badge,
          shippingDetails: shipDetails.isNotEmpty
              ? shipDetails
              : 'Menunggu verifikasi penerimaan dapur',
          lines: linesByTx[id] ?? [],
        );
      }).toList();

      int? initialSelected;
      if (widget.transactionId != null &&
          parsedPos.any((p) => p.id == widget.transactionId)) {
        initialSelected = widget.transactionId;
      } else if (parsedPos.isNotEmpty) {
        initialSelected = parsedPos.first.id;
      }

      if (!mounted) return;
      setState(() {
        _pendingPos = parsedPos;
        _selectedTxId = initialSelected;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memuat data pengiriman: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  _PendingShipmentPo? get _selectedPo {
    if (_selectedTxId == null) return null;
    for (final po in _pendingPos) {
      if (po.id == _selectedTxId) return po;
    }
    return null;
  }

  Future<void> _submitConfirmation() async {
    final po = _selectedPo;
    if (po == null || _isSubmitting) return;

    final receiverName = _receiverController.text.trim();
    if (receiverName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama petugas penerima wajib diisi.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final client = SupabaseService.client;

      double totalReceived = 0;
      final itemNotes = <String>[];

      for (final line in po.lines) {
        final actual =
            double.tryParse(
              line.receivedController.text.replaceAll(',', '.').trim(),
            ) ??
            0;
        totalReceived += actual;
        itemNotes.add(
          '${line.productName}: ${_formatQty(actual)}/${_formatQty(line.orderedQty)} ${line.unit}',
        );
      }

      final beneficiaryCount =
          int.tryParse(_beneficiaryController.text.trim()) ?? 0;
      final todayDate = DateTime.now().toIso8601String().split('T').first;
      final extraNote = _notesController.text.trim();

      final summaryParts = <String>[
        'Diterima oleh: $receiverName',
        if (itemNotes.isNotEmpty) 'Rincian fisik: ${itemNotes.join(', ')}',
        if (extraNote.isNotEmpty) 'Catatan: $extraNote',
      ];

      // 1. Simpan ke tabel shipment_confirmations
      await client.from(SupabaseTables.shipmentConfirmations).insert({
        'transaction_id': po.id,
        'jumlah_diterima': totalReceived,
        'jumlah_penerima_hadir': beneficiaryCount,
        'tanggal_konfirmasi': todayDate,
        'keterangan': summaryParts.join(' | '),
        'business_id': po.businessId,
      });

      // 2. Perbarui status PO pada tabel transactions menjadi received / delivered
      await client
          .from(SupabaseTables.transactions)
          .update({'status': 'received', 'shipping_status': 'delivered'})
          .eq('id', po.id);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Penerimaan ${po.poCode} berhasil dikonfirmasi & masuk Riwayat!',
          ),
          backgroundColor: AppColors.successGreen,
        ),
      );
      context.pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan konfirmasi: $e'),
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

  String _formatQty(double qty) {
    if (qty == qty.toInt()) return qty.toInt().toString();
    return qty.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final po = _selectedPo;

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
              'Konfirmasi Penerimaan',
              style: TextStyle(
                fontFamily: 'RedHatText',
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Pencocokan fisik & serah terima',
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
          : _pendingPos.isEmpty || po == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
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
                      child: const Icon(Icons.inventory_2_outlined, size: 24, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Tidak ada pesanan untuk dikonfirmasi.',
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
                      'Riwayat pesanan yang sudah tiba akan muncul di sini.',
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
                        onPressed: () => context.pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryNavy,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
                  // Pemilih PO jika ada lebih dari 1 pengiriman aktif
                  if (_pendingPos.length > 1) ...[
                    DropdownButtonFormField<int>(
                      key: ValueKey(_selectedTxId),
                      initialValue: _selectedTxId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Pilih Nomor PO / Pengiriman',
                      ),
                      items: _pendingPos
                          .map(
                            (item) => DropdownMenuItem<int>(
                              value: item.id,
                              child: Text(
                                '${item.poCode} — ${item.supplierName}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) => setState(() => _selectedTxId = val),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Info PO & Supplier dari Supabase
                  CustomCard(
                    color: AppColors.primaryNavy.withValues(alpha: 0.05),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Nomor PO: ${po.poCode}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.accentAmber,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                po.statusBadge,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Supplier: ${po.supplierName}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          po.shippingDetails,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Perbandingan Kuantitas Surat Jalan vs Fisik Diterima
                  Text(
                    'Verifikasi Kuantitas Fisik (Timbangan)',
                    style: AppTextStyles.headingSmall,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Pastikan kuantitas fisik yang ditimbang di dapur sesuai atau ubah angka jika terjadi selisih.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (po.lines.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: const Text(
                        'Tidak ada rincian item pada PO ini.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    )
                  else
                    ...List.generate(po.lines.length, (index) {
                      final line = po.lines[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildQtyComparisonItem(
                          title: line.productName,
                          sentQty:
                              '${_formatQty(line.orderedQty)} ${line.unit} (Pesanan PO)',
                          controller: line.receivedController,
                          unit: line.unit,
                        ),
                      );
                    }),
                  const SizedBox(height: 16),

                  // Jumlah Penerima Manfaat & Petugas
                  Text(
                    'Data Operasional Sekolah / MBG',
                    style: AppTextStyles.headingSmall,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _beneficiaryController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Jumlah Penerima Manfaat (Siswa) Hadir',
                      prefixIcon: Icon(Icons.groups_outlined),
                      helperText:
                          'Digunakan untuk kalkulasi rasio kecukupan gizi harian',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _receiverController,
                    decoration: const InputDecoration(
                      labelText: 'Nama Petugas Penerima Dapur',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _notesController,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Catatan Kondisi Barang (Opsional)',
                      hintText: 'Contoh: Kondisi segar, timbangan sesuai',
                      prefixIcon: Icon(Icons.note_alt_outlined),
                    ),
                  ),
                  const SizedBox(height: 32),

                  CustomButton(
                    label: _isSubmitting
                        ? 'Menyimpan Konfirmasi...'
                        : 'Konfirmasi Serah Terima Selesai',
                    icon: Icons.check_circle_outline,
                    backgroundColor: AppColors.successGreen,
                    onPressed: _submitConfirmation,
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildQtyComparisonItem({
    required String title,
    required String sentQty,
    required TextEditingController controller,
    required String unit,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sentQty,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 110,
            child: TextFormField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                suffixText: unit,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
