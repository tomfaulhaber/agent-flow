# The flow workflow

One person directing several coding agents on one repo, in parallel, without them stepping on
each other or on real data. The tools:

- **git worktrees**: one checkout per epic, so agents never share a working tree.
- **herdr** (+ the herdr-plus plugin): one workspace per worktree, with an "agent" tab running
  Claude and a "terminal" tab that sets the worktree up.
- **beads (`bd`)**: the issue tracker. One Dolt DB, shared by every worktree, synced to the git
  remote under `refs/dolt/data`.
- **specs** with a maturity level, mirrored by labels on the beads.
- **flow skills** (this plugin): `/flow:kickoff`, `/flow:land`, `/flow:retire`, `/flow:rekick`,
  `/flow:spec-sync`, `/flow:spec-backlog`, `/flow:flow-init`.

## Worktree roles

- **Main checkout** (branch `main`) is the coordinator. It may hold real data, and the user
  often runs a dev server there with auto-reload, so it is effectively production. Don't write
  feature code here. Use it to triage beads, start worktrees (`/flow:kickoff <bead>`), retire
  them (`/flow:retire <branch>`), and make small tooling and doc changes the user asks for.
- **Feature worktrees** (`~/.herdr/worktrees/<repo>/<branch>`): one per epic or feature, made
  by `/flow:kickoff`. The terminal tab runs the repo's `.flow/setup` (dependencies, a throwaway
  copy of the real data, whatever the project needs). Build and test here. A feature worktree
  may update its own epic's spec as it goes, and the spec lands with the code. Land on `main`
  with `/flow:land`: rebase, run the gates (and project checks such as migrations against
  fresh data), then fast-forward `main`. **Fast-forward only, never merge commits.** To
  restart with a fresh context: `/clear`, then `/flow:rekick`.
- **Specs worktree** (branch `specs`, optional): a place to work on specs while features run
  elsewhere. It isn't the only place specs change. It lands via `/flow:spec-sync`, which
  refuses if the branch touches anything outside the spec paths.

Rules every agent gets (the plugin's session primer repeats them):

- Work only in your own worktree. Don't read or write other worktrees' files.
- In a feature worktree, work straight through the kicked-off scope. Landable slices are not
  stopping points; the user runs `/flow:land` whenever they choose. Stop only for a decision
  that is the user's, a real blocker, or when the scope is done.
- All worktrees share one beads DB. Record progress on the bead or epic
  (`bd update <id> --append-notes`), never as a bd memory or a "resume point". Memories are
  shown to every worktree, so they're for facts that are true from anywhere.
- Landing and syncing are local. Never push, pull or `bd dolt push` unless the user asks.
  Pushing is how the user keeps a recoverable copy; see "Backing up, and picking up on another
  machine" in the agent-flow README.

## Lifecycle

```
main checkout                         feature worktree
─────────────                         ────────────────
/flow:kickoff <epic>  ──creates──▶    agent tab: claude, prompted with the scope
                                      terminal tab: .flow/setup
                                      ... plan beads, build, update spec ...
                                      /flow:land   (repeat per slice; main moves forward)
/flow:retire <branch> ◀──when done or paused
```

Bead notes carry the trail: `worktree: <branch> at <path> (kicked off <date>)`,
`landed <sha> on main <date>: ...`, `retired worktree <branch> <date>`.

## Spec maturity

Each spec, and each section within it where they differ, carries a **maturity** level:

- **directional**: intent, constraints and open questions. No design commitments; expect it to
  change.
- **draft**: a design exists, with open questions that need resolving before building.
- **ready**: precise enough to slice into implementation tasks.
- **built**: implemented and landed on `main`, with its beads closed. The spec now describes
  current behavior. Record the date and bead (`built 2026-11-28 (proj-f8f)`). A later change
  is new work: describe it in the spec at its own maturity and file a bead for it.

The beads backlog mirrors this. Each spec has an epic linked with `--spec-id`:

- **An epic is a theme.** It typically has a **ready head** (children specced well enough to
  build) and a **draft or directional tail** (children for later). Work on the head doesn't
  wait for the tail.
- **Maturity labels go on leaf beads**: `spec:directional` or `spec:draft`. A bead loses its
  label, and gets sliced into implementation tasks, once its part of the spec is ready. An
  epic with children carries no label: its children say it.
- **Kicking off.** `/flow:kickoff <epic>` works when at least one open child has no maturity
  label. The worktree's scope is those ready children; the tail is left alone.
- **Pausing.** `/flow:retire` can remove a worktree whose epic still has open children. It
  releases the epic (back to `open`) instead of closing it.
- **Deferring** keeps "later" out of the way: `bd defer <id>` with no date takes a bead out of
  `bd ready` until `bd undefer`. Maturity says how well specced a bead is; deferral says we're
  not looking at it now. Directional children are usually deferred.
- **Spec updates.** A feature worktree iterating on its own epic updates that spec directly.
  It files a `spec:update` bead (title starting "spec:") for the specs worktree only for
  another epic's spec, a larger rework, or something not worth doing now.
- **What to spec next:** `/flow:spec-backlog`. **Maturity at a glance:** `bdm` (`bd list` with
  a maturity column; filters pass through, e.g. `bdm --parent proj-e6g`).

## The `.flow/` contract

A repo opts in with a `.flow/` directory (`/flow:flow-init` scaffolds it):

| file | used by | what it is |
|---|---|---|
| `config.toml` | all skills, primer | `name`, `main_branch`, `specs_branch`, `spec_dir`, `spec_paths`, `never_commit`, `port_command` |
| `setup` | herdr terminal tab (`flow-setup`) | executable, idempotent: prepares a worktree (deps, throwaway data). Runs in the main checkout too, so it must leave real data alone there. |
| `gates` | `/flow:land` | executable: every quality gate; exits non-zero on failure |
| `teardown` | `/flow:retire` | executable, optional: drops the worktree's throwaway data |
| `notes.md` | skills | project-specific steps, under `## kickoff`, `## land`, `## retire` headings. They win over the generic steps. |
