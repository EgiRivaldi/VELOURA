import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/core/widgets/floating_dock.dart';

const _items = [
  DockItem(icon: Icons.home_outlined, activeIcon: Icons.home, label: 'Beranda'),
  DockItem(
    icon: Icons.category_outlined,
    activeIcon: Icons.category,
    label: 'Kategori',
  ),
  DockItem(
    icon: Icons.notifications_outlined,
    activeIcon: Icons.notifications,
    label: 'Notifikasi',
    badgeCount: 3,
  ),
];

Widget _host({required int index, required ValueChanged<int> onSelected}) {
  return MaterialApp(
    home: Scaffold(
      bottomNavigationBar: FloatingDock(
        items: _items,
        currentIndex: index,
        onSelected: onSelected,
      ),
    ),
  );
}

void main() {
  testWidgets('dock shows filled icon only for the active tab', (tester) async {
    await tester.pumpWidget(_host(index: 1, onSelected: (_) {}));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.category), findsOneWidget);
    expect(find.byIcon(Icons.category_outlined), findsNothing);
    expect(find.byIcon(Icons.home_outlined), findsOneWidget);
    expect(find.byIcon(Icons.home), findsNothing);
  });

  testWidgets('only the active tab shows its name under the icon', (
    tester,
  ) async {
    await tester.pumpWidget(_host(index: 1, onSelected: (_) {}));
    await tester.pumpAndSettle();

    double opacityOf(String label) => tester
        .widget<AnimatedOpacity>(
          find.ancestor(
            of: find.text(label),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .opacity;

    expect(opacityOf('Kategori'), 1);
    expect(opacityOf('Beranda'), 0);
    expect(opacityOf('Notifikasi'), 0);
  });

  testWidgets('tapping a dock item reports its index', (tester) async {
    var selected = -1;
    await tester.pumpWidget(_host(index: 0, onSelected: (i) => selected = i));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Kategori'));
    await tester.pumpAndSettle();

    expect(selected, 1);
  });

  testWidgets('each item exposes a semantic label and unread count', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(index: 0, onSelected: (_) {}));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Beranda'), findsOneWidget);
    expect(find.bySemanticsLabel('Notifikasi, 3 belum dibaca'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('keyboard focus and Enter activate an item', (tester) async {
    var selected = -1;
    await tester.pumpWidget(_host(index: 0, onSelected: (i) => selected = i));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(selected, 1);
  });

  testWidgets('dock fits a 320px wide phone without overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_host(index: 0, onSelected: (_) {}));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
