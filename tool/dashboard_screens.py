"""Aisha's, Meera's and Samuel's dashboards, drawn by the real one with this game's flags.

The art folder's make_dashboard_ui.py builds a private copy of the FieldWatch
dashboard and plays clicks in it. Here it does the same with other flags, from
lib/logic/flags.dart, and other clicks, from dashboard_flows.mjs. Needs the
dashboard's node_modules, Node 22 and Google Chrome, as that script does. Only
reads the art folder and the dashboard; its .env.local is never copied.
"""
import json, os, re, shutil, sys, tempfile
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
FLAGS = os.path.join(os.path.dirname(HERE), "lib", "logic", "flags.dart")

# What flags.dart does not say: the rule and its numbers, the engine's reason
# each dismissal is filed under, and the dashboard's kind of action.
MORE = {
    "market": dict(number=1031, rule="R-RATE-01", area="d1/b1/a2/", worker=12, measured=24, event="12:05",
                   codes=["GPS_ERROR", "BULK_ENTRY", "APPROVED_HOURS"], kinds=["Visit", "Call", "Other"],
                   whys=["The phone's position may have been wrong. Check where the records were made.",
                         "The visits may have been typed in later. Ask when they were made.",
                         "Early or late work may have been agreed. Check the times."]),
    "hills": dict(number=1033, rule="R-SYNC-01", area="d1/b2/a4/", worker=31, measured=50, event="19:05",
                  codes=["OTHER", "BULK_ENTRY", "OTHER"], kinds=["Visit", "Call", "Other"],
                  whys=["The phones may have had no signal. Check whether others were late too.",
                        "The records may have been typed in later. Check their times.",
                        "The phone may have failed. Ask to see it."]),
    "stock": dict(number=1032, rule="R-LOAD-01", area="d1/b2/a5/", worker=27, measured=10, event="17:40",
                  codes=["OTHER", "OTHER", "THRESHOLD_TOO_STRICT"], kinds=["Other", "Stock recount", "Data fix"],
                  whys=["Someone may have counted wrong. Compare the shelf with the records.",
                        "An issue may still wait to be accepted. Check the app.",
                        "The gap may be too small to matter. Check the limit first."],
                  evidence=dict(product="PVAR-SEED-001", received_accepted=100, in_transit=0, rejected=0, given_out=110, returned=0,
                                return_unconfirmed=0, gap_units=10, products_over_limit=1, never_issued=False, in_transit_covers_gap=False)),
}

# Meera's. Made at 23:10 the evening before, raised at 6:00 and reported when
# nobody opened it for 30 minutes.
REPORTED = dict(id=1034, rule="R-HOURS-01", area="d1/b1/a1/", worker=44, measured=6, event="23:10", detected="06:00", dayBefore=True)


# Samuel's campaign: the four flags of the game and other fast visits, which Aisha
# and Ravi dismissed, so that five were dismissed however the player settled the market.
FAST = [dict(id=1021 + i, rule="R-RATE-01", area=area, worker=60 + i, measured=n, event=f"{10 + i}:20", detected=f"{10 + i}:25",
             actions=[dict(at=f"{10 + i}:50", by=by, action="DISMISS", reason_code="BULK_ENTRY")])
        for i, (area, n, by) in enumerate((("d1/b1/a2/", 21, "sup-aisha"), ("d1/b2/a4/", 23, "sup-aisha"), ("d1/b2/a4/", 22, "sup-ravi"),
                                           ("d1/b2/a5/", 21, "sup-ravi"), ("d1/b1/a2/", 24, "sup-aisha")))]


def texts():
    """The flags of flags.dart, as dashboard_flows.mjs needs them."""
    source = re.sub(r"'\s*\n\s*'", "", open(FLAGS).read())  # one string a text
    word = r"""\s*(?:'((?:[^'\\]|\\.)*)'|"((?:[^"\\]|\\.)*)")"""
    flags = []
    for part in source.split("  FlagCase(\n")[1:]:
        name = re.search(r"id: '(\w+)'", part)[1]
        if name not in MORE:
            continue  # Meera's: she can only read it
        ups, downs = part[part.index("followUps: ["):].split("dismissals: [")
        answers = lambda text: [("".join(m.group(1, 2) if m[1] is None else m[1]), m[0]) for m in
                                re.finditer(r"Answer\(" + word + r".*?\n      \)", text, re.S)]
        more = MORE[name]
        up, down = answers(ups), answers(downs)
        assert len(up) == len(down) == 3, name
        outcome = lambda body: (re.search(r"outcome: '([^']*)'", body) or [0, "The cause is still there."])[1]
        flags.append(dict(more, id=name, finding=re.search("finding:" + word, part)[1], dismissals=[label for label, _ in down],
                          followUps=[dict(label=label, kind=kind, outcome=f"{label}. {outcome(body)}")
                                     for (label, body), kind in zip(up, more["kinds"])]))
    assert [f["id"] for f in flags] == list(MORE), flags
    return flags


def swap(path, *pairs):
    text = open(path).read()
    for old, new in pairs:
        assert text.count(old) == 1, f"{os.path.basename(path)} has changed: {old}"
        text = text.replace(old, new)
    open(path, "w").write(text)


def dashboard(ui, tmp, flags):
    """A copy of the dashboard's code with the game's evening in its demo data."""
    app = os.path.join(tmp, "ui")
    os.makedirs(app)
    for n in ("src", "public"):
        shutil.copytree(os.path.join(ui, n), os.path.join(app, n))
    for n in ("index.html", "package.json"):
        shutil.copy(os.path.join(ui, n), app)
    os.symlink(os.path.realpath(os.path.join(ui, "node_modules")), os.path.join(app, "node_modules"))
    mock = os.path.join(app, "src", "mock")
    script = [{k: f[k] for k in ("rule", "area", "measured", "event", "evidence") if k in f}
              | {"id": f["number"], "worker": f["worker"], "detected": "19:10"} for f in flags]
    seed = os.path.join(mock, "seed.js")
    text = open(seed).read()
    text = text[:text.index("export const FLAG_SCRIPT = [")]
    open(seed, "w").write(text + """
const ASKED = new URLSearchParams(location.search).get("desk") || "", WEEK = ASKED.startsWith("week"), DESK = ASKED.replace("week_", "");
const by = "sup-aisha", went = {
  o: [],
  c: [{ action: "START_REVIEW" }, { action: "CONFIRM", context: { finding: "Checked." } }, { action: "RECORD_ACTION", context: { action_type: "OTHER" } }, { action: "CLOSE", context: { outcome: "Done." } }],
  d: [{ action: "DISMISS", reason_code: "OTHER" }],
};
const REPORTED = %s, FAST = %s;
export const FLAG_SCRIPT = [
  ...(DESK === "reported" ? [REPORTED] : %s).map((f, i) => ({ ...f, worker: wref(f.worker), actions: (went[DESK[i]] || []).map((a) => ({ ...a, at: "19:15", by })) })),
  ...(WEEK ? [REPORTED, ...FAST.slice(0, DESK[0] === "d" ? 4 : 5)].map((f) => ({ actions: [], ...f, worker: wref(f.worker) })) : []),
];
""" % (json.dumps(REPORTED), json.dumps(FAST), json.dumps(script)))
    swap(seed, ('DEMO_START = at("11:00")', 'DEMO_START = at(new URLSearchParams(location.search).get("desk") === "reported" ? "07:30" : location.search.includes("desk=week") ? "23:00" : "19:20")'),
         ('areas: ["d1/b1/a1/", "d1/b1/a2/", "d1/b1/a3/"],', 'areas: ["d1/b1/a2/", "d1/b2/a4/", "d1/b2/a5/"],'),
         ('areasLabel: "Block 1: wards 1 to 3"', 'areasLabel: "Wards 2, 4 and 5"'))
    swap(os.path.join(mock, "server.js"), ("function evidence(f) {", "function evidence(f) {\n  if (f.def.evidence) return { ...f.def.evidence, last_given_at: iso(f.eventAt) };"),
         ("day: DAY, measured: def.measured,", 'day: def.dayBefore ? "2026-06-11" : DAY, measured: def.measured,'),
         ("eventAt: at(def.event),", "eventAt: at(def.event) - (def.dayBefore ? 24 * HOUR : 0),"),
         ("hour <= Math.min(23, nowHour)", "hour <= (f.def.dayBefore ? 23 : Math.min(23, nowHour))"),
         ('replay: { state: "PAUSED"', 'replay: { state: DEMO_START >= DAY_END ? "FINISHED" : "PAUSED"'),
         ("(m - 1) * 7 * MIN", "(m - 1) * 13 * MIN"))
    swap(os.path.join(mock, "groupFlags.js"), ("export const GROUP_FLAGS = [", "export const GROUP_FLAGS = [];\nexport const NOT_USED = ["))
    swap(os.path.join(mock, "learning.js"), ("const Advice = ADVICE.filter((a) => ", "const Advice = ADVICE.filter((a) => false && "),
         # One suggestion, with the numbers of this campaign.
         ("change(24, 4, 1)", "change(24, 5, 2)"), ("change(22, 2, 1)", "change(22, 3, 2)"),
         ("const MEMORY = [", "FOUND.length = 1;\nconst MEMORY = ["), ("const RUN_MS = 4000;", "const RUN_MS = 0;"))
    return app


# Two more kinds of step for the art folder's dashboard_capture.mjs.
STEPS = """    for (const s of c.steps) {
      if (s.quiet) { await ready(s); await act(s); await js("document.querySelectorAll('.fw-toast button').forEach((b) => b.click())"); await sleep(60); continue; }
      if (s.mark !== undefined) {
        if (s.look) { await need(s.look); await js(`__to(${q(s.look)}, "start")`); } else await js("scrollTo(0, 0)");
        await sleep(100);
        const taps = [];
        for (const m of s.mark || []) {
          await need(m.on);
          const [x, y, w, h] = (await js(m.last ? `(() => { const e = [...document.querySelectorAll(${q(m.on.split("|")[0])})].filter((e) => e.textContent.trim().startsWith(${q(m.on.split("|")[1])})).pop(); const r = e.getBoundingClientRect(); return [r.x, r.y, r.width, r.height]; })()` : `__rect(${q(m.on)})`)).map(Math.round);
          if (y < 0 || y + h > H) throw new Error(`out of view: ${m.on} ${[x, y, w, h]}`);
          taps.push({ area: m.area, x, y, w, h });
        }
        await shoot(s.auto ? auto(s.hint, s.auto) : { hint: s.hint, ...(s.choice ? { choice: true } : {}), taps });
        fresh = false;
        continue;
      }
"""


def draw(art_folder):
    """The flow, as the art folder's flow.json has it, and an image a screen."""
    sys.dont_write_bytecode = True
    sys.path.insert(0, art_folder)
    import make_dashboard_ui as art
    flags = texts()
    with tempfile.TemporaryDirectory() as tmp:
        out = os.path.join(tmp, "out")
        os.makedirs(out)
        art.UI = dashboard(art.UI, tmp, flags)
        shutil.copy(os.path.join(art_folder, "dashboard_capture.mjs"), tmp)
        shutil.copy(os.path.join(HERE, "dashboard_flows.mjs"), tmp)
        swap(os.path.join(tmp, "dashboard_capture.mjs"), ("    for (const s of c.steps) {\n", STEPS))
        json.dump({"flags": flags, "reported": REPORTED["id"]}, open(os.path.join(tmp, "game.json"), "w"))
        site = art.build(tmp)
        art.HERE = tmp
        code = art.capture(site, out, [])
        if code and os.environ.get("KEEP"):
            shutil.copytree(out, os.environ["KEEP"], dirs_exist_ok=True)
        assert code == 0, "some clicks failed"
        flow = json.load(open(os.path.join(out, "flow.json")))
        # The last screen of a chapter is the one before `end`: a tap there is the way out.
        for key, step in list(flow["steps"].items()):
            if step.get("end"):
                del flow["steps"][key]
        images = {}
        for step in flow["steps"].values():
            name = step["image"]
            step["image"] = name[:-4] + ".webp"
            images[step["image"]] = Image.open(os.path.join(out, "screens", name)).convert("RGB")
    flow["chapters"] = {k: {"title": c["title"], "start": c["start"]} for k, c in flow["chapters"].items()}
    del flow["play_order"]
    return flow, images
