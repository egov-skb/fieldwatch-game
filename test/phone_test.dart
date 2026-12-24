import 'dart:io';

import 'package:fieldwatch_game/logic/phone.dart';
import 'package:fieldwatch_game/logic/visits.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final flow = PhoneFlow.parse(
    File('${PhoneFlow.phoneFolder}/flow.json').readAsStringSync(),
  );

  /// Every way through a chapter, as the records each one makes.
  List<List<PhoneRecord>> routes(String id, [List<String> been = const []]) {
    final step = flow.steps[id]!;
    expect(been, isNot(contains(id)), reason: 'the phone goes round in $id');
    if (step.isEnd) return [[]];
    expect(step.taps, isNotEmpty, reason: '$id leads nowhere');
    return [
      for (final tap in step.taps)
        for (final rest in routes(tap.to, [...been, id]))
          [?tap.record, ...rest],
    ];
  }

  test('every tap leads to a step, inside the phone', () {
    for (final MapEntry(key: id, value: step) in flow.steps.entries) {
      for (final tap in step.taps) {
        expect(flow.steps, contains(tap.to), reason: id);
        expect(tap.x >= 0 && tap.x + tap.w <= flow.width, isTrue, reason: id);
        expect(tap.y >= 0 && tap.y + tap.h <= flow.height, isTrue, reason: id);
      }
    }
  });

  test('no hint ends with two marks', () {
    for (final step in flow.steps.values) {
      expect(step.hint, isNot(matches(r'[?!,:]\.$')));
    }
  });

  test('every screen is there and has the size the flow says', () {
    for (final step in flow.steps.values) {
      final file = File(step.image);
      expect(file.existsSync(), isTrue, reason: step.image);
      // A PNG's width and height are bytes 16 to 23.
      final b = file.readAsBytesSync();
      int at(int i) => b[i] << 24 | b[i + 1] << 16 | b[i + 2] << 8 | b[i + 3];
      expect(at(16) / at(20), closeTo(flow.width / flow.height, .001));
    }
  });

  test('every chapter ends on every branch', () {
    for (final chapter in flow.chapters.values) {
      expect(routes(chapter.start), isNotEmpty);
    }
  });

  test('every home can be recorded in each way, once', () {
    for (final v in homeVisits) {
      final deliveries = [
        for (final route in routes(v.phoneFrom ?? flow.chapters[v.id]!.start))
          route.where((r) => r.isVisit).single,
      ];
      expect(deliveries.map((r) => r.household).toSet(), {v.household});
      expect(deliveries.map((r) => r.status).toSet(), {
        'delivered',
        'not_delivered',
        if (!v.someoneHome) 'closed',
      });
    }
  });

  test('a shortened start is still in its own chapter', () {
    for (final v in homeVisits) {
      final from = v.phoneFrom;
      if (from == null) continue;
      var id = flow.chapters[v.id]!.start;
      while (id != from) {
        final step = flow.steps[id]!;
        expect(step.taps, hasLength(1), reason: 'a choice would be skipped');
        expect(step.taps.single.record, isNull, reason: 'or a record');
        id = step.taps.single.to;
      }
    }
  });

  test('nothing leaves the phone before the evening', () {
    for (final v in homeVisits) {
      for (final route in routes(flow.chapters[v.id]!.start)) {
        expect(route.every((r) => r.savedOffline), isTrue, reason: v.id);
      }
    }
  });

  test('the hills have a weak position and no sync, the evening has', () {
    for (final route in routes(flow.chapters['hills_home']!.start)) {
      final record = route.singleWhere((r) => r.isVisit);
      expect(record.savedOffline, isTrue);
      expect(record.gpsAccuracy, 28);
    }
    expect(routes(flow.chapters['sync_ok']!.start).single.single.synced, true);
    expect(
      routes(flow.chapters['sync_fail']!.start).single.single.synced,
      false,
    );
  });

  test('skipping the registration leaves the same records as doing it', () {
    const start = 'new_nomatch';
    expect(flow.registration.keys.first, start);
    expect(flow.registration, isNot(contains(PhoneFlow.registered)));
    for (final MapEntry(key: id, value: left) in flow.registration.entries) {
      final done = <String>[];
      for (var at = id; at != PhoneFlow.registered;) {
        final tap = flow.steps[at]!.taps.single;
        done.addAll([?tap.record?.type]);
        at = tap.to;
      }
      expect(left.map((r) => r.type), done, reason: id);
      expect(left.any((r) => r.isVisit), isFalse);
    }
    expect(flow.registration[start]!.map((r) => r.type), [
      'household',
      'member',
    ]);
  });
}
