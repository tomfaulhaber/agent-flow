---
name: spec-sync
description: Checkpoint the specs branch. Commit pending spec work, rebase the specs branch onto main, then fast-forward main to it, so specs land on main for implementation and code changes reach the spec branch.
argument-hint: "[commit message for pending spec changes]"
disable-model-invocation: true
---

# spec-sync

The specs branch exists only for writing and revising specs while implementation happens on
other branches. This skill makes a checkpoint: the spec work goes onto `main`, and `main` comes
back into the specs branch, in one step.

Read `.flow/config.toml` first: `main_branch` (called `main` below), `specs_branch` (called
`specs` below; if it's empty, the project has no specs branch and this skill doesn't apply),
`spec_dir`, and `spec_paths`, the paths a specs branch may change (default `docs/` and
`.claude/`).

When the user invokes this skill, that is their authority to commit on `specs` and to advance
`main`. Don't ask again. Do stop and report when any guard below fails.

This skill is **local only**. It never pushes, pulls or fetches. Publishing `main` is the
user's call, made separately. Beads needs no sync between worktrees, because every worktree
shares one beads DB (`bd where`). Pushing beads to the remote (`bd dolt push`) is likewise only
done when the user asks.

## Steps

1. **Preconditions.**
   - The current branch is `specs`.
   - Find the worktree that has `main` checked out:
     `git worktree list --porcelain`, the `worktree` line whose `branch` is `refs/heads/main`.
     Call it `$MAIN`.
   - Neither worktree has a rebase, merge or cherry-pick in progress. Run `git status` in both.

2. **Commit pending spec work.** Skip this step if `git status --porcelain` is empty.
   - Every changed path must be under `spec_paths`. Otherwise stop, list the paths, and ask
     the user.
   - Use `$ARGUMENTS` as the commit message if given. Otherwise write a short message that
     summarizes what changed in the specs, e.g. `specs: categorization draft; flow viz note`.
     Mention bead ids if the change relates to them.
   - End the message with the attribution trailer from the current instructions.
   - `git add -A <spec_paths> && git commit`.

3. **Guard the diff against main.**
   `git diff --name-only main...specs` must list only paths under `spec_paths`. If it lists
   anything else, stop and report it. This guarantees that the later fast-forward of `main`
   changes no code, which matters because `$MAIN` may run a live server against real data.

4. **Rebase specs onto main.** Note `OLD_BASE=$(git merge-base main specs)`, then run
   `git rebase main`.
   - If a conflict arises, it is usually in a spec that an implementation branch also edited.
     Feature worktrees update their own epic's spec as they iterate, so this is expected, not a
     violation.
   - When resolving, treat main's edits as *what was built, or decided while building*, and
     the spec branch's edits as *what is planned*. Keep both. Where they truly contradict, keep
     main's statement and reword the planned part as future. Where it's unclear which is
     newer, ask.
   - Show the user each resolution. If the right resolution is unclear, run `git rebase --abort`
     and ask.

5. **Fast-forward main.** Note `OLD_MAIN=$(git rev-parse main)`, then run
   `git -C "$MAIN" merge --ff-only specs`.
   - If this fails because `$MAIN` has uncommitted changes to the same files, stop and report.
     Never stash, reset or commit in `$MAIN`.

6. **Review what came in from main.** Run
   `git log --oneline $OLD_BASE..main -- . <one ':!<path>' per spec_paths entry>`: the code
   commits that the rebase pulled in. The pathspec drops this branch's own spec commits, which
   are on `main` too after step 5. Skim the commit messages and bead ids against `spec_dir`.
   Also read any spec changes that came from main: `git diff $OLD_BASE $OLD_MAIN -- <spec_dir>`.
   - Flag specs that implementation may have overtaken: a bead was closed, or behavior a spec
     describes as future now exists.
   - Suggest edits, but don't make them in this run.

7. **Report.**
   - The spec commits now on `main` (`git log --oneline $OLD_MAIN..main`).
   - The code commits that came in.
   - Any flags from step 6.
   - Remind the user that implementation branches pick up the new specs when they next rebase
     onto `main`.
   - How far `main` is from its upstream: `git -C "$MAIN" status -sb | head -1` (e.g. `ahead
     2`). That's information only. Don't push.
