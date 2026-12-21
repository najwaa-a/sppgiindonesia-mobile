import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posmbg_mobile/core/constants/app_constants.dart';
import 'package:posmbg_mobile/features/profile/data/datasources/profile_local_datasource.dart';
import 'package:posmbg_mobile/features/profile/data/models/profile_model.dart';
import 'package:posmbg_mobile/features/profile/data/repositories/profile_repository_impl.dart';
import 'package:posmbg_mobile/features/profile/presentation/screens/profile_screen.dart';
import 'package:posmbg_mobile/features/supplier/presentation/screens/supplier_dashboard_screen.dart';

void main() {
  tearDown(() async {
    await ProfileLocalDataSource().clearCache();
  });

  group('ProfileModel & ProfileRepositoryImpl', () {
    test('defaultForRole returns distinct kitchen and supplier profiles', () {
      final kitchen = ProfileModel.defaultForRole(AppConstants.roleKitchen);
      final supplier = ProfileModel.defaultForRole(AppConstants.roleSupplier);

      expect(kitchen.isKitchen, isTrue);
      expect(kitchen.roleLabel, 'Mitra Dapur MBG');
      expect(kitchen.nameFieldLabel, 'Nama Dapur');

      expect(supplier.isSupplier, isTrue);
      expect(supplier.roleLabel, 'Supplier Pangan Terverifikasi');
      expect(supplier.nameFieldLabel, 'Nama Lengkap / Nama Entitas');
    });

    test('fromJson and toJson round-trip preserves fields', () {
      final model = ProfileModel(
        id: 'user-123',
        fullName: 'Dapur Uji Coba',
        email: 'dapur@sppg.id',
        role: AppConstants.roleKitchen,
        phone: '+628111222333',
        address: 'Jl. Merdeka No. 1',
        entityCode: 'SPPG-01',
        photoUrl: 'https://example.com/avatar.png',
        isVerified: true,
        updatedAt: DateTime.utc(2026, 12, 11),
      );

      final parsed = ProfileModel.fromJson(model.toJson());
      expect(parsed.id, 'user-123');
      expect(parsed.fullName, 'Dapur Uji Coba');
      expect(parsed.email, 'dapur@sppg.id');
      expect(parsed.role, AppConstants.roleKitchen);
      expect(parsed.phone, '+628111222333');
      expect(parsed.address, 'Jl. Merdeka No. 1');
      expect(parsed.entityCode, 'SPPG-01');
      expect(parsed.photoUrl, 'https://example.com/avatar.png');
    });

    test('updateProfile caches profile and logout clears cache', () async {
      final repository = ProfileRepositoryImpl();
      final initial = await repository.getProfile(
        fallbackRole: AppConstants.roleKitchen,
      );

      final updated = await repository.updateProfile(
        initial.copyWith(fullName: 'Dapur MBG Baru'),
      );
      expect(updated.fullName, 'Dapur MBG Baru');

      final reloaded = await repository.getProfile(
        fallbackRole: AppConstants.roleKitchen,
      );
      expect(reloaded.fullName, 'Dapur MBG Baru');

      await repository.logout();
      final afterLogout = await repository.getProfile(
        fallbackRole: AppConstants.roleKitchen,
      );
      expect(afterLogout.fullName, 'Dapur MBG Purwokerto 01');
    });
  });

  group('ProfileScreen & Dashboard Profile Tabs', () {
    testWidgets('ProfileScreen validates and saves updated profile', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ProfileScreen(role: AppConstants.roleKitchen),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Profil Pengguna'), findsOneWidget);
      expect(find.text('Mitra Dapur MBG'), findsOneWidget);
      expect(find.text('Ubah Kata Sandi'), findsOneWidget);

      // Kosongkan nama dapur untuk memicu validasi
      final nameField = find.widgetWithText(TextFormField, 'Nama Dapur');
      await tester.enterText(nameField, '');
      await tester.ensureVisible(find.text('Simpan Perubahan'));
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pumpAndSettle();
      expect(find.text('Nama dapur wajib diisi'), findsOneWidget);

      // Isi nama baru dan simpan
      await tester.enterText(nameField, 'Dapur MBG Banyumas 02');
      await tester.pumpAndSettle();
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first)).clearSnackBars();
      await tester.pump();
      final saveButton = find.text('Simpan Perubahan');
      await tester.ensureVisible(saveButton);
      await tester.pumpAndSettle();
      await tester.tap(saveButton);
      await tester.pump(); // start async save
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(find.text('Profil berhasil diperbarui'), findsOneWidget);
      expect(find.text('Dapur MBG Banyumas 02'), findsWidgets);
    });

    testWidgets('SupplierDashboardScreen profile tab updates and shows logout dialog', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: SupplierDashboardScreen()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();

      expect(find.text('Supplier Pangan Terverifikasi'), findsOneWidget);
      expect(find.text('Nama Lengkap / Nama Entitas'), findsOneWidget);

      // Uji dialog konfirmasi keluar
      await tester.ensureVisible(find.text('Keluar'));
      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();

      expect(find.text('Keluar dari Akun'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('Keluar dari Akun'), findsNothing);
    });
  });
}
