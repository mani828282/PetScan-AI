import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petscan/main.dart';

void main() {
  testWidgets('PetScan app smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const PetScanApp());
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
