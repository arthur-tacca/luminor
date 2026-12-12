import 'package:flutter_test/flutter_test.dart';

import 'package:luminor/main.dart';

void main() {
  testWidgets('shows the placeholder title', (tester) async {
    await tester.pumpWidget(const LuminorApp());

    expect(find.text('Luminor'), findsOneWidget);
  });
}
