/// The field worker's morning round: three homes, each recorded on the phone.
library;

import 'flags.dart';

class HomeVisit {
  const HomeVisit({
    required this.id,
    required this.household,
    required this.x,
    required this.someoneHome,
    required this.lines,
    required this.savedAt,
    required this.delivered,
    required this.whenFits,
    required this.whenNot,
    this.phoneFrom,
    this.inHills = false,
  });

  /// The phone chapter that records it.
  final String id;

  /// The family, as the phone's records name it.
  final String household;

  /// The chapter's step to start from, when not its first: the menus before
  /// it are left out to keep the game near five minutes.
  final String? phoneFrom;

  /// The door's place in the scene, in art pixels from the left.
  final double x;
  final bool inHills;
  final bool someoneHome;
  final List<Line> lines;

  /// The time on the phone's clock.
  final String savedAt;

  /// What really happened: whether a pack was given.
  final bool delivered;

  /// The status a record of what really happened has.
  String get rightStatus => delivered ? 'delivered' : 'closed';

  /// Tick's words when the record matches the visit, and when it does not.
  final String whenFits;
  final String whenNot;
}

const homeVisits = <HomeVisit>[
  HomeVisit(
    id: 'new_home',
    household: 'mira',
    phoneFrom: 'new_search',
    x: 73,
    someoneHome: true,
    lines: [
      Line(
        'Field worker',
        'One pack for Tara. This family is new, so I register them on my '
            'phone first.',
      ),
    ],
    savedAt: '9:12',
    delivered: true,
    whenFits: 'One child, one pack. The record matches the visit.',
    whenNot:
        'Tara was at home and got a pack. Now someone will come back for '
        'nothing.',
  ),
  HomeVisit(
    id: 'known_home',
    household: 'kofi',
    x: 274,
    someoneHome: false,
    lines: [
      Line(
        'Field worker',
        'Hello? ... Nobody is home. I will record that on my phone.',
      ),
    ],
    savedAt: '9:34',
    delivered: false,
    whenFits:
        'A closed household. Now the team knows to come back, and no child is '
        'missed.',
    whenNot:
        'Nobody was home at all. A closed household says exactly that, and '
        'keeps the family on the list for another visit.',
  ),
  HomeVisit(
    id: 'hills_home',
    household: 'leela',
    phoneFrom: 'hills_search',
    x: 103,
    inHills: true,
    someoneHome: true,
    lines: [
      Line('Villager', 'Welcome! One child here. Thank you for coming.'),
      Line(
        'Field worker',
        'One pack given. Still no signal, like in most of the area.',
      ),
    ],
    savedAt: '10:05',
    delivered: true,
    whenFits:
        'Saved at the door, with its own time. It can be sent later and still '
        'be a good record!',
    whenNot:
        'The child got a pack, so the record should say so. The phone can '
        'save it without a signal.',
  ),
];
