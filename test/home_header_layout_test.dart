import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jasmine/screens/components/floating_tab_bar.dart';

void main() {
  testWidgets('floating tab shell keeps page content visible', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => floatingTabShell(
            context: context,
            body: const ColoredBox(
              color: Colors.red,
              child: SizedBox.expand(child: Text('BODY')),
            ),
            index: 0,
            onChanged: (_) {},
            items: const [
              FloatingTabItem(
                label: '浏览',
                icon: Icon(Icons.menu_book_outlined),
                activeIcon: Icon(Icons.menu_book),
              ),
              FloatingTabItem(
                label: '书架',
                icon: Icon(Icons.image_outlined),
                activeIcon: Icon(Icons.image),
              ),
            ],
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('BODY'), findsOneWidget);
    expect(tester.getSize(find.text('BODY')).height, greaterThan(0));
    expect(tester.getTopLeft(find.text('BODY')).dy, lessThan(80));
    expect(tester.getTopLeft(find.text('浏览')).dy, greaterThan(400));
    final bodyBottom = tester
        .getBottomLeft(find.byWidgetPredicate(
          (widget) => widget is ColoredBox && widget.color == Colors.red,
        ))
        .dy;
    final barTop = tester.getTopLeft(find.text('浏览')).dy;
    expect(bodyBottom, greaterThan(barTop));
  });
}
