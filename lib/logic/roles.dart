/// The five people you play, in the full story's order, and the one-choice parts: the
/// villager's answer at the door and the campaign manager's two decisions.
library;

import 'flags.dart';

enum Role {
  villager(
    'Villager',
    'caregiver',
    'You live here with your daughter Tara. The health campaign comes today. '
        'Go home and answer the door.',
    who: 'Villager',
    job: 'Answers the door',
    outro: 'Every record starts with an answer at the door.',
  ),
  worker(
    'Field worker',
    'worker',
    'Visit three homes and record what really happened. Most of the area has '
        'no internet, so your phone keeps every record until the evening.',
    who: 'Field worker',
    job: 'Visits three homes',
    outro:
        'Your records reached FieldWatch this evening. Now it can check '
        'them.',
  ),
  aisha(
    'Aisha, field supervisor',
    'aisha',
    'FieldWatch raised flags on some records. A flag means "worth checking", '
        'not "wrong". Look at the clues, then decide.',
    who: 'Aisha',
    job: 'Field supervisor',
    outro:
        'Every flag on your dashboard has an answer. One more, in another ward, '
        'waited too long and was reported to Meera.',
  ),
  meera(
    'Meera, district supervisor',
    'meera',
    'Nobody opened one flag in time, so FieldWatch reported it to you. It can '
        'no longer be changed, but you can still find out why.',
    who: 'Meera',
    job: 'District supervisor',
    outro:
        'A reported flag stays as it is, but its cause can still be fixed. '
        'Samuel sees the week next.',
  ),
  samuel(
    'Samuel, campaign manager',
    'samuel',
    'Every flag has been looked into. Look at the whole week, and make the '
        'next campaign better.',
    who: 'Samuel',
    job: 'Campaign manager',
    outro: 'The next campaign starts with what this one taught.',
  );

  const Role(
    this.title,
    this.sheet,
    this.goal, {
    required this.who,
    required this.job,
    required this.outro,
  });

  final String title;

  /// Their character sheet's name.
  final String sheet;
  final String goal;

  /// The two lines on their card where the player picks a character.
  final String who;
  final String job;

  /// What their part leads to, said when it was played on its own.
  final String outro;
}

/// A part that is one question.
class Question {
  const Question(this.text, this.answers);

  final String text;
  final List<Answer> answers;
}

const doorQuestion = Question('What do you answer?', [
  Answer(
    'None. She is asleep, so skip her',
    'Sleeping children count too! If Tara is left out, she gets no pack.',
  ),
  Answer(
    'One. Tara is 3, and asleep',
    'Now the campaign knows about Tara, and she gets her pack.',
    fits: true,
  ),
  Answer(
    'Just write any number',
    'A guess could leave Tara out. Your answer is where good records start.',
  ),
]);

const weekLines = [
  Line(
    'Samuel',
    'A dead battery, a loan with no record, a plan that ended too early, and '
        'a mast that was down. Nobody did anything wrong.',
  ),
];

const planQuestion = Question('What will you improve?', [
  Answer(
    'Rank workers by their flags',
    'Flags are about records, not people. Ranking would make teams hide '
        'problems.',
  ),
  Answer(
    'Switch the rules off next time',
    'Then the loan and the long walk home would have gone unseen.',
  ),
  Answer(
    'Give teams chargers and loan forms',
    'You fixed the causes, so the next campaign is easier for everyone.',
    fits: true,
  ),
]);

/// Meera's, once she has looked. The flag itself stays as it is.
const districtQuestion = 'What do you do about the cause?';

/// Before the rule question: what the week's answers say about one rule.
const ruleLines = [
  Line(
    'Tick',
    'One more thing. "Fast visits" was dismissed 5 times this campaign: 21 to '
        '24 visits, typed in later from paper.',
  ),
];

/// FieldWatch only offers a limit that keeps every confirmed flag, and a
/// person decides.
const ruleQuestion = Question(
  'The limit is 20 visits in 10 minutes. FieldWatch suggests 24. You:',
  [
    Answer(
      'Raise it to 40, to be sure',
      'Too high! Some flags that needed help were under 40. They would go '
          'unseen.',
    ),
    Answer(
      'Accept 24 for the next campaign',
      'Five false alarms fewer, and every flag that needed help still shows. '
          'Your answers made the rule better.',
      fits: true,
    ),
    Answer(
      'Keep 20',
      'You may! But the same false alarms would come back, and take time from '
          'families who need help.',
    ),
  ],
);
