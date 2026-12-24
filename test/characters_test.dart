import 'package:fieldwatch_game/ui/widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final still in [false, true]) {
    testWidgets('the mouse ${still ? 'moves nothing when still' : 'lifts'}', (
      tester,
    ) async {
      final heard = <bool>[];
      const key = Key('card');
      await tester.pumpWidget(
        Center(
          child: HoverLift(
            still: still,
            onHover: heard.add,
            child: const SizedBox(key: key, width: 50, height: 50),
          ),
        ),
      );
      final top = tester.getTopLeft(find.byKey(key)).dy;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      // The bottom edge, which the lifted card no longer covers.
      await mouse.moveTo(
        tester.getBottomLeft(find.byKey(key)) + const Offset(9, -1),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(key)).dy, top - (still ? 0 : 4));
      expect(heard, [true]);
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(key)).dy, top);
      expect(heard, [true, false]);
    });
  }
}
