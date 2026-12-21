import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:posmbg_mobile/app/app.dart';
import 'package:posmbg_mobile/features/kitchen/presentation/screens/kitchen_dashboard_screen.dart';

void main() {
  testWidgets('SPPGApp initial smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const SppgApp());
    await tester.pumpAndSettle();

    // Verifikasi branding SPPGIndonesia dan navigasi onboarding tampil
    expect(find.text('SPPGIndonesia'), findsWidgets);
    expect(find.text('Lewati'), findsOneWidget);
    expect(find.text('Lanjut'), findsOneWidget);

    // Tap tombol Lewati untuk langsung ke form login (slide ke-3)
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();

    // Verifikasi form login dan tombol daftar tampil di slide ke-3
    expect(find.text('Masuk ke Akun Anda'), findsOneWidget);
    expect(find.text('Daftar Sekarang'), findsOneWidget);
  });

  testWidgets('Kitchen dashboard has home, receipt history, and profile tabs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: KitchenDashboardScreen()));
    await tester.pumpAndSettle();

    final bottomNavigationBar = tester.widget<BottomNavigationBar>(
      find.byType(BottomNavigationBar),
    );
    expect(bottomNavigationBar.items.length, 3);
    expect(bottomNavigationBar.items.map((item) => item.label), [
      'Beranda',
      'Riwayat',
      'Profil',
    ]);

    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat Penerimaan'), findsWidgets);

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Mitra Dapur MBG'), findsWidgets);
    expect(find.text('Nama Dapur'), findsOneWidget);
    expect(find.text('Simpan Perubahan'), findsOneWidget);
  });
}
