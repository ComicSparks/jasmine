import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jasmine/configs/reader_image_gap.dart';
import 'package:zoomable_positioned_list/zoomable_positioned_list.dart';

const _count = 20;
const _gap = 24.0;
const _extent = 200.0;

Widget _reader(ItemScrollController controller, Axis axis, bool reverse) {
  final vertical = axis == Axis.vertical;
  return MaterialApp(
    home: ZoomablePositionedList.separated(
      enableZoom: false,
      itemScrollController: controller,
      scrollDirection: axis,
      reverse: reverse,
      padding: EdgeInsets.zero,
      itemCount: _count + 1,
      itemBuilder: (context, index) => SizedBox(
        key: ValueKey('image-$index'),
        width: vertical ? null : _extent,
        height: vertical ? _extent : null,
      ),
      separatorBuilder: (context, index) => readerImageGapSeparator(
        index: index,
        imageCount: _count,
        gap: _gap,
        verticalReader: vertical,
      ),
    ),
  );
}

Rect _rect(WidgetTester tester, int index) =>
    tester.getRect(find.byKey(ValueKey('image-$index')));

void main() {
  for (final (axis, reverse) in [
    (Axis.vertical, false),
    (Axis.horizontal, false),
    (Axis.horizontal, true),
  ]) {
    testWidgets('gap and alignment for $axis reverse=$reverse',
        (tester) async {
      final controller = ItemScrollController();
      await tester.pumpWidget(_reader(controller, axis, reverse));
      await tester.pumpAndSettle();

      double between(int a, int b) {
        final first = _rect(tester, a);
        final second = _rect(tester, b);
        if (axis == Axis.vertical) return second.top - first.bottom;
        return reverse ? first.left - second.right : second.left - first.right;
      }

      expect(between(0, 1), _gap);

      controller.jumpTo(index: 10);
      await tester.pumpAndSettle();

      final viewport = tester.getRect(find.byType(ZoomablePositionedList));
      final target = _rect(tester, 10);
      if (axis == Axis.vertical) {
        expect(target.top, viewport.top);
      } else if (reverse) {
        expect(target.right, viewport.right);
      } else {
        expect(target.left, viewport.left);
      }
      expect(between(10, 11), _gap);
      expect(between(11, 12), _gap);

      controller.jumpTo(index: _count - 1);
      await tester.pumpAndSettle();
      expect(between(_count - 1, _count), 0);
    });
  }
}
