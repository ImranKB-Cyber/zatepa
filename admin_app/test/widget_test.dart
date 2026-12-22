import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zatepa_admin/screens/orders_screen.dart';
import 'package:zatepa_admin/screens/products_screen.dart';

void main() {
  testWidgets('tapping a product opens its overview', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: ProductsScreen()),
    );

    await tester.tap(find.text('Basmat Rice (CTS)').first);
    await tester.pumpAndSettle();

    expect(find.text('Product overview'), findsOneWidget);
    expect(
      find.text(
        'Premium basmati rice, suitable for everyday meals and catering.',
      ),
      findsOneWidget,
    );
    expect(find.text('TZS 85,000'), findsOneWidget);
  });

  testWidgets('orders can be created, viewed, and edited', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: OrdersScreen()),
    );

    await tester.tap(find.text('Create order'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Ada Mushi');
    await tester.enterText(find.byType(TextFormField).at(1), '+255 700 000 001');
    await tester.enterText(find.byType(TextFormField).at(2), 'Ilala');
    await tester.ensureVisible(
      find.byTooltip('Add one Basmat Rice (CTS)'),
    );
    await tester.tap(find.byTooltip('Add one Basmat Rice (CTS)'));
    await tester.tap(find.text('Save order'));
    await tester.pumpAndSettle();

    expect(find.text('ORD-103 • Ada Mushi'), findsOneWidget);

    await tester.tap(find.text('ORD-103 • Ada Mushi'));
    await tester.pumpAndSettle();
    expect(find.text('Items'), findsOneWidget);
    expect(find.text('1 × Basmat Rice (CTS)'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit order'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Ada Updated');
    await tester.tap(find.text('Save order'));
    await tester.pumpAndSettle();

    expect(find.text('Ada Updated'), findsOneWidget);
  });
}
