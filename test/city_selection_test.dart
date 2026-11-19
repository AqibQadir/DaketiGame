import 'package:daketi_phase1_modular/core/routes/app_router.dart';
import 'package:daketi_phase1_modular/core/routes/app_routes.dart';
import 'package:daketi_phase1_modular/features/tables/domain/table_room.dart';
import 'package:daketi_phase1_modular/features/tables/presentation/screens/tables_screen.dart';
import 'package:daketi_phase1_modular/features/tables/presentation/widgets/city_table_cards.dart';
import 'package:daketi_phase1_modular/features/tables/presentation/widgets/table_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
      'full width city carousel grows the focused card and retains navigation',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(844, 390));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const ProviderScope(
        child: MaterialApp(
            onGenerateRoute: AppRouter.onGenerateRoute, home: TablesScreen())));
    await tester.pumpAndSettle();
    final pages = find.byKey(const ValueKey('city-pages'));
    expect(tester.getSize(pages).width, 633);
    double scale(int index) => tester
        .widget<Transform>(find.byKey(ValueKey('Cities-scale-$index')))
        .transform
        .storage[0];
    expect(tester.widget<PageView>(pages).controller!.viewportFraction, 1 / 3);
    expect(find.text('MULTIPLAYER'), findsOneWidget);
    expect(scale(1), 1);
    expect(scale(0), lessThan(1));
    expect(scale(2), lessThan(1));
    final viewport = tester.getRect(pages);
    final visible =
        tester.widgetList<TableCard>(find.byType(TableCard)).where((card) {
      final rect = tester.getRect(find.byWidget(card));
      return rect.left >= viewport.left && rect.right <= viewport.right;
    }).toList();
    expect(visible.map((card) => card.title).toList(),
        ['LAHORE', 'KARACHI', 'ISLAMABAD']);
    final controller = tester.widget<PageView>(pages).controller!;
    controller.jumpToPage(1);
    await tester.pumpAndSettle();
    expect(scale(2), 1);
    expect(scale(1), lessThan(1));
    controller.jumpToPage(TableRoom.values.length - 3);
    await tester.pumpAndSettle();
    final city = TableRoom.values.last;
    await tester.tap(
        find.byWidgetPredicate((w) => w is TableCard && w.title == city.title));
    await tester.pumpAndSettle();
    expect(find.byType(CityTableCards), findsNothing);
    expect(
        ModalRoute.of(tester.element(find.byType(TableCard).first))!
            .settings
            .name,
        AppRoutes.tableRoom);
    expect(
        tester
            .widgetList<TableCard>(find.byType(TableCard))
            .where((card) => !card.locked)
            .map((card) => card.title)
            .toList(),
        containsAll(['ADDA', 'MEHFIL', 'NAWABI', 'BAAZI']));
    await tester.tap(find.byTooltip('Play for coins'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widgetList<TableCard>(find.byType(TableCard))
            .where((card) => !card.locked)
            .single
            .title,
        'ADDA');
    final tiers =
        tester.widget<PageView>(find.byKey(const ValueKey('table-tier-pages')));
    tiers.controller!.jumpToPage(1);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.lock), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Close tables'));
    await tester.pumpAndSettle();
    expect(find.text('8 / 8'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
