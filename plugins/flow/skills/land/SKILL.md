---
name: land
description: From a feature worktree, land the branch on main. Rebases onto main, runs the project's quality gates (.flow/gates) and any project-specific checks from .flow/notes.md, then fast-forwards main. Never merge commits.
argument-hint: "[commit message for pending work]"
disable-model-invocation: true
---

# land

Feature branches land on `main` by **fast-forward only**: rebase onto `main` here, verify
here, then move `main` forward. The main checkout is effectively production. It may hold real
data and a live dev server that picks up whatever lands. So everything gets verified in this
worktree, before `main` moves.

Read `.flow/config.toml` first (`main_branch`, default `main`, called `main` below;
`never_commit`; `port_command`). Then read the `## land` section of `.flow/notes.md`, if there
is one. It adds project steps (migrations, live-server checks) at the points named below, and
where it conflicts with these steps, it wins.

When the user invokes this skill, that is their authority to commit pending work on this
branch, rebase it, and fast-forward `main`. Don't ask again, except where a step below (or the
notes) says to. Never stash, reset or commit in the main checkout.

Landing is **local only**. It never pushes, pulls or fetches: publishing `main` is the user's
call, made separately. Pushing beads (`bd dolt push`) is likewise only done when the user asks.

## Steps

1. **Preconditions.**
   - This is a linked worktree, not the main checkout, and the branch is not `main`.
   - On the specs branch (`specs_branch`), use `/flow:spec-sync`, not this skill.
   - Find the main checkout: in `git worktree list --porcelain`, the `worktree` line whose
     `branch` is `refs/heads/main`. Call it `$MAIN`.
   - No rebase, merge or cherry-pick is in progress here or in `$MAIN` (`git status`).
   - `$MAIN` has no changes to tracked files (`git -C "$MAIN" status --porcelain --untracked-files=no`
     is empty). If it does, stop and list them. Someone is working on `main` directly, and the
     user decides what happens to that work.

2. **Commit pending work.** Skip if `git status --porcelain` is empty. Otherwise:
   - Show the user the changed paths.
   - Make sure nothing matching `never_commit` is included, nor anything else that looks like
     real data.
   - Commit with `$ARGUMENTS` as the message, or a short summary naming the bead ids. End it
     with the attribution trailer from the current instructions.

3. **Rebase onto main.** Note `OLD_MAIN=$(git rev-parse main)`, then `git rebase main`.
   - On conflict: keep both sides' intent. Show the user each resolution. If the right
     resolution is unclear, `git rebase --abort` and ask.
   - The notes may say how to handle conflicts in particular files (e.g. a migration chain).

4. **Project checks.** Run whatever the notes' `## land` section says to run after the rebase
   and before the gates (e.g. new migrations against a fresh copy of real data). If one fails,
   stop. Nothing has reached `main`.

5. **Quality gates.** `.flow/gates` from the worktree root. It must exit 0. Fix failures on this
   branch and re-run. Don't skip gates; if a tool is missing, install it (the notes may say
   how). Report the pass and fail counts.

6. **Live server.** If the notes describe a live server in the main checkout, check it as they
   say. If the landing will break it until the user acts (e.g. a pending migration), tell the
   user and ask before fast-forwarding: land now and act right after, or wait. Never run
   anything against the main checkout's real data yourself.

7. **Fast-forward main.** `git -C "$MAIN" merge --ff-only <branch>`.
   - If it fails, stop and report. That usually means `main` moved during the run: re-run
     `/flow:land`.
   - Never fall back to a merge commit.

8. **Beads.**
   - Close beads that this landing finishes, if the user hasn't already.
   - Append a line to the epic's notes: `landed <short-sha> on main <date>: <summary>`.
   - Run `bd ready` to see what this unblocked.

9. **Report.**
   - The commits now on `main`: `git log --oneline $OLD_MAIN..main`.
   - Gate results, and the project checks' results.
   - Anything the user still has to do in `$MAIN` (from step 6).
   - Beads closed.
   - Other worktrees pick these commits up when they next rebase onto `main`; the specs
     worktree does so on its next `/flow:spec-sync`.
   - How far `main` is from its upstream: `git -C "$MAIN" status -sb | head -1`. That's
     information only. Don't push.
   - If the epic is done, suggest `/flow:retire <branch>` from the main checkout. Otherwise
     this worktree keeps going on the same branch.
