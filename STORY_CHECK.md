# Does the game's story match FieldWatch?

Checked on 24 Dec 2026 by reading the engine's rules and code, not by running it.
**Update, the same day: all nine changes in section 4 are in the game.** Sections 1 and 2 describe the game before them.
**Second update, 24 Dec 2026:** the dashboard's rules changed after this check, and the game now follows them. A flag nobody
handles in time is reported to the district and becomes read-only, so Meera finds out why and acts on the cause, and the
flag stays as it is. Visits outside 09:00 to 17:00 are now high (reported after 30 minutes), and a stock difference is now
low (never reported). Where the text below says otherwise, it describes the older rules.
Paths are inside `hcm-hackathon/team-unknown/fieldwatch/` unless they say otherwise. `rules.yaml` calls its limits
starting values, still to be agreed with the programme.

**Result:** the idea is right (check first, never accuse, fix the cause). But two of the four flags would not be raised by
the real rules, and the syncing contradicts all three field observations.

## 1. The three field observations

| Observation | What the engine and app show | The game before |
|---|---|---|
| 1. Few people can sync during the campaign, because most areas have no internet | Fits the design: records are saved on the phone with their own time. The engine does not know which areas have a network. The app can also sync by itself when there is one (`background_service.dart` in the field worker app) | **Contradicts it.** "All records sent" appears between the second and third home |
| 2. The field worker syncs only at the end of the day | Fits the late-sync limit of 24 hours: a visit at 9:00 sent at 19:00 waited 10 hours and raises nothing | **Contradicts it.** There is no evening sync |
| 3. The supervisor gets the data after the sync, then looks for anomalies | Correct. The rules see only records that have reached the server | **Missing.** Aisha's dashboard is full from the start, and nothing says why |

Observations 1 and 2 come from the field; the code cannot prove them. One hint: a note in `signals/area_coverage.yaml` says that
on the real campaign day about 16,000 of 410,000 children arrived in the 12 hours after the day ended. So most of that
day's records seem to have arrived before midnight. That fits an evening sync, but does not show the hour.

## 2. The game's story against the rules

| Flag in the game | Real rule | Would it be raised? |
|---|---|---|
| Market: 24 deliveries in 10 minutes, high | `R-RATE-01`: more than 20 in 10 minutes, high | **Yes.** "Recorded later in bulk" is also a real dismissal reason |
| Stock: issued 100, given 75, returned 15, 10 missing, high | `R-LOAD-02`: more than 20% **and** at least 30 packs missing after the round, medium | **No.** 10% and 10 packs are under both limits, and the severity is wrong |
| Hills: records two days late, medium | `R-SYNC-01`: more than 24 hours, medium | **Yes.** But once the worker syncs each evening, their own hills record is no longer late |
| Night: visits 19:00 to 21:30, medium | `R-HOURS-01`: more than 4 deliveries before 05:00 or after 22:00, medium | **No.** Every visit is inside the allowed hours |

| Other part | FieldWatch | The game before |
|---|---|---|
| Status names | Raised, In review, Validated, Action Done, Closed, Dismissed | "New" and "Action" |
| How a flag reaches Meera | The engine moves it up when nobody opens it, or closes it, in time | Aisha sends it up because it is about the plan |
| Follow-up | Three notes: what you found, the action, what changed | One choice |
| Samuel | Also reviews the rules for the next campaign | Only fixes causes (chargers, loan forms) |

## 3. More observations

### From the rules

1. **An evening sync does not look like fast work.** Speed and working hours use the phone's time, not the arrival time. 40 visits
   sent at once raise nothing. 24 visits *typed in* within 10 minutes do.
2. **Not every check runs at the sync.** Speed, night visits and late records are checked as records arrive. "Many homes at one spot"
   and store counts wait for the end of the day, coverage for 12 hours more, so that phones can sync first.
3. **Silence is also a sign.** A worker who worked yesterday but sent nothing all day is flagged if others in the block worked.
4. **No network can cause duplicates.** Two offline phones cannot see each other's records, so a child may be recorded twice
   (`R-DUP-01`). The rule's own harmless reason says this.
5. **Stock can look wrong only because a step is missing in the app.** Nobody pressed accept, a return was not confirmed,
   or boxes were counted instead of packs (`R-LOAD-01`, `R-LOAD-03`, `R-COUNT-01`).
6. **Some flags are about a place, not a person.** Missed families and store counts belong to an area.
7. **Every rule carries a harmless reason.** The game does the same through its clues.
8. **The rules leave out known harmless cases.** "Many homes at one spot" is skipped where most of the block works from fixed points.

### How anomalies are handled

9. **One cause, one decision.** Two flags about one worker in one area, or the same flag for five workers, become one case. The market
   story probably fits: 24 homes typed in at one stall can also raise "Many homes recorded without moving" (`R-SPOT-01`).
10. **Waiting has a cost.** An unopened high flag moves up after 30 minutes, then after 30 more. A medium flag moves up after 4 hours.
11. **A dismissal needs a reason, a follow-up needs three notes.** Every step is kept in the flag's history.
12. **Point to discuss: the deadlines also run at night.** Data that arrives at 19:00 can raise a high flag that reaches Meera at 19:30 and
    Samuel at 20:00. `Timers.java` has no working hours. If most data arrives in the evening, this matters.

### How things change and the data improves

13. **FieldWatch never edits campaign records.** It only reads them. People correct them in HCM, for example by recording a loan.
    An open flag then gets new numbers; a finished one keeps the numbers it was decided on.
14. **Decisions tune the rules.** After at least 3 dismissals, the analysis can offer a higher limit, but only one that keeps
    every confirmed flag.
15. **It can suggest new rules.** Examples are very even intervals, or most records made in the last hour (`patterns.yaml`).
16. **A person always decides.** Samuel accepts or rejects. An accepted rule is a draft and starts with the next campaign. A rejected limit
    is not offered again.
17. **The AI only helps.** It gets masked totals, picks from limits the engine has checked, and can be switched off.
18. **So two things improve.** The rules get fewer false alarms, and the records get better because causes are fixed: chargers, loan forms,
    accepting stock, agreed hours.

## 4. Changes made to the game

**Fixed, because it was wrong**

1. **One sync, in the evening.** The morning sync is gone, and the village has no network either. The sync in the hills fails. Back in town at 19:05, all
   records are sent.
2. **Aisha starts after the sync.** One line: "The phones synced last evening. Only then could FieldWatch check the records."
3. **Hills:** make the late records another team's, who stayed in the hills for two days. The player's own record came the same evening
   and is not flagged. Same day is normal; more than a day is worth checking.
4. **Night:** 6 deliveries between 22:05 and 23:10. The plan still ends at 20:00.
5. **Stock:** tell the same loan from Ravi's side. His team received 100 and gave out 110. That is 10% and 10 packs over, which `R-LOAD-01`
   raises as high.
6. **Status names:** "Raised" and "Action Done".

**Added**

7. **Meera:** "Nobody opened this flag for 4 hours, so FieldWatch moved it up to you."
8. **Samuel, a second question:** "Fast visits" was dismissed several times as typed in later. Raise the limit from 20 to 24 for the next
   campaign? The right answer is yes, because no confirmed flag is lost.
9. **Follow-up:** show the finding, the action and the outcome in the flag's history.

**Left out for now:** duplicates, coverage, cases and the AI. They are true, but would make a 2 to 5 minute game too long.
