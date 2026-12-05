# agent-flow

A workflow for directing several Claude Code agents on one repo at once, without them stepping
on each other or on your real data:

- each epic gets its own **git worktree**, opened as its own **herdr** workspace, with an agent
  tab and a terminal tab;
- **beads** tracks the work, shared by every worktree;
- **specs** carry a maturity level (directional, draft, ready, built) that decides what's ready
  to build;
- finished work lands on `main` by **fast-forward only**, after the project's quality gates
  pass.

You drive it from a handful of slash commands: `/flow:kickoff`, `/flow:land`, `/flow:retire`,
and a few more. **The workflow itself is described in
[`plugins/flow/WORKFLOW.md`](plugins/flow/WORKFLOW.md). Read that first** to see whether it fits
how you work. This README covers installing it.

## Getting started

### 1. Install the tools

agent-flow is glue around these, and needs all of them:

| tool | what it's for | install |
|---|---|---|
| [Claude Code](https://claude.com/claude-code) | the agents | `curl -fsSL https://claude.ai/install.sh \| bash` |
| [herdr](https://herdr.dev) | terminal workspace manager for coding agents; one workspace per worktree | see [herdr.dev](https://herdr.dev) |
| [beads](https://github.com/gastownhall/beads) (`bd`) | issue tracker, shared by every worktree | see the beads README |
| git, jq, python3 | used by the scripts and skills | your package manager (`brew install jq`, ...) |

The [herdr-plus](https://github.com/cloudmanic/herdr-plus) plugin is needed too. It opens the
agent and terminal tabs in each new worktree, and step 2 installs it for you.

Developed on macOS. It should work on Linux, but that hasn't been tested yet.

### 2. Set up your machine (once per machine)

Have herdr running (`herdr`) while you install. If the installer can't find herdr-plus's
config directory, it says so; re-run it once herdr is up. Then:

```bash
git clone https://github.com/tomfaulhaber/agent-flow ~/src/agent-flow
~/src/agent-flow/install.sh --check   # shows what it would do; changes nothing
~/src/agent-flow/install.sh
```

It's safe to re-run. It:

- checks for the tools above, and tells you how to install any that are missing;
- installs herdr's Claude integration and the herdr-plus plugin;
- links a worktree layout into herdr-plus. Every new worktree then opens with an "agent" tab
  running `claude`, and a "terminal" tab that runs the repo's `.flow/setup`;
- links `flow-setup` and `bdm` into `~/.local/bin` (make sure that's on your `PATH`);
- adds this clone as a Claude Code plugin marketplace, and installs the `flow` plugin from it.

Restart any Claude Code sessions that are already open, so they pick up the plugin.

You can install just the Claude Code plugin from inside Claude:
`/plugin install flow --marketplace tomfaulhaber/agent-flow`. That gives you the slash
commands, but not the herdr layout or `flow-setup`, so new worktrees won't get their tabs or
setup. Use `install.sh` unless you only want to read the skills.

### 3. Add flow to a project (once per project)

In the project's main checkout (the original clone, on `main`, not a worktree):

It needs to be open as a herdr workspace, since `/flow:kickoff` creates new worktrees from
it. If herdr isn't running yet, start it in the project directory and it opens the project as a
workspace:

```bash
cd ~/src/myproject
herdr
```

In that workspace, start `claude` and run:

```
/flow:flow-init
```

`flow-init` reads the project's build files and README, then writes a `.flow/` directory for
you to review:

| file | what it is |
|---|---|
| `.flow/config.toml` | branch names, where specs live, files that must never be committed |
| `.flow/setup` | prepares a new worktree: install dependencies, copy dev data, ... |
| `.flow/gates` | every quality gate (tests, lint, format) that must pass before landing |
| `.flow/teardown` | cleans up a worktree's throwaway data when it's retired |
| `.flow/notes.md` | project-specific steps for the skills (e.g. running migrations at landing) |

It also offers to set up beads (`bd init`) and a specs README, and to register the plugin in
`.claude/settings.json`, so anyone who clones the project gets asked to install it. Commit
`.flow/` along with those changes.

### 4. First run-through

1. **Plan.** Create work in beads: `bd create --title="..." --type=epic`, plus child beads under
   it (`--parent <epic-id>`). Write its spec in `docs/specs/` if you use specs.
2. **Kick off.** In the main checkout's Claude session: `/flow:kickoff <epic-id>`. A new herdr
   workspace opens on a fresh branch. Its terminal tab runs `.flow/setup`, and its agent tab
   gets a prompt naming the epic and its scope. Switch to that workspace and watch it work.
3. **Land.** When a slice is done, in the feature worktree's Claude session: `/flow:land`. It
   rebases onto `main`, runs `.flow/gates`, and fast-forwards `main`. Repeat as often as you
   like.
4. **Retire.** When the epic is done (or paused), back in the main checkout: `/flow:retire <branch>`.
   It removes the worktree, its workspace and its branch, and closes or releases the epic.

Run several kickoffs at once. That's the point.

## Joining a project that already uses flow

If a project already has `.flow/`, do step 2 on your machine, then:

```bash
git clone <project> ~/src/<project> && cd ~/src/<project>
bd bootstrap     # restores the beads DB from the git remote (refs/dolt/data)
.flow/setup      # dependencies; any local data that isn't in git, copy over by hand
```

and open the main checkout in herdr.

## The commands

| command | run it in | what it does |
|---|---|---|
| `/flow:flow-init` | main checkout | set a project up for flow |
| `/flow:kickoff <bead>` | main checkout | new worktree + herdr workspace for an epic, agent prompted |
| `/flow:land` | feature worktree | rebase, run the gates, fast-forward `main` |
| `/flow:rekick` | feature worktree | after `/clear`, replay the kickoff prompt and catch up from the beads |
| `/flow:retire <branch>` | main checkout | remove a landed worktree; close or pause its epic |
| `/flow:spec-backlog` | specs worktree | what needs specifying next |
| `/flow:spec-sync` | specs worktree | land spec work on `main` and bring `main` back |

Each Claude session in a flow project also gets a short primer at startup. It tells the agent
which worktree it's in (coordinator, feature, or specs) and the rules for that role.

`bdm` (on your `PATH` after install) is `bd list` with a spec-maturity column.

## Updating

```bash
git -C ~/src/agent-flow pull
~/src/agent-flow/install.sh
```

Then restart Claude Code sessions.

## What's in this repo

| path | what |
|---|---|
| [`plugins/flow/WORKFLOW.md`](plugins/flow/WORKFLOW.md) | the workflow: roles, lifecycle, spec maturity, the `.flow/` contract |
| `plugins/flow/skills/` | the slash commands, one folder each |
| `plugins/flow/hooks/` | the session primer |
| `.claude-plugin/marketplace.json` | makes this repo a Claude Code plugin marketplace (`agent-flow`) |
| `herdr/worktree-layout.toml` | herdr-plus layout for every worktree: agent tab + terminal tab |
| `bin/flow-setup` | runs the repo's `.flow/setup` (called by the terminal tab) |
| `bin/bdm` | `bd list` with a maturity column |
| `install.sh` | per-machine setup |

To change the workflow, edit the skills here, commit, and re-run `install.sh`. Bump `version`
in `plugins/flow/.claude-plugin/plugin.json` when the change matters to other machines.

## License

MIT. See [LICENSE](LICENSE).
