---
name: kickoff
description: From the main checkout, start work on a bead in its own herdr worktree. Creates the worktree and workspace (the herdr-plus layout adds "agent" and "terminal" tabs and runs .flow/setup), claims the bead, and sends the new agent its first prompt.
argument-hint: "<bead-id> [branch-name]"
disable-model-invocation: true
---

# kickoff

The main checkout is the coordinator. It may hold real data and a live dev server, and feature
code never gets written there. Each feature or epic gets its own worktree, branched from the
main branch. This skill creates one.

Read `.flow/config.toml` first (`main_branch`, default `main`; `spec_dir`). Below, `main` means
that branch. Also read the `## kickoff` section of `.flow/notes.md`, if there is one. It adds
project-specific lines to the prompt in step 7, and where it conflicts with these steps, it wins.

When the user invokes this skill, that is their authority to create the worktree and branch,
claim the bead and prompt the new agent. Don't ask again. Do stop and report when a guard
below fails.

## Steps

1. **Preconditions.**
   - `$ARGUMENTS` names a bead id, optionally followed by a branch name. With no bead id, run
     `bd ready` and ask which one.
   - The current worktree is the main checkout. `git rev-parse --show-toplevel` must equal the
     parent of `git rev-parse --path-format=absolute --git-common-dir`, and the branch must be
     `main`. Otherwise stop: `herdr worktree create` only works from the repo's main workspace.
   - `bd show <id>`. Stop and report if any of these hold:
     - it is closed or deferred (offer `bd undefer <id>` if the user wants to pick it up);
     - it has a **live** worktree: its notes (or its epic's notes) record
       `worktree: <branch> at <path>` with no later `retired worktree <branch>` line, and
       `git worktree list` still shows that path. A note for a worktree that's gone isn't a
       blocker. Mention it and carry on.
     - **nothing in it is ready to build** (`${CLAUDE_SKILL_DIR}/../../WORKFLOW.md`, "Spec maturity"):
       - **A bead without children:** it carries a `spec:directional` or `spec:draft` label.
       - **An epic:** none of its open, non-deferred children is free of those labels.

       Offer to kick it off anyway only if the user wants to spike it.
   - **For an epic, list its ready children:** open, not deferred, no maturity label. These are
     the worktree's **scope**. Its draft, directional and deferred children are the tail, and
     stay out of scope.

2. **Size it.** Use one worktree per epic or feature, not one per small task. If the bead is a
   child of an epic, say so and suggest kicking off the epic instead. Continue with the bead
   the user named unless they change it.

3. **Branch name.** Use the given name, or a short kebab-case slug of the bead's title, 2-4
   words (e.g. `credit-cards`, `net-worth`). It must not already exist:
   `git rev-parse --verify --quiet refs/heads/<branch>` prints nothing.

4. **Find the main workspace.**
   ```bash
   WS=$(herdr workspace list | jq -r --arg p "$(git rev-parse --show-toplevel)" \
     '.result.workspaces[] | select(.worktree.checkout_path == $p and (.worktree.is_linked_worktree | not)) | .workspace_id')
   ```
   If that is empty, stop: the main checkout isn't open in herdr.

5. **Create the worktree.**
   `herdr worktree create --workspace "$WS" --branch <branch> --base main --label <branch> --no-focus`.
   - Keep the JSON it prints. `.result.root_pane.pane_id` is the pane of the "agent" tab (the
     layout reuses the root tab), and `.result.worktree.path` is the checkout path.
   - The herdr-plus layout that agent-flow's `install.sh` installs starts `claude` in "agent".
     In "terminal" it runs `flow-setup`, which runs the repo's `.flow/setup`.
   - Check that a layout fired: `herdr plugin log list --plugin cloudmanic.herdr-plus` shows
     `applied worktree layout`. If it didn't, report it and stop. The machine probably hasn't
     run agent-flow's `install.sh`.

6. **Claim and record.**
   - `bd update <id> --claim`.
   - Record where the work lives on the bead, or on its epic if it has one:
     `bd update <id> --append-notes "worktree: <branch> at <path> (kicked off <date>)"`.
   - Don't write a bd memory: memories are shared by every worktree.

7. **Prompt the agent.**
   - Wait for Claude to be ready: `herdr agent wait <pane> --until idle --timeout 90000`.
   - Then `herdr agent prompt <pane> "<prompt>"`, without `--wait`. The prompt says:
     - You are working on `<id>` (<title>) in the `<branch>` worktree, branched from `main`.
     - First run `bd show <id>`, and read the spec it links to (in `spec_dir`).
     - The terminal tab is running `.flow/setup` for this worktree, plus the project's lines
       from `.flow/notes.md` `## kickoff` (e.g. how to serve it, what data it has).
     - For an epic: your scope is its ready children, `<child ids>`. Work in their dependency
       order. Don't build the draft, directional or deferred children, even when one seems
       small, unless the user decides to firm one up with you.
     - The spec is yours to update as the work iterates. If something was built differently
       or needs a decision, raise the decision with the user. Then update the spec on this
       branch (the maturity line, the specs README table and the bead labels too, if maturity
       changes), and it lands with the code. File a `spec:update` bead for the specs worktree
       only for another epic's spec or a larger rework.
     - Plan the work as beads under `<id>` before writing code, then work straight through the
       scope. The user lands slices with `/flow:land` whenever they choose; that is not a
       reason to stop and ask.
   - **Save the prompt** before sending it, so `/flow:rekick` can replay it after a `/clear`.
     Write the exact text to `kickoff-prompt.md` in the worktree's own git dir:
     `"$(git -C <path> rev-parse --absolute-git-dir)/kickoff-prompt.md"`. It's outside the
     working tree, so it's never committed, and `git worktree remove` deletes it when the
     worktree is retired.
   - If the wait times out, give the user the prompt text to paste into the "agent" tab.

8. **Report.** The branch, the worktree path, the workspace label, the bead claimed, and that
   the agent has been prompted. For an epic, also report the scope (the ready children) and
   the tail left out. Mention `herdr workspace focus <workspace-id>` to switch to it.
