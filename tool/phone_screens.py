"""The phone chapters this game plays, drawn with the art folder's own parts.

Most of the area has no internet, and the field worker syncs once, in the
evening. The art folder's day has a network in the village and a sync in the
morning, so the chapters are written again here with the same screens. Needs
Google Chrome, as the art folder's make_phone_ui.py does. Only reads that folder.
"""
import sys
from concurrent.futures import ThreadPoolExecutor


def draw(art_folder):
    """The flow, as the art folder's flow.json has it, and an image a screen."""
    sys.dont_write_bytecode = True
    sys.path.insert(0, art_folder)
    import make_phone_ui as ui
    import phone_flows as pf
    from phone_parts import S, btn, current, fill, form, home, over, panel, saved, search

    ward, day = pf.W1, "The day"
    where = dict(ward=ward, online=False)
    offline = {"area": ward, "saved_offline": True}

    pf.ch("new_home", "A new family", "doorstep", "9:12", day, "registration_flows: HOUSEHOLD, ADD_MEMBER, DELIVERY, UNABLETODELIVER; offline")
    pf.chain("new", [
        S("home", home(0, 0, False), "beneficiaries", "Open Beneficiaries."),
        S("area", current(ward, False), "ward", "Confirm where you are."),
        S("search", search(online=False), "type", "Search for the family."),
        S("nomatch", search([], "Mira", False), "register", "Not found. Register them."),
        *fill("loc", "Household Location", [("adm", "Administrative Area", ward, "ro"), ("gps", "Location", 4, "gps", "Tap to capture")], "Next", last="Good accuracy. Next.", **where),
        S("house", form("Household Details", [("date", "Date of Registration", pf.T["date"], "pre")], 0, "Next", **where), "submit", "The date is filled in."),
        *fill("head", "Individual Details", pf.person("Mira", "Das", "B-1042", "04 Mar 1995", "Female"), "Submit", {"type": "household", "household": "mira", "gps_accuracy_m": 4, **offline}, pf.ASK, "Save the household.", **where),
        S("saved", saved(False, "Household registered"), "view", "Registered. View the household."),
        S("over", over(pf.M, None, online=False, focus="add"), "add", "Now add the child."),
        *fill("kid", "Individual Details", pf.person("Tara", "Das", "B-1043", "18 May 2023", "Female", True), "Submit", {"type": "member", "household": "mira", **offline}, pf.ASK, "Save the member.", **where),
    ], "new_todo")
    pf.deliver("mira", 4, 1, 3, False, "One home done.", "new")
    pf.chapters["new_home"]["start"] = "new_home"

    pf.ch("known_home", "A family we know", "village_day", "9:34", day, "registration_flows: searchBeneficiary, householdOverview, DELIVERY; offline")
    pf.visit("kofi", 5, 1, 3, 1, 4, False, "Next, the hills.", "known")
    # The player opens one of two tiles: a home where nobody is in gets a closed household.
    known = pf.steps["known_home"]
    known.update(hint="Nobody is home. What do you open?", choice=True)
    known["taps"].append({"area": "closed", "to": "closed_c0"})
    missed = [("adm", "Village name", ward, "ro"), ("gps", "Location", 4, "gps", "Tap to capture"),
              ("head", "Name of household head", "Kofi Ansah", "text", "Enter name"),
              ("why", "Why was the child not reached?", "Nobody at home", "drop", "Select reason"),
              ("where", "Where was the child?", "At the farm", "drop", "Select place")]
    pf.chain("closed", [
        *fill("c", "Missed children", missed, "Next", {"type": "closed_household", "status": "closed", "household": "kofi", "quantity": 0, "gps_accuracy_m": 4, **offline}, last="Save the closed household.", **where),
        S("ok", panel("Closed household recorded", "", btn("goback", "Go back"), online=False), "goback", "Recorded. Come back later."),
    ], "known_end")
    pf.chapters["known_home"]["start"] = "known_home"

    pf.ch("hills_home", "No network", "hills_no_signal", "10:05", day, "Same flow, offline; low GPS accuracy path")
    pf.visit("leela", 28, 1, 4, 2, 5, False, "Now try to sync.", "hills")
    pf.chapters["hills_home"]["start"] = "hills_home"

    left = lambda n, on: home(2, n, on, focus="sync") if n < 9 else home(11, n, on, focus="sync")
    pf.ch("sync_fail", "Sync with no network", "hills_no_signal", "10:11", day, "home.dart: sync failed dialog", [
        S("home", left(5, False), "sync", "Try to send your records."),
        pf.busy(left(5, False), 5), pf.syncfail(left(5, False), 5, hint="It will sync later. That is OK."),
    ], home(2, 5, False), "The records wait on the phone.")
    pf.ch("sync_ok", "The evening sync", "supply_store", "19:05", day, "home.dart: sync dialog", [
        S("home", left(17, True), "sync", "Send today's records."),
        pf.busy(left(17, True), 17), pf.synced(home(11, 0, focus="sync")),
    ], home(11, 0), "Up to date.")

    # In batches: Chrome leaves the end of a sheet over 16384 pixels black.
    rects, images = {}, {}
    batches = [pf.pages[k:k + ui.BATCH] for k in range(0, len(pf.pages), ui.BATCH)]
    with ThreadPoolExecutor(3) as pool:
        for r, im in pool.map(ui.shoot, batches):
            rects |= r
            images |= im
    for i, im in images.items():
        # The phone's own frame is light or dark blue there, never pure black.
        assert im.getpixel((im.width - 60, im.height - 120))[:3] != (0, 0, 0), i
    for i, r in rects.items():
        assert not r["wide"], (i, r["wide"])
    for i, s in pf.steps.items():
        for tap in s["taps"]:
            assert tap["to"] in pf.steps, tap
            x, y, w, h, seen = rects[s["image"][:-4]]["t"][tap["area"]]
            assert seen, (i, tap["area"])
            tap.update(x=x, y=y, w=w, h=h)
    for s in pf.steps.values():
        s["hint"] = s["hint"].replace("?.", "?")  # questions the app asks, used as hints
    flow = {"size": [ui.W, ui.H], "screen": [9, 9, 362, 762], "image_scale": ui.SCALE,
            "note": "Coordinates use the units of size; images are image_scale times larger. All people are fictional.",
            "play_order": list(pf.chapters), "chapters": pf.chapters, "steps": pf.steps}
    return flow, {i + ".png": im for i, im in images.items()}
