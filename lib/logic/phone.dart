/// The field worker's phone: its screens, where to tap, and the records that
/// come out of it. Read from `assets/phone/flow.json`. Aisha's dashboard, in
/// `assets/dashboard/`, works the same way, without the records.
library;

import 'dart:convert';

/// One thing the phone sent or saved.
class PhoneRecord {
  const PhoneRecord({
    required this.type,
    this.household,
    this.area,
    this.status,
    this.quantity,
    this.gpsAccuracy,
    this.savedOffline = false,
    this.synced,
  });

  PhoneRecord.fromJson(Map<String, dynamic> json)
    : type = json['type'] as String,
      household = json['household'] as String?,
      area = json['area'] as String?,
      status = json['status'] as String?,
      quantity = json['quantity'] as int?,
      gpsAccuracy = json['gps_accuracy_m'] as int?,
      savedOffline = json['saved_offline'] as bool? ?? false,
      synced = json['ok'] as bool?;

  /// household, member, delivery, closed_household or sync.
  final String type;
  final String? household;
  final String? area;

  /// How a visit ended: delivered, not_delivered, or closed when nobody was
  /// home.
  final String? status;
  final int? quantity;

  /// In metres.
  final int? gpsAccuracy;
  final bool savedOffline;

  /// For a sync: whether it went through.
  final bool? synced;

  /// Whether it says how a visit ended.
  bool get isVisit => type == 'delivery' || type == 'closed_household';
}

/// A place to tap, in the units of [PhoneFlow.width] and height.
class PhoneTap {
  PhoneTap.fromJson(Map<String, dynamic> json)
    : area = json['area'] as String,
      to = json['to'] as String,
      x = (json['x'] as num).toDouble(),
      y = (json['y'] as num).toDouble(),
      w = (json['w'] as num).toDouble(),
      h = (json['h'] as num).toDouble(),
      record = json['record'] == null
          ? null
          : PhoneRecord.fromJson(json['record'] as Map<String, dynamic>);

  final String area;

  /// The step it leads to. On the dashboard, a step that is not there ends
  /// the chapter.
  final String to;
  final double x;
  final double y;
  final double w;
  final double h;
  final PhoneRecord? record;
}

class PhoneStep {
  PhoneStep.fromJson(Map<String, dynamic> json, String folder)
    : image = '$folder/${json['image']}',
      hint = json['hint'] as String,
      taps = [
        for (final tap in json['taps'] as List)
          PhoneTap.fromJson(tap as Map<String, dynamic>),
      ],
      autoMs = json['auto_ms'] as int?,
      isChoice = json['choice'] as bool? ?? false,
      isEnd = json['end'] as bool? ?? false;

  /// The asset's path.
  final String image;
  final String hint;
  final List<PhoneTap> taps;

  /// Moves on by itself after this long.
  final int? autoMs;

  /// The player decides here.
  final bool isChoice;

  /// The phone goes away after this one.
  final bool isEnd;
}

class PhoneChapter {
  PhoneChapter.fromJson(Map<String, dynamic> json)
    : title = json['title'] as String,
      start = json['start'] as String;

  final String title;
  final String start;
}

/// A way past steps that ask for no decision.
class PhoneSkip {
  const PhoneSkip(this.label, this.to, this.records);

  final String label;

  /// The step it leads to.
  final String to;

  /// What the steps passed over would have recorded.
  final List<PhoneRecord> records;
}

class PhoneFlow {
  PhoneFlow.fromJson(Map<String, dynamic> json, String folder)
    : width = ((json['size'] as List)[0] as num).toDouble(),
      height = ((json['size'] as List)[1] as num).toDouble(),
      chapters = (json['chapters'] as Map<String, dynamic>).map(
        (id, c) =>
            MapEntry(id, PhoneChapter.fromJson(c as Map<String, dynamic>)),
      ),
      steps = (json['steps'] as Map<String, dynamic>).map(
        (id, s) =>
            MapEntry(id, PhoneStep.fromJson(s as Map<String, dynamic>, folder)),
      );

  factory PhoneFlow.parse(String source, {String folder = phoneFolder}) =>
      PhoneFlow.fromJson(jsonDecode(source) as Map<String, dynamic>, folder);

  static const phoneFolder = 'assets/phone';
  static const dashboardFolder = 'assets/dashboard';

  /// The whole device, in the units the tap areas use.
  final double width;
  final double height;
  final Map<String, PhoneChapter> chapters;
  final Map<String, PhoneStep> steps;

  /// The record of a visit the phone makes for [household] when the player
  /// records [status].
  PhoneRecord visitRecord(String household, String status) => steps.values
      .expand((step) => step.taps)
      .map((tap) => tap.record)
      .nonNulls
      .firstWhere(
        (r) => r.isVisit && r.household == household && r.status == status,
      );

  /// Registering a new family: from the search that does not find them to the
  /// household with the child in it.
  static const _registerFrom = 'new_nomatch';
  static const registered = 'new_todo';

  /// The steps that registering takes, with the records still to come on each.
  /// Every one of them can be skipped to [registered].
  late final Map<String, List<PhoneRecord>> registration = () {
    final left = <String, List<PhoneRecord>>{};
    if (!steps.containsKey(_registerFrom)) return left;
    for (var id = _registerFrom; id != registered;) {
      final tap = steps[id]!.taps.single;
      left[id] = [];
      if (tap.record case final record?) {
        for (final records in left.values) {
          records.add(record);
        }
      }
      id = tap.to;
    }
    return left;
  }();

  /// The way past the steps from [id] on, or null where it would save less
  /// than two of them. It stops at the next decision and at the result, so
  /// neither is ever missed.
  PhoneSkip? skipFrom(String id) {
    if (registration[id] case final records?) {
      return PhoneSkip('Skip registration', registered, records);
    }
    final records = <PhoneRecord>[];
    var at = id;
    for (var passed = 0; ; passed++) {
      final step = steps[at]!;
      // The end of a sync: what it shows is the point of it.
      if (step.isEnd) return null;
      final recorded = records.any((r) => r.isVisit);
      final last = step.taps.every((tap) => !steps.containsKey(tap.to));
      if (step.isChoice || recorded || last) {
        if (passed < 2) return null;
        final label = step.isChoice
            ? 'Skip to the choice'
            : recorded
            ? 'Skip the form'
            : 'Skip to the result';
        return PhoneSkip(label, at, records);
      }
      // Registering has its own way past, once the search finds nobody.
      if (at != id && registration.containsKey(at)) return null;
      final tap = step.taps.single;
      records.addAll([?tap.record]);
      at = tap.to;
    }
  }

  /// The images of the next [depth] steps from [id], on every branch.
  Set<String> imagesFrom(String id, {int depth = 3}) {
    final step = steps[id];
    if (step == null) return {}; // the way out of the dashboard
    return {
      step.image,
      if (depth > 0)
        for (final tap in step.taps) ...imagesFrom(tap.to, depth: depth - 1),
    };
  }
}
