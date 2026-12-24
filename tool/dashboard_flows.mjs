// What the player does on Aisha's, Meera's and Samuel's dashboards, as real clicks in the real FieldWatch dashboard. dashboard_screens.py puts
// this in the place of the art folder's dashboard_flows.mjs, next to its dashboard_capture.mjs, and says how a step here
// can also be `quiet` (done, not shown) or `mark` (shown with the places to tap, not done).
import { readFileSync } from "node:fs";

const { flags, reported } = JSON.parse(readFileSync(new URL("./game.json", import.meta.url)));
const click = (on) => ({ on, quiet: true });
const type = (on, text) => ({ on, type: text, quiet: true });
const mark = (hint, look, spots, more) => ({ mark: spots, hint, look, ...more });
const button = (label) => `.fw-next-foot button|${label}`;
const save = (label, hint, area) => ({ on: `.fw-modal-foot button[type=submit]|${label}`, hint, area });
const row = (f) => `a.fw-btn|flag #${f.number}`;
const words = ".fw-modal textarea";
const base = { scene: "dashboard_screen", group: "Aisha", who: "aisha", as: "sup-aisha", covers: "", done: "" };

export const CHAPTERS = {};

// The list, for every way the flags can stand: o open, c closed, d dismissed.
const ways = flags.reduce((all, _) => all.flatMap((w) => ["o", "c", "d"].map((s) => w + s)), [""]);
for (const way of ways) {
  const open = flags.filter((_, i) => way[i] === "o");
  if (!open.length) continue;
  CHAPTERS[`list_${way}`] = {
    ...base, title: "Aisha's dashboard", path: `/?desk=${way}`,
    steps: [
      ...(open.length === flags.length ? [mark("The day's records are in. These flags are worth checking.", null, null, { auto: 2200 })] : []),
      mark(open.length > 1 ? "Which flag do you check first?" : "One flag is left. Start the review.", ".fw-list-view", open.map((f) => ({ on: row(f), area: f.id })), { choice: true }),
    ],
  };
}

for (const f of flags) {
  const start = click(row(f));
  const why = { ...base, title: `Flag #${f.number}`, path: "/?desk=" + "o".repeat(flags.length) };
  CHAPTERS[`open_${f.id}`] = {
    ...why, steps: [start, mark("Read why. Then check the possible innocent reason.", "#why-h", [{ on: ".fw-main div,.fw-main p|Possible innocent reason", area: "innocent", last: true }])],
  };
  f.dismissals.forEach((label, i) => {
    CHAPTERS[`${f.id}_d${i}`] = {
      ...why, title: label,
      steps: [
        start, click(button("Dismiss")), click(`.fw-modal .fw-choice|${label}`),
        save("Dismiss", "Save the reason. A dismissed flag is final.", "save"),
        mark("Dismissed. The reason stays with the flag.", ".fw-next", [{ on: ".fw-next-card", area: "result" }]),
      ],
    };
  });
  f.followUps.forEach(({ label, kind, outcome }, i) => {
    // s: every clue was seen. m: some were missed.
    for (const [seen, found] of [["s", f.finding], ["m", "Not every clue was checked."]]) {
      CHAPTERS[`${f.id}_f${i}${seen}`] = {
        ...why, title: label,
        steps: [
          start, click(button("Validate")), type(words, found), save("Validate", "Save what you found.", "save"),
          click(button("Record action")), click(`.fw-modal .fw-choice|${kind}`), save("Record action", "Save what you do about it.", "save"),
          click(button("Close")), type(words, outcome), save("Close", "Say what changed. A closed flag is final.", "save"),
          mark("Closed. The next person can read every step.", ".fw-next", [{ on: ".fw-next-card", area: "result" }]),
        ],
      };
    }
  });
}

// Meera's: a flag nobody opened in time. She reads it, and nobody can change it any more.
CHAPTERS.reported = {
  ...base, title: "Meera's dashboard", who: "meera", as: "dist-meera", path: "/?desk=reported",
  steps: [
    { on: row({ number: reported }), hint: "Nobody opened this flag in time. Open it.", area: "open" },
    mark("You can read it, but not change it. Go and find out why.", ".fw-next", [{ on: ".fw-next .fw-notice,.fw-next [role=status],.fw-next [role=note]", area: "read only" }]),
  ],
};

// Samuel's: the whole campaign, for every way Aisha's flags were settled, and the rule it teaches.
const manager = { ...base, who: "samuel", as: "cm-samuel" };
for (const way of ways.filter((w) => !w.includes("o"))) {
  CHAPTERS[`week_${way}`] = {
    ...manager, title: "Samuel's dashboard", path: `/campaign-review?desk=week_${way}`,
    steps: [mark("The whole campaign on one page. One flag was reported.", null, [{ on: ".fw-review .fw-kpis", area: "numbers" }])],
  };
}
const learn = { ...manager, title: "Learned rules", path: "/learned-rules?desk=week_ddc" };
const analyse = click("button|Analyse this campaign");
const learned = ".fw-learned";
CHAPTERS.learned = { ...learn, steps: [analyse, mark("FieldWatch suggests a new limit. You decide.", ".fw-learned-head", [{ on: learned, area: "suggestion" }])] };
CHAPTERS.learned_accept = {
  ...learn, steps: [analyse, { on: ".fw-learned button|Accept", hint: "Accept it for the next campaign.", area: "accept" }, mark("Decided. Nothing changes in the campaign that runs now.", null, [{ on: ".fw-main table", area: "result" }])],
};
CHAPTERS.learned_reject = {
  ...learn, steps: [analyse, click(".fw-learned button|Reject"), type(words, "We keep the limit of 20 for now."), { on: ".fw-modal-foot button|Reject", hint: "Reject it, and say why.", area: "reject" }, mark("Decided. The limit stays at 20.", null, [{ on: ".fw-main table", area: "result" }])],
};

/** Sample answers in place of the AI helper: nothing is sent to Claude. */
export function aiAnswer(feature, body) {
  if (feature === "status") return { enabled: true, model: "sample", features: ["comment", "dismiss"] };
  if (feature === "comment") return { comments: (body.comments || []).map((c) => ({ field: c.field, verdict: "fits", reason: "" })) };
  const f = flags.find((x) => x.rule === body.flag?.ruleId);
  return { suggestions: f.dismissals.map((label, i) => ({ label, code: f.codes[i], why: f.whys[i] })), reasons: {} };
}
