#!/usr/bin/env bash
# Set this machine up for the flow workflow. Idempotent: safe to re-run after a pull.
#
#   ./install.sh            check tools, wire herdr + herdr-plus, link bin/, install the plugin
#   ./install.sh --check    report only; change nothing
#
# Env: BIN_DIR (default ~/.local/bin) for the bdm / flow-setup links.
set -euo pipefail

KIT=$(cd "$(dirname "$0")" && pwd -P)
BIN_DIR=${BIN_DIR:-$HOME/.local/bin}
CHECK=0
[ "${1:-}" = "--check" ] && CHECK=1

ok()   { printf '  \033[32mok\033[0m    %s\n' "$*"; }
todo() { printf '  \033[33mtodo\033[0m  %s\n' "$*"; }
bad()  { printf '  \033[31mmiss\033[0m  %s\n' "$*"; MISSING=1; }
run()  { if [ $CHECK = 1 ]; then todo "would run: $*"; else "$@"; fi; }
MISSING=0

echo "== tools"
need() { # name, install hint
  if command -v "$1" >/dev/null; then ok "$1 ($(command -v "$1"))"; else bad "$1: $2"; fi
}
need git     "install git (Xcode CLT: xcode-select --install; Linux: your package manager)"
need jq      "brew install jq / apt install jq"
need python3 "brew install python / apt install python3"
need claude  "curl -fsSL https://claude.ai/install.sh | bash"
need herdr   "see https://herdr.dev"
need bd      "beads: see https://github.com/gastownhall/beads#installation"
for t in uv gh node; do command -v $t >/dev/null && ok "$t (optional)" || todo "$t not found (optional; projects may need it)"; done
if [ $MISSING = 1 ]; then
  echo "Install the missing tools above, then re-run." >&2
  exit 1
fi

echo "== herdr"
# Capture, then grep: `cmd | grep -q` under pipefail fails when grep exits early (SIGPIPE).
integrations=$(herdr integration status 2>&1 || true)
if grep -q '^claude: current' <<<"$integrations"; then
  ok "herdr Claude integration"
else
  run herdr integration install claude
fi
plugins=$(herdr plugin list 2>&1 || true)
if grep -q 'cloudmanic.herdr-plus' <<<"$plugins"; then
  ok "herdr-plus plugin"
else
  run herdr plugin install cloudmanic/herdr-plus --yes
fi
LAYOUTS="$(herdr plugin config-dir cloudmanic.herdr-plus 2>/dev/null)/worktrees"
if [ "$LAYOUTS" = "/worktrees" ]; then
  todo "herdr-plus config dir unknown (is the herdr server running?); re-run once it is"
else
  target="$LAYOUTS/flow.toml"
  if [ "$(readlink "$target" 2>/dev/null)" = "$KIT/herdr/worktree-layout.toml" ]; then
    ok "wildcard worktree layout ($target)"
  else
    [ -d "$LAYOUTS" ] || run mkdir -p "$LAYOUTS"
    run ln -sfn "$KIT/herdr/worktree-layout.toml" "$target"
  fi
  # A repo-specific layout beats the wildcard; flag them so they don't silently skip .flow/setup.
  for f in "$LAYOUTS"/*.toml; do
    [ -e "$f" ] && [ "$f" != "$target" ] || continue
    todo "repo-specific layout overrides flow's: $f (delete it if that repo has .flow/setup)"
  done
fi

echo "== bin ($BIN_DIR)"
[ -d "$BIN_DIR" ] || run mkdir -p "$BIN_DIR"
for f in "$KIT"/bin/*; do
  link="$BIN_DIR/$(basename "$f")"
  if [ "$(readlink "$link" 2>/dev/null)" = "$f" ]; then ok "$(basename "$f")"; else run ln -sfn "$f" "$link"; fi
done
case ":$PATH:" in *":$BIN_DIR:"*) ;; *) todo "$BIN_DIR is not on PATH (herdr tabs need flow-setup on it)";; esac

echo "== Claude Code plugin"
marketplaces=$(claude plugin marketplace list 2>&1 || true)
if grep -q 'agent-flow' <<<"$marketplaces"; then
  ok "marketplace agent-flow"
  run claude plugin marketplace update agent-flow
else
  # From this checkout, so local edits are picked up by `marketplace update`.
  run claude plugin marketplace add "$KIT"
fi
cplugins=$(claude plugin list 2>&1 || true)
if grep -q 'flow@agent-flow' <<<"$cplugins"; then
  ok "plugin flow@agent-flow"
else
  run claude plugin install flow@agent-flow
fi

echo
echo "Done. In each project's clone on this machine:"
echo "  bd bootstrap        # restore the beads DB from the git remote"
echo "  .flow/setup         # in the main checkout: deps (real data is never in git; copy it over)"
echo "and open the main checkout in herdr. New project? Run /flow:flow-init in it."
