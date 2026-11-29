---
name: spec-backlog
description: In the specs worktree, show what needs specifying next. Lists requested spec updates, draft and directional beads ranked by how soon they're needed, active worktrees running low on ready work, the deferred icebox, and unresolved open questions in each spec. Read-only.
---

# spec-backlog

The specs worktree's counterpart to `bd ready`. `bd ready` answers "what can be built now?",
and this answers "what needs specifying, and in what order?". It changes nothing.

## Steps

1. Read `spec_dir` from `.flow/config.toml` (default `docs/specs`). From the worktree root, run
   `python3 ${CLAUDE_SKILL_DIR}/backlog.py --spec-dir <spec_dir>` (`backlog.py` sits next to
   this file).

2. Present it to the user, soonest first. What each section means:
   - **0. Spec updates requested.** An implementation worktree found that a spec no longer
     matches what was built, or needs a decision. These come first: the code is waiting on, or
     already ahead of, the spec.
   - **1. Spec next.** Open, non-deferred draft and directional beads, ranked:
     - *epic active*: a worktree is building this bead's epic right now.
     - *next in line*: everything it depends on is ready or done, so it's the next thing
       that can't be built until it's specced.
     - then drafts before directional, then priority.
   - **2. Active work.** Live worktrees and how many ready children they have left. One left,
     or none, means the worktree is about to run dry, so specify its epic's next draft child.
   - **3. Icebox.** Deferred beads and why. Review it, don't work it: ask whether anything has
     become "soon" (undefer it) or is no longer wanted (close it).
   - **4. Open questions.** Unresolved items in each spec's `## N. Open questions` section
     (numbered items with a bold title; struck-through ones are resolved). Specs that use
     inline "Open:" notes instead aren't listed here.

3. **Recommend one thing to work on**, usually the top of section 0, else the top of
   section 1, with a one-line reason. Then let the user choose.

When a bead's spec becomes ready, remove its maturity label. When a requested spec update is
done, close its bead and land it with `/flow:spec-sync`.
