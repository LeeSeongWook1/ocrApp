import 'package:flutter_test/flutter_test.dart';
import 'package:receipt_flow/main.dart';

void main() {
  testWidgets('shows the ReceiptFlow home actions', (tester) async {
    await tester.pumpWidget(const ReceiptFlowApp());
    await tester.pumpAndSettle();

    expect(find.text('ReceiptFlow'), findsOneWidget);
    expect(find.text('영수증 인식'), findsOneWidget);
    expect(find.text('영수증 내역'), findsOneWidget);
  });
}
