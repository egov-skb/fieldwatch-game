# FieldWatch: the game

A small pixel art game about checking before judging. You play five people in
turn: a villager, the field worker, Aisha the field supervisor, Meera the
district supervisor and Samuel the campaign manager. FieldWatch raises flags,
and you find out why. A flag means "worth checking"; it never accuses anyone.

After Start you choose: the full story, which plays all five in order, or one
person, which plays only their part and then lets you choose another.

The field worker records each visit on a phone whose screens follow the real
HCM field worker app. Most of the area has no internet, so the phone keeps every
record until the one sync in the evening. FieldWatch checks them after that, and
the flags use the engine's own limits (see [STORY_CHECK.md](STORY_CHECK.md)).

Made with the [Just Game Engine](https://engine.justunknown.com/) 2.2 and
created with `just_core_cli`. All people and data are made up.

## Run it

From this folder, in Chrome:

```bash
just game run -d chrome
```

`just` uses the Flutter this game pins (3.47.9, in `~/.just/flutter`), not the
one on your `PATH`. If the shell can't find it, use `~/.pub-cache/bin/just`.

A release build starts faster and needs no internet once built. It runs as
WebAssembly, and as JavaScript in a browser without support for it:

```bash
just flutter build web --wasm --release --no-web-resources-cdn
```

```bash
python3 -m http.server 8123 --bind 127.0.0.1 --directory build/web
```

Then open http://127.0.0.1:8123. Opening `index.html` as a file won't work.
After a new build, reload with Ctrl+Shift+R.

Every push to `main` is tested, built and published to GitHub Pages by
`.github/workflows/pages.yml`: https://egov-skb.github.io/fieldwatch-game/

`web/flutter_bootstrap.js` keeps the WebAssembly renderer on one thread. With
several, the scene effects sometimes crashed it at the start and the page
stayed blank.

## Controls

| To | Keys | Mouse or touch |
|---|---|---|
| Walk | Left and right arrows, or A and D | Tap a place |
| Use a place, knock, talk | E, Enter or Space | Tap the place, or the button |
| Go on | Enter, Space or E | Tap anywhere |
| Pick a character | 1 to 5, or 6 for the full story; arrows with Enter; Esc for the title | Tap a card or button |
| Choose | The number shown, or up and down with Enter | Tap the choice |
| Use the phone | Enter for the marked box; 1 or 2 where you decide | Tap the marked box |
| Skip a walk, form-filling, or a person in the full story | S | Tap the Skip button |
| Leave for the characters | C, then C again | Tap Characters, twice |
| Decide on a flag | F | Tap Decide |
| Keep looking | Esc | Tap Keep looking |
| Music on or off | N | Tap the note |
| All sound on or off, music too | M | Tap the speaker |
| Effects on or off | G | Tap the sparkles |

The music starts with the first click or key: browsers allow no sound before.

On a phone, hold it sideways: the text is small in portrait.

## Scoring

25 points: 1 for the villager's answer, 3 for the field worker's records, 2
for Samuel's two decisions, 5 for each of Aisha's three flags (one a clue, one
for the right decision, one for the fitting reason or action), and 4 for
Meera's: a reported flag can only be read, so there is no decision on it. A lucky guess
earns 2 of the 5, so looking pays more than guessing.

Skips never cost points and never pass over a choice, a clue or a result. A
person skipped in the full story is not scored: their work is filled in, done
well, and the most there is to get goes down with them.

A part played alone counts only its own points: villager 1, field worker 3,
Aisha 15, Meera 4, Samuel 2. What the people before them would have done is
ready-made and done well (`GameSession.startingAt`): Aisha starts with the
field worker's three records, Meera with Aisha's flags settled, and Samuel
with every flag looked into. That earns nothing.

## Change it

| Path | What |
|---|---|
| `lib/logic/flags.dart`, `visits.dart` | The flags, clues, answers and homes: edit the words here |
| `lib/logic/phone.dart`, `assets/phone/` | The phone's steps, tap areas and records (`flow.json`) and its screens |
| `lib/ui/dashboard_overlay.dart`, `assets/dashboard/` | Aisha's, Meera's and Samuel's dashboards: the real FieldWatch screens with this game's flags, read like the phone's |
| `lib/logic/roles.dart` | The five roles and their cards, the villager's question and Samuel's two |
| `lib/logic/session.dart` | Workflow, scoring and each part's starting state, with no Flutter in it |
| `lib/game/story.dart` | The game from start to end, in order |
| `lib/game/stage.dart`, `stage_systems.dart` | Scenes, people and walking, on the engine |
| `lib/fx/moods.dart` | Each scene's light, colours, glowing windows and what floats in the air |
| `lib/fx/` | The effects themselves: sky, shadows, particles, rewards and the scene change. The game plays the same without them, and a device that asks for less motion gets only the light and colour |
| `assets/fx/look.material2d.json` | The screen's look: bloom, colour and darker edges |
| `lib/game/music.dart`, `assets/music/` | Which track each scene has, its volume and the fades between them |
| `lib/ui/` | What is drawn over the scene; `phone_overlay.dart` is the phone |
| `tool/make_tick.py`, `lib/ui/tick_portrait.dart` | Draws Tick, the mascot, in eight moods; its moving portrait in conversations. The rest of the cast comes from the art folder |
| `tool/detail_scenes.py` | The detail this game adds to the art folder's scenes |
| `tool/phone_screens.py` | Draws the phone's screens for this game's day, with the art folder's parts and Google Chrome |
| `tool/dashboard_screens.py`, `tool/dashboard_flows.mjs` | Plays Aisha's flags in a private copy of the real FieldWatch dashboard and keeps the screens. Run `prepare_assets.py dashboard` after changing a flag's texts in `lib/logic/flags.dart`; needs `fieldwatch-ui` with its `node_modules`, Node 22 and Google Chrome |
| `tool/prepare_assets.py` | Copies the art from `../fieldwatch-pixel-art` and makes the phone, dashboard, sounds and heading font. Name steps to run only those, such as `phone` |
| `tool/make_music.py` | Composes the four music tracks, note by note, with no samples. Needs ffmpeg. Name tracks to make only those, such as `calm` |
| `tool/make_fx.py` | Cuts the sky out of the outdoor scenes and draws the clouds, sun, moon and grass. Run it after `prepare_assets.py` when a scene's art changes |

To keep the game near five minutes, sign-in is left out, an occupied home starts
at the search screen (`phoneFrom` in `visits.dart`), and the phone closes once the
delivery is recorded. `tool/phone_screens.py` has only the phone chapters the
game plays; the art folder has many more.

Check changes with `just flutter analyze` and `just flutter test`.

`just game run --editor` opens the scenes in the engine's level editor. It
came with the project and has not been tried on this machine.

Longer text uses Roboto (`assets/fonts/Roboto_LICENSE.txt`).
