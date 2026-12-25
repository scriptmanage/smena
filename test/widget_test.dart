import 'package:flutter_test/flutter_test.dart';
import 'package:smena/l10n/smena_l10n.dart';
import 'package:smena/main.dart';
import 'package:smena/state/smena_store.dart';

void main() {
  testWidgets('SmenaApp boots into calendar shell with Russian tabs', (tester) async {
    await initSmenaDateFormatting();
    final store = SmenaStore.inMemory(seedDemo: true);
    await tester.pumpWidget(SmenaApp(store: store));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Отчеты'), findsOneWidget);
    expect(find.text('Поделиться'), findsOneWidget);
    expect(find.text('Смены'), findsOneWidget);
    expect(find.text('Еще'), findsOneWidget);
  });
}
