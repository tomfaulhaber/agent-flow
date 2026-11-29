"""Spec backlog: what needs specifying, soonest first. Read-only; run from any worktree.

    python3 backlog.py [--spec-dir docs/specs]

Sections:
  0. Spec updates requested: open beads asking the specs worktree to change a spec, usually
     filed by an implementation worktree (label spec:update, or a title starting "spec:").
  1. Spec next: open, non-deferred beads labeled spec:draft / spec:directional, ranked.
  2. Active work: beads with a live worktree, and how much ready work they have left.
  3. Icebox: deferred beads, with why they were deferred.
  4. Open questions: unresolved items in each spec's "Open questions" section.
"""

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

SPEC_LABELS = ("spec:draft", "spec:directional")


def bd(*args):
    out = subprocess.run(["bd", *args, "--json"], capture_output=True, text=True, check=True)
    data = json.loads(out.stdout or "[]")
    return data if isinstance(data, list) else [data]


_shown = {}


def show(bead_id):
    if bead_id not in _shown:
        _shown[bead_id] = bd("show", bead_id)[0]
    return _shown[bead_id]


def maturity(bead):
    labels = bead.get("labels") or []
    return next((label.split(":")[1] for label in SPEC_LABELS if label in labels), None)


def live_worktrees():
    out = subprocess.run(
        ["git", "worktree", "list", "--porcelain"], capture_output=True, text=True, check=True
    ).stdout
    return {line.split(" ", 1)[1] for line in out.splitlines() if line.startswith("worktree ")}


def live_worktree(epic, paths):
    """The branch of the epic's worktree if its notes record one that still exists."""
    notes = epic.get("notes") or ""
    branch = None
    for line in notes.splitlines():
        m = re.search(r"worktree: (\S+) at (\S+)", line)
        if m and m.group(2) in paths:
            branch = m.group(1)
        if branch and f"retired worktree {branch}" in line:
            branch = None
    return branch


def last_reason(bead):
    lines = [line.strip() for line in (bead.get("notes") or "").splitlines() if line.strip()]
    return lines[-1] if lines else ""


def open_questions(spec_dir):
    found = {}
    for path in sorted(spec_dir.glob("*.md")):
        text = path.read_text()
        m = re.search(r"^## \d+\. Open questions\n(.*?)(?=^## |\Z)", text, re.M | re.S)
        if not m:
            continue
        items = re.findall(r"^(\d+)\. (?!~~)\*\*(.+?)\*\*", m.group(1), re.M)
        if items:
            found[path.name] = items
    return found


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--spec-dir", default="docs/specs", help="relative to the worktree root")
    args = parser.parse_args()
    root = Path(
        subprocess.run(
            ["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True, check=True
        ).stdout.strip()
    )
    paths = live_worktrees()

    print("== 0. Spec updates requested ==")
    updates = [
        b
        for b in bd("list", "--status", "open,in_progress")
        if "spec:update" in (b.get("labels") or []) or b["title"].lower().startswith("spec:")
    ]
    for bead in sorted(updates, key=lambda b: (b["priority"], b["id"])):
        print(f"  P{bead['priority']} {bead['id']:<13} {bead['title']}")
    if not updates:
        print("  (nothing)")
    print()

    labeled = bd("list", "--label-any", ",".join(SPEC_LABELS), "--status", "open")
    rows = []
    for bead in labeled:
        full = show(bead["id"])
        deps = [d for d in full.get("dependencies") or [] if d["id"] != full.get("parent")]
        # Next in line: every dependency is closed, or ready (no maturity label) and so
        # buildable now. Specify these first, or a worktree runs out of work.
        next_in_line = all(d.get("status") == "closed" or not maturity(d) for d in deps)
        parent = show(full["parent"]) if full.get("parent") else None
        active = bool(parent and live_worktree(parent, paths))  # a worktree is building its epic
        rows.append((full, next_in_line, active, deps))
    rows.sort(
        key=lambda r: (
            not r[2],  # epic being built right now
            not r[1],  # next in line
            maturity(r[0]) != "draft",  # drafts before directional
            r[0]["priority"],
            r[0]["id"],
        )
    )

    print("== 1. Spec next (open, not deferred) ==")
    for bead, next_in_line, active, deps in rows:
        tags = [maturity(bead)]
        if active:
            tags.append("epic active")
        if next_in_line:
            tags.append("next in line")
        else:
            waiting = [d["id"] for d in deps if d.get("status") != "closed" and maturity(d)]
            tags.append("after " + ", ".join(waiting))
        print(f"  P{bead['priority']} {bead['id']:<13} {bead['title']}")
        print(f"      [{'; '.join(tags)}]  {bead.get('spec_id') or ''}")
    if not rows:
        print("  (nothing)")

    print("\n== 2. Active work (live worktree) ==")
    any_active = False
    for bead in bd("list", "--status", "open,in_progress"):
        full = show(bead["id"])
        branch = live_worktree(full, paths)
        if not branch:
            continue
        any_active = True
        children = bd("list", "--parent", bead["id"], "--status", "open,in_progress")
        ready = [c for c in children if not maturity(c)]
        print(f"  {bead['id']} ({branch}): {len(ready)} ready child(ren) left")
        if len(ready) <= 1:
            print("      running low: specify its next draft child, if it has one")
    if not any_active:
        print("  (none recorded)")

    print("\n== 3. Icebox (deferred) ==")
    deferred = sorted(bd("list", "--status", "deferred"), key=lambda b: (b["priority"], b["id"]))
    for bead in deferred:
        full = show(bead["id"])
        m = maturity(full) or "no spec work"
        print(f"  P{bead['priority']} {bead['id']:<13} {bead['title']}  [{m}]")
        reason = last_reason(full)
        if reason:
            print(f"      {reason[:110]}")
    if not deferred:
        print("  (nothing)")

    print("\n== 4. Open questions in specs ==")
    questions = open_questions(root / args.spec_dir)
    for name, items in questions.items():
        print(f"  {name}")
        for number, title in items:
            print(f"      {number}. {title}")
    if not questions:
        print("  (none)")


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as e:
        sys.exit(f"{' '.join(e.cmd)} failed: {e.stderr.strip()}")
