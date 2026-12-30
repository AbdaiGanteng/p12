import 'package:flutter_test/flutter_test.dart';

import 'package:dokumentasi_lapangan/main.dart';

void main() {
  testWidgets('DokumentasiLapanganApp renders Katalog Dokumentasi title', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const DokumentasiLapanganApp());

    expect(find.text('Katalog Dokumentasi'), findsOneWidget);
  });
}
