# agent-flow

A worktree-per-epic workflow for directing several Claude Code agents on one repo at once:
**herdr** workspaces, **beads** issues, maturity-tagged **specs**, and fast-forward-only
landing onto a `main` that may hold real data.

The workflow itself is described in [`plugins/flow/WORKFLOW.md`](plugins/flow/WORKFLOW.md).

## Requirements

agent-flow is glue around three tools, and needs all of them:

- [**herdr**](https://herdr.dev): terminal workspace manager for coding agents. One workspace
  per worktree.
- [**herdr-plus**](https://github.com/cloudmanic/herdr-plus): herdr plugin whose worktree
  auto-layout opens the "agent" and "terminal" tabs. `install.sh` installs it.
- [**beads**](https://github.com/gastownhall/beads) (`bd`): the issue tracker, shared by every
  worktree.

Plus [Claude Code](https://claude.com/claude-code), git, jq and python3.

## What's here

| path | what |
|---|---|
| `plugins/flow/` | Claude Code plugin `flow`: skills `/flow:kickoff`, `/flow:land`, `/flow:retire`, `/flow:rekick`, `/flow:spec-sync`, `/flow:spec-backlog`, `/flow:flow-init`, plus a SessionStart primer that tells each agent its worktree role and the rules |
| `.claude-plugin/marketplace.json` | makes this repo a plugin marketplace (`agent-flow`) |
| `herdr/worktree-layout.toml` | herdr-plus wildcard layout: "agent" tab runs `claude`, "terminal" tab runs `flow-setup` |
| `bin/flow-setup` | runs the repo's `.flow/setup` (called by the terminal tab) |
| `bin/bdm` | `bd list` with a spec-maturity column |
| `install.sh` | per-machine setup |

Everything project-specific lives in the project, in `.flow/` (see "The `.flow/` contract" in
`WORKFLOW.md`). The skills are generic and read it.

## New machine

```bash
git clone https://github.com/tomfaulhaber/agent-flow ~/src/agent-flow
~/src/agent-flow/install.sh --check   # see what it would do
~/src/agent-flow/install.sh
```

It checks for git, jq, python3, claude, herdr and bd (and tells you how to install what's
missing). Then it installs herdr's Claude integration and the herdr-plus plugin, links the
wildcard worktree layout into herdr-plus's config, links `bin/` into `~/.local/bin`, and adds
this repo as a Claude Code marketplace and installs `flow@agent-flow`. Re-run it after pulling.

Then, for each project:

```bash
git clone <project> ~/src/<project> && cd ~/src/<project>
bd bootstrap          # beads DB from the remote's refs/dolt/data
.flow/setup           # deps; copy any real data over by hand (it is never in git)
```

and open the main checkout in herdr.

## New project

In its main checkout, run `/flow:flow-init`. It scaffolds `.flow/` from the project's own
build and test commands, offers a specs README, checks beads, and can register the plugin in
`.claude/settings.json` so collaborators' clones prompt for it.

## Updating

Edit the skills here, commit, then `claude plugin marketplace update agent-flow` (or re-run
`install.sh`) and restart Claude sessions. Bump `version` in
`plugins/flow/.claude-plugin/plugin.json` when the change matters to other machines.

## License

MIT. See [LICENSE](LICENSE).
