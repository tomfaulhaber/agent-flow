#!/usr/bin/env bash
# SessionStart primer for repos that use flow (they have .flow/config.toml).
# Prints, as session context, which worktree role this session is in and the rules for it.
# Silent everywhere else.
set -u

root=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
config="$root/.flow/config.toml"
[ -f "$config" ] || exit 0

# Minimal reader for `key = "value"` lines; good enough for the flat config flow uses.
get() {
  local v
  v=$(sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*\"\([^\"]*\)\".*/\1/p" "$config" | head -1)
  printf '%s' "${v:-$2}"
}

main_branch=$(get main_branch main)
specs_branch=$(get specs_branch specs)
name=$(get name "$(basename "$root")")
common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
main_checkout=$(cd "$common/.." && pwd -P)
branch=$(git branch --show-current 2>/dev/null)

if [ "$(cd "$root" && pwd -P)" = "$main_checkout" ]; then
  role="COORDINATOR (the main checkout, branch $branch)"
  rules="- Don't write feature code here. Triage beads, start worktrees (/flow:kickoff <bead>), retire
  them (/flow:retire <branch>), and make small tooling or doc changes the user asks for.
- The main checkout is effectively production: it may hold real data and a live dev server the
  user runs with auto-reload. Whatever is saved here may run immediately."
elif [ -n "$specs_branch" ] && [ "$branch" = "$specs_branch" ]; then
  role="SPECS worktree (branch $branch)"
  rules="- Write and revise specs while features run elsewhere. Change only spec paths (see
  spec_paths in .flow/config.toml). /flow:spec-backlog says what to spec next; /flow:spec-sync
  lands the work on $main_branch."
else
  role="FEATURE worktree (branch $branch)"
  rules="- Build and test here, against this worktree's own throwaway data (set up by .flow/setup).
- Update this epic's spec as the work iterates; the spec lands with the code.
- Work straight through the kicked-off scope, bead after bead. Landable slices are not stopping
  points: the user runs /flow:land whenever they choose. Give short progress lines. Stop only
  for a decision that is genuinely the user's, a real blocker, or when the scope is done.
- After /clear, /flow:rekick replays the kickoff prompt and catches up from the beads."
fi

cat <<EOF
[flow] Project $name uses the flow worktree workflow (agent-flow plugin). This session: $role.
$rules
- Work only in this worktree. Don't read or write other worktrees' files.
- All worktrees share one beads DB. Record progress on the bead or epic
  (bd update <id> --append-notes), never as a bd memory or "resume point": memories are shown
  to every worktree and are for facts true from anywhere.
- Commits land on $main_branch by fast-forward only, never merge commits. Landing is local: never
  push, pull or run bd dolt push unless the user asks.
- Project-specific steps for each skill are in .flow/notes.md.
EOF
