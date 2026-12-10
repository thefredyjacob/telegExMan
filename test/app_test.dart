import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teleg_ex_man/app.dart';

void main() {
  testWidgets('primary navigation opens all three destinations', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: TelegExManApp()));

    expect(find.text('Your ledger will appear here.'), findsOneWidget);

    await tester.tap(find.text('Transactions'));
    await tester.pumpAndSettle();
    expect(find.text('No transactions yet.'), findsOneWidget);

    await tester.tap(find.text('Accounts'));
    await tester.pumpAndSettle();
    expect(find.text('Your accounts will appear here.'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Connect Telegram'));
    await tester.pumpAndSettle();
    expect(find.text('Telegram account'), findsOneWidget);
  });
}
