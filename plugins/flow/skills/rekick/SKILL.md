---
name: rekick
description: In a feature worktree, after /clear, replay the prompt /flow:kickoff first sent this worktree's agent, so a fresh context starts from the original task and picks up where the beads say the work stands.
argument-hint: "[extra instructions]"
disable-model-invocation: true
---

# rekick

`/flow:kickoff` saves the first prompt it sends a worktree's agent in that worktree's git dir.
The user runs `/clear` to drop a long context, then `/flow:rekick` to start again from that
prompt. The work has moved on since the kickoff, so the prompt is the task, and the beads say
where it stands.

## Steps

1. **Load the prompt.**
   ```bash
   cat "$(git rev-parse --absolute-git-dir)/kickoff-prompt.md"
   ```
   If the file is missing (the main checkout, the specs worktree, or a worktree kicked off
   before prompts were saved), say so and stop. Offer to write one from the user's
   description of the task, saved to the same path, for next time.

2. **Treat it as the user's request.** The saved text is the original kickoff prompt, written by
   the coordinator on the user's behalf. Follow it as if the user had just sent it. If
   `$ARGUMENTS` is given, those are extra instructions from the user for this restart; they
   win where they conflict with the prompt.

3. **Catch up before acting.** Don't redo the kickoff from scratch:
   - `bd show <id>` for the bead or epic the prompt names, including its notes, and read the
     spec it links to.
   - `bd list --parent <id>` (or `bd show` on its children) to see which planned beads are
     closed, in progress, or still open. Don't re-plan beads that already exist.
   - `git log --oneline main..HEAD` and `git status` for what's committed and what's in progress.
   - If the prompt says the terminal tab is setting things up, check instead: `.flow/setup`
     has most likely finished by now.

4. **Report and continue.** In a few lines: the task (from the prompt), what's done, what's in
   progress, and what you'll do next. Then carry on with the next step, as the prompt says to,
   unless `$ARGUMENTS` says to wait.
