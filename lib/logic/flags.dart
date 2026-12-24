/// The flags to check: what raised each one, the clues in its scene, and
/// what each answer leads to. Plain data, so the rules can be tested alone.
library;

/// How strongly a rule asks for a look. Never how guilty someone is.
enum Severity { high, medium, low }

/// Where a flag is in FieldWatch's workflow.
enum FlagStatus {
  fresh('Raised'),
  inReview('In review'),
  validated('Validated'),
  action('Action Done'),
  closed('Closed'),
  dismissed('Dismissed'),

  /// Not handled in time: it can be read, and no longer changed.
  reported('Reported');

  const FlagStatus(this.label);

  final String label;

  bool get isDone => this == closed || this == dismissed;
}

enum Decision { followUp, dismiss }

/// One thing said on screen.
class Line {
  const Line(this.speaker, this.text);

  final String speaker;
  final String text;
}

/// Something worth looking at in a scene.
class Clue {
  const Clue({
    required this.x,
    required this.label,
    required this.lines,
    this.ownRecord,
  });

  /// Where it is in the scene, in art pixels from the left.
  final double x;

  /// What the prompt calls it.
  final String label;
  final List<Line> lines;

  /// The home whose record, made by the player, is shown with the last line.
  final String? ownRecord;
}

/// An action to follow up with, or a reason to dismiss.
class Answer {
  const Answer(this.label, this.feedback, {this.fits = false, this.outcome});

  final String label;

  /// What Tick says about it afterwards.
  final String feedback;

  /// Whether the clues support it.
  final bool fits;

  /// What a fitting follow-up changed, for the flag's history.
  final String? outcome;
}

class FlagCase {
  const FlagCase({
    required this.id,
    required this.title,
    required this.place,
    required this.severity,
    required this.scene,
    required this.intro,
    required this.clues,
    required this.finding,
    required this.followUps,
    required this.dismissals,
    this.forMeera = false,
  });

  final String id;

  /// Whether nobody opened it in time, so it was reported to the district
  /// supervisor. Nobody can change it any more: Meera reads it, finds out why
  /// and acts on the cause.
  final bool forMeera;
  final String title;
  final String place;
  final Severity severity;

  /// The environment image's name.
  final String scene;
  final String intro;

  final List<Clue> clues;

  /// What the clues say together, for the flag's history.
  final String finding;
  final List<Answer> followUps;
  final List<Answer> dismissals;

  /// The decision the clues support: the side its fitting answer is on.
  Decision get fittingDecision =>
      followUps.any((a) => a.fits) ? Decision.followUp : Decision.dismiss;

  List<Answer> answersFor(Decision decision) =>
      decision == Decision.followUp ? followUps : dismissals;
}

const flagCases = <FlagCase>[
  FlagCase(
    id: 'market',
    title: '24 deliveries in 10 minutes',
    place: 'Ward 2 Market',
    severity: Severity.high,
    scene: 'market',
    intro:
        'That is fast! Fast is worth checking, but it is not proof of anything. '
        'Walk around and look at the clues.',
    clues: [
      Clue(
        x: 100,
        label: 'Talk to the field worker',
        lines: [
          Line(
            'Field worker',
            'My phone battery died at 9. I wrote each visit on paper, then '
                'typed them all in here at noon.',
          ),
        ],
      ),
      Clue(
        x: 178,
        label: 'Read the paper sheet',
        lines: [
          Line(
            'Aisha',
            '24 homes, each with its own time, from 9:05 to 11:50. The families '
                'I asked remember the visits.',
          ),
        ],
      ),
      Clue(
        x: 262,
        label: 'Look at the charging stall',
        lines: [
          Line(
            'Aisha',
            'Phones charge at this stall. That is why all 24 records carry the '
                'same place: they were typed in here.',
          ),
        ],
      ),
    ],
    finding: '24 visits made all morning, typed in together at noon.',
    followUps: [
      Answer(
        'Repeat all 24 visits',
        'The sheet and the families already confirm the visits. Repeating them '
            'would use up a whole day.',
      ),
      Answer(
        'Ask why the work was rushed',
        'The visits took all morning. Only the typing was fast.',
      ),
      Answer(
        'Move the worker to another ward',
        'A flag asks for a look. It is never a verdict on a person.',
      ),
    ],
    dismissals: [
      Answer(
        'Poor GPS signal',
        'The place was right: the records really were typed in at the market.',
      ),
      Answer(
        'Records entered together later',
        'The visits took all morning. Only the typing took ten minutes.',
        fits: true,
      ),
      Answer(
        'Approved extra hours',
        'The visits were in normal hours. The typing is what looked fast.',
      ),
    ],
  ),
  FlagCase(
    id: 'hills',
    title: 'Records missing for 2 days',
    place: 'Ward 4 Hills',
    severity: Severity.medium,
    scene: 'hills_no_signal',
    intro:
        "Ravi's team sent these records two days after the visits. The same "
        'evening is normal, but more than a day is worth checking.',
    clues: [
      Clue(
        x: 150,
        label: 'Talk to Ravi',
        lines: [
          Line(
            'Ravi',
            'We slept up here for two nights, to reach the far homes. We sent '
                'everything as soon as we were back in town.',
          ),
        ],
      ),
      Clue(
        x: 272,
        label: 'Look at the mast',
        lines: [
          Line(
            'Aisha',
            'No signal at all. The notice says the mast has been down since '
                'Monday.',
          ),
        ],
      ),
      Clue(
        x: 456,
        label: 'Talk to the field worker',
        lines: [
          Line(
            'Field worker',
            'I was here too, but I went home the same day. So my record is '
                'not late. Look, the phone kept its time.',
          ),
        ],
        ownRecord: 'hills_home',
      ),
    ],
    finding: 'Two nights in the hills with no network.',
    followUps: [
      Answer(
        'Ask for the visits to be redone',
        'Each visit was saved at the door with its time. They were done well.',
      ),
      Answer(
        'Remind the team to sync daily',
        'They could not. There is no signal to sync with up here.',
      ),
      Answer(
        'Pause work in the hills',
        'Families here need the campaign too, signal or not.',
      ),
    ],
    dismissals: [
      Answer(
        'No network in the area',
        'The records were saved on time. They only travelled late.',
        fits: true,
      ),
      Answer(
        'Records entered together later',
        'Each one was saved at the door. It was the sending that came late.',
      ),
      Answer(
        'The phone was broken',
        'The phone worked well: it kept every visit safe without a signal.',
      ),
    ],
  ),
  FlagCase(
    id: 'stock',
    title: 'More given than received',
    place: 'Ward 5 Station',
    severity: Severity.low,
    scene: 'supply_store',
    intro:
        "Ravi's team received 100 packs and gave out 110. Gaps like this have "
        'many causes. What can we find in the store?',
    clues: [
      Clue(
        x: 64,
        label: 'Count the shelf',
        lines: [
          Line(
            'Aisha',
            'Every box is sealed and labelled. Nothing is damaged, and the '
                'count here is right.',
          ),
        ],
      ),
      Clue(
        x: 172,
        label: 'Read the stock board',
        lines: [
          Line(
            'Aisha',
            'Issued 100, given 110, none back. So 10 packs came from '
                'somewhere, with no record.',
          ),
        ],
      ),
      Clue(
        x: 232,
        label: 'Talk to Ravi',
        lines: [
          Line(
            'Ravi',
            'My team ran out on Tuesday, and another team lent us 10 packs. '
                'We were so busy that nobody wrote it down.',
          ),
        ],
      ),
    ],
    finding: 'Another team lent 10 packs, and nobody recorded it.',
    followUps: [
      Answer(
        'Order 10 more packs',
        'Nothing is missing. More stock would leave the gap in the records.',
      ),
      Answer(
        'Count the whole store again',
        'The shelf count was already right. The loan is what is missing.',
      ),
      Answer(
        'Record the loan for both teams',
        'Both teams wrote the loan down, and the numbers match again.',
        fits: true,
        outcome: 'The loan is recorded, and both counts match.',
      ),
    ],
    dismissals: [
      Answer(
        'Counting mistake',
        'The count was right. Dismissing it would leave the loan unrecorded.',
      ),
      Answer(
        'Stock not accepted in the app yet',
        'All 100 were accepted. Ravi knew where the other 10 came from.',
      ),
      Answer(
        'Small gap, no reason needed',
        'A reason always helps the next person. Here, the loan still needs '
            'a record.',
      ),
    ],
  ),
  FlagCase(
    id: 'night',
    forMeera: true,
    title: '6 deliveries after 22:00',
    place: 'Ward 1 North',
    severity: Severity.high,
    scene: 'village_night',
    intro:
        'These visits were between 22:05 and 23:10. Late visits can be '
        'planned, or someone may need support. Let us ask.',
    clues: [
      Clue(
        x: 178,
        label: 'Talk to the field worker',
        lines: [
          Line(
            'Field worker',
            'Families here farm until dark and eat late, so I come after '
                'that. The walk home alone is long, though.',
          ),
        ],
      ),
      Clue(
        x: 378,
        label: 'Talk to the villager',
        lines: [
          Line(
            'Villager',
            'I asked for an evening visit. In the daytime there is nobody at '
                'home.',
          ),
        ],
      ),
      Clue(
        x: 466,
        label: 'Read the plan by the pump',
        lines: [
          Line(
            'Meera',
            'Our plan ends the working day at 17:00. The last record is '
                'from 23:10.',
          ),
        ],
      ),
    ],
    finding: 'The plan ends before these families are home.',
    followUps: [
      Answer(
        'Agree safe evening hours',
        'Now the extra hours are approved and in the plan, and nobody walks '
            'home alone.',
        fits: true,
        outcome: 'Approved extra hours until 21:00, always in pairs.',
      ),
      Answer(
        'Stop all evening visits',
        'Then these families would be missed. They are only home after dark.',
      ),
      Answer(
        'Give the worker a warning',
        'The worker was helping families. A flag asks for a look, not a penalty.',
      ),
    ],
    dismissals: [],
  ),
];
