---
name: flow-init
description: Set a repo up for the flow workflow. Scaffolds .flow/ (config, setup, gates, teardown, notes) from what the repo already uses, plus a specs README, and checks beads is initialized.
disable-model-invocation: true
---

# flow-init

Adopt the flow workflow (`${CLAUDE_SKILL_DIR}/../../WORKFLOW.md`) in the current repo. Run it in
the repo's main checkout. Templates are in `${CLAUDE_SKILL_DIR}/templates/`.

## Steps

1. **Check.** This is the main checkout of a git repo. If `.flow/config.toml` already exists,
   show it and ask what to change instead of overwriting.

2. **Learn the project.** Read the README, CLAUDE.md/AGENTS.md, and the build files (e.g.
   `pyproject.toml`, `package.json`, `Makefile`, `Cargo.toml`, `go.mod`). Find:
   - the dependency install command, the test, lint and format commands;
   - local data a worktree should get a throwaway copy of (a dev DB, uploads), and how;
   - a dev server and how its port is chosen;
   - where specs live, if anywhere (default `docs/specs`).

3. **Scaffold `.flow/`** from the templates, filled in with what you found:
   - `config.toml`; `setup`, `gates` and `teardown` (make them executable with `chmod +x`);
     and `notes.md`, with only the sections that have something project-specific to say.
   - `setup` must be idempotent and safe in the main checkout. It runs every time a worktree's
     terminal tab opens, including in the main checkout, where it must never overwrite real
     data.
   - Show the user each file and confirm anything you guessed.

4. **Specs.** If `spec_dir` has no README, offer to create one from `templates/specs-README.md`.

5. **Beads.** If `bd where` fails, offer `bd init`. If the repo has a remote, mention that
   `bd bootstrap` restores the beads DB on another machine's fresh clone.

6. **Claude settings.** Offer to add the plugin to `.claude/settings.json`, so a fresh clone
   prompts for it:
   ```json
   "extraKnownMarketplaces": { "agent-flow": { "source": { "source": "github", "repo": "<owner>/agent-flow" } } },
   "enabledPlugins": { "flow@agent-flow": true }
   ```
   Ask the user for `<owner>/agent-flow` if it isn't obvious from
   `claude plugin marketplace list`.

7. **CLAUDE.md.** Offer to add a short "Worktree workflow" section pointing at `/flow:*` and
   `.flow/`. Don't copy `WORKFLOW.md` into it: the plugin's session primer covers the rules.

8. **Report.** The files created, what's left for the user (e.g. commit, `install.sh` on other
   machines), and how to start: `/flow:kickoff <bead>`.
