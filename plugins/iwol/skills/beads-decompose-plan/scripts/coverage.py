#!/usr/bin/env python3
"""Coverage report: a plan's numbered acceptance criteria against its beads.

  coverage.py draft <draft.json>   check a decomposition before any bead exists
  coverage.py epic <epic-id>       report on the beads stored in bd
  coverage.py wave <sub-epic-id>   the same, plus which criteria that wave covers

Exit status: 0 no gaps, 1 gaps found, 2 the input could not be read.
Python 3.8+, standard library only.

Draft file:
  {"criteria":  [{"id": "AC-1", "text": "...", "check": "test"}],
   "generated": ["package-lock.json"],
   "beads":     [{"key": "1.1", "title": "...", "wave": 1,
                  "labels": ["agent:sonnet", "effort:low", "code-change"],
                  "covers": ["AC-1"], "after": [], "touches": ["src/auth/token.ts"]}]}

In bd, the criteria are the "- AC-<n> — <text>. Check: <method>" lines of the epic's
description, and a bead covers a criterion through a "covers:AC-<n>" label.
"""
import json
import re
import shutil
import subprocess
import sys

AGENTS = {"agent:sonnet", "agent:opus"}
EFFORTS = {"effort:low", "effort:medium", "effort:high", "effort:xhigh"}
KINDS = {"code-change", "review-only", "research", "docs", "test-only"}
CHECKS = {"test": "test", "manual": "manual", "ci": "CI"}
AC_ID = re.compile(r"^AC-\d+$")
CRITERION = re.compile(r"^\s*[-*]\s*\**(AC-\d+)\**\s*(?:—|–|-|:)\s*(.*?)\s*$")
CHECK = re.compile(r"\s*Check:\s*([A-Za-z][A-Za-z ]*?)\.?\s*$")


def fail(message):
    print(message, file=sys.stderr)
    sys.exit(2)


def as_list(value):
    return value if isinstance(value, list) else []


def label_problems(labels):
    """Each bead carries exactly one agent, one effort and one task-kind label."""
    problems = []
    for name, prefix, allowed in (("agent", "agent:", AGENTS), ("effort", "effort:", EFFORTS)):
        found = sorted(label for label in labels if label.startswith(prefix))
        if len(found) != 1:
            problems.append(f"needs exactly one {name} label, found {', '.join(found) or 'none'}")
        elif found[0] not in allowed:
            problems.append(f"{found[0]} is not one of {', '.join(sorted(allowed))}")
    kinds = sorted(label for label in labels if label in KINDS)
    if len(kinds) != 1:
        problems.append(f"needs exactly one task-kind label, found {', '.join(kinds) or 'none'}")
    return problems


def count(number, noun):
    return f"{number} {noun}" if number == 1 else f"{number} {noun}s"


def check_name(raw):
    return CHECKS.get((raw or "").strip().lower())


def report(header, criteria, covered_by, gaps, notes, extra=()):
    covered = sum(1 for criterion in criteria if covered_by.get(criterion["id"]))
    print(f"Coverage: {covered} of {len(criteria)} criteria · {header}")
    print()
    for criterion in criteria:
        owners = ", ".join(covered_by.get(criterion["id"], [])) or "NOT COVERED"
        check = check_name(criterion.get("check")) or "no check"
        print(f"- {criterion['id']} [{check}] → {owners} · {criterion.get('text', '')}")
    for line in extra:
        print(line)
    print()
    if gaps:
        print("Gaps:")
        for gap in gaps:
            print(f"- {gap}")
    else:
        print("Gaps: none")
    if notes:
        print("Check (not blocking):")
        for note in notes:
            print(f"- {note}")
    sys.exit(1 if gaps else 0)


def criteria_problems(criteria, gaps, notes):
    seen = set()
    for criterion in criteria:
        cid = criterion.get("id", "")
        if not AC_ID.match(cid):
            gaps.append(f"criterion id {cid!r} is not AC-<number>")
        if cid in seen:
            gaps.append(f"{cid} is listed twice")
        seen.add(cid)
        if not check_name(criterion.get("check")):
            notes.append(f"{cid} has no check method (test, manual or CI)")
    return seen


def norm_path(path):
    """Drop a leading "./" and nothing else, so ".github/x" keeps its dot."""
    path = str(path)
    while path.startswith("./"):
        path = path[2:]
    return path


def bead_writes(bead):
    labels = set(str(label) for label in as_list(bead.get("labels")))
    return bool(labels & {"code-change", "docs", "test-only"})


def draft(path):
    try:
        with open(path, encoding="utf-8") as handle:
            data = json.load(handle)
    except (OSError, ValueError) as error:
        fail(f"Could not read the draft {path}: {error}")
    if not isinstance(data, dict):
        fail("The draft must be a JSON object with criteria and beads.")
    criteria = [c for c in as_list(data.get("criteria")) if isinstance(c, dict)]
    beads = [b for b in as_list(data.get("beads")) if isinstance(b, dict)]
    generated = {norm_path(p) for p in as_list(data.get("generated"))}
    gaps, notes = [], []
    ids = criteria_problems(criteria, gaps, notes)
    if not beads:
        gaps.append("the draft has no beads")

    keys, wave_of = set(), {}
    for bead in beads:
        key = str(bead.get("key", "")).strip()
        wave = bead.get("wave")
        if not key:
            gaps.append(f"a bead has no key: {bead.get('title', '?')}")
            continue
        if key in keys:
            gaps.append(f"{key} is used by two beads")
        keys.add(key)
        if not isinstance(wave, int) or isinstance(wave, bool) or wave < 1:
            gaps.append(f"{key}: wave must be a whole number from 1")
            continue
        wave_of[key] = wave
        if not str(bead.get("title", "")).strip():
            gaps.append(f"{key}: no title")
        for problem in label_problems([str(label) for label in as_list(bead.get("labels"))]):
            gaps.append(f"{key}: {problem}")

    waves = sorted(set(wave_of.values()))
    missing = [str(n) for n in range(1, (waves[-1] if waves else 0) + 1) if n not in waves]
    if missing:
        gaps.append(f"no bead in wave {', '.join(missing)}: waves run 1, 2, 3 with none skipped")

    covered_by, needed, touched = {}, set(), {}
    for bead in beads:
        key = str(bead.get("key", "")).strip()
        if key not in wave_of:
            continue
        for cid in as_list(bead.get("covers")):
            if cid in ids:
                covered_by.setdefault(cid, []).append(key)
            else:
                gaps.append(f"{key} covers {cid}, which is not one of the plan's criteria")
        for other in as_list(bead.get("after")):
            other = str(other)
            needed.add(other)
            if other not in wave_of:
                gaps.append(f"{key} comes after {other}, which is not a bead in the draft")
            elif wave_of[other] >= wave_of[key]:
                gaps.append(
                    f"{key} (wave {wave_of[key]}) comes after {other} (wave {wave_of[other]}): "
                    "a bead may only depend on beads in earlier waves"
                )
        paths = {norm_path(p) for p in as_list(bead.get("touches"))}
        if not paths and bead_writes(bead):
            notes.append(f"{key} lists nothing it touches, so collisions with it were not checked")
        for path in paths - generated:
            touched.setdefault((wave_of[key], path), []).append(key)

    for criterion in criteria:
        if not covered_by.get(criterion.get("id")):
            gaps.append(f"{criterion.get('id')} has no bead that covers it")
    for (wave, path), owners in sorted(touched.items()):
        if len(owners) > 1:
            gaps.append(f"wave {wave}: {' and '.join(owners)} both touch {path}")
    for bead in beads:
        key = str(bead.get("key", "")).strip()
        if criteria and key in wave_of and not as_list(bead.get("covers")) and key not in needed:
            notes.append(f"{key} covers no criterion and no later bead depends on it")

    report(f"{count(len(wave_of), 'bead')} · {count(len(waves), 'wave')} (draft)", criteria, covered_by, gaps, notes)


def bd_json(*args):
    try:
        # which() finds bd where it's installed as a script, such as npm's bd.cmd on Windows, which
        # a bare "bd" doesn't start there. bd writes UTF-8 whatever the platform's default encoding
        # is (cp1252 on Windows).
        result = subprocess.run([shutil.which("bd") or "bd", *args, "--json"],
                                capture_output=True, text=True, encoding="utf-8")
    except OSError as error:
        fail(f"Could not run bd: {error}")
    if result.returncode != 0:
        fail(f"bd {' '.join(args)} failed: {result.stderr.strip() or result.stdout.strip()}")
    try:
        return json.loads(result.stdout)
    except ValueError as error:
        fail(f"bd {' '.join(args)} did not print JSON: {error}")


def parse_criteria(description):
    criteria = []
    for line in (description or "").splitlines():
        match = CRITERION.match(line)
        if not match:
            continue
        text, check = match.group(2), None
        found = CHECK.search(text)
        if found:
            check, text = found.group(1), text[: found.start()].rstrip()
        criteria.append({"id": match.group(1), "text": text, "check": check})
    return criteria


def wave_number(issue_id):
    tail = issue_id.rsplit(".", 1)[-1]
    return int(tail) if tail.isdigit() else 0


def epic(epic_id, wave_id):
    shown = bd_json("show", epic_id)
    shown = shown[0] if isinstance(shown, list) and shown else shown
    if not isinstance(shown, dict):
        fail(f"{epic_id} did not resolve to a bead.")
    criteria = parse_criteria(shown.get("description"))
    if not criteria:
        print(f"{epic_id} has no numbered criteria in its description, so there is no coverage to check.")
        sys.exit(0)
    gaps, notes = [], []
    ids = criteria_problems(criteria, gaps, notes)

    waves = sorted(as_list(bd_json("children", epic_id)), key=lambda issue: wave_number(issue["id"]))
    order = {wave["id"]: index for index, wave in enumerate(waves, start=1)}
    if wave_id and wave_id not in order:
        fail(f"{wave_id} is not a sub-epic of {epic_id}.")
    beads = []
    for wave in waves:
        for bead in as_list(bd_json("children", wave["id"])):
            bead["_wave"] = wave["id"]
            beads.append(bead)
    wave_of = {bead["id"]: order[bead["_wave"]] for bead in beads}

    covered_by, wave_covers = {}, []
    for bead in beads:
        labels = [str(label) for label in as_list(bead.get("labels"))]
        if bead.get("status") != "closed":
            for problem in label_problems(labels):
                gaps.append(f"{bead['id']}: {problem}")
        for label in labels:
            if not label.startswith("covers:"):
                continue
            cid = label[len("covers:"):]
            if cid in ids:
                covered_by.setdefault(cid, []).append(f"{bead['id']} ({bead.get('status', '?')})")
                if bead["_wave"] == wave_id and cid not in wave_covers:
                    wave_covers.append(cid)
            else:
                gaps.append(f"{bead['id']} covers {cid}, which is not one of the epic's criteria")
        for dependency in as_list(bead.get("dependencies")):
            other = dependency.get("depends_on_id")
            if dependency.get("type") == "blocks" and other in wave_of and wave_of[other] >= wave_of[bead["id"]]:
                gaps.append(
                    f"{bead['id']} (wave {wave_of[bead['id']]}) depends on {other} (wave {wave_of[other]}): "
                    "a bead may only depend on beads in earlier waves"
                )
    for criterion in criteria:
        if not covered_by.get(criterion["id"]):
            gaps.append(f"{criterion['id']} has no bead that covers it")

    extra = []
    if wave_id:
        extra.append("")
        extra.append(
            f"Wave {wave_id} (wave {order[wave_id]} of {len(waves)}) covers: {', '.join(wave_covers) or 'no criterion'}"
        )
        if order[wave_id] == len(waves):
            extra.append("This is the epic's last wave, so every criterion above should now hold.")
    report(f"{count(len(beads), 'bead')} · {count(len(waves), 'wave')} ({epic_id})", criteria, covered_by, gaps, notes, extra)


def wave(wave_id):
    shown = bd_json("show", wave_id)
    shown = shown[0] if isinstance(shown, list) and shown else shown
    parent = shown.get("parent") if isinstance(shown, dict) else None
    if not parent:
        fail(f"{wave_id} has no parent epic, so it is not a wave's sub-epic.")
    epic(parent, wave_id)


def main(argv):
    if len(argv) == 3 and argv[1] == "draft":
        draft(argv[2])
    if len(argv) == 3 and argv[1] == "epic":
        epic(argv[2], None)
    if len(argv) == 3 and argv[1] == "wave":
        wave(argv[2])
    fail(__doc__)


if __name__ == "__main__":
    # The report prints "→", "·" and "—", which Windows' default output encoding can't all encode.
    # Passing errors keeps each stream's own handler: with encoding alone, reconfigure() resets it
    # to "strict", and stderr could no longer print a path it can't encode.
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8", errors=stream.errors)
    main(sys.argv)
