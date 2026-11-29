---
name: retire
description: From the main checkout, retire a feature worktree whose work has landed, whether the epic is finished or just paused. Checks it is fully landed, runs .flow/teardown, closes its herdr workspace, removes the worktree and deletes the branch. An unfinished epic is released, not closed, and its remaining tail can be deferred.
argument-hint: "<branch>"
disable-model-invocation: true
---

# retire

The end of a feature worktree's life, after its work has landed on `main` with `/flow:land`.
Run it from the main checkout, never from inside the worktree being removed.

Read `.flow/config.toml` first (`main_branch`, called `main` below; `specs_branch`;
`port_command`), and the `## retire` section of `.flow/notes.md` if there is one.

The epic doesn't have to be finished. An epic is a theme with a ready head and a later tail
(`${CLAUDE_SKILL_DIR}/../../WORKFLOW.md`). Retiring after the head lands **pauses** the epic: it goes back
to `open`, and a later `/flow:kickoff` resumes it on a fresh branch.

When the user invokes this skill, that is their authority to remove the worktree and delete
the branch, once the guards pass. Don't ask again. Do stop and report when a guard fails.
Never pass `--force` (to herdr or git) unless the user explicitly says to throw the work away.

## Steps

1. **Preconditions.**
   - The current worktree is the main checkout, on `main`.
   - `$ARGUMENTS` names a branch. With no branch, list the linked worktrees
     (`git worktree list`) and ask which one.
   - Never retire `main` or the specs branch.
   - Find the worktree's path from `git worktree list --porcelain` (the `worktree` line whose
     `branch` is `refs/heads/<branch>`). A branch with no worktree skips steps 3-4.

2. **Guards.**
   - **Fully landed.** `git merge-base --is-ancestor <branch> main`. If that fails, show
     `git log --oneline main..<branch>` and stop. The user can `/flow:land` it first, or say
     explicitly that the work is abandoned.
   - **Clean.** `git -C <path> status --porcelain` is empty. Gitignored files (throwaway data,
     virtualenvs) don't show here, and that's fine. Anything that does show is unlanded work:
     list it and stop.
   - **No server.** If `port_command` is set, run it in the worktree and check nothing is
     listening (`lsof -i :<port>`). If something is, ask the user to stop it.

3. **Tear down.** If `<path>/.flow/teardown` exists, run it from the worktree root
   (`(cd <path> && .flow/teardown)`). It drops the worktree's throwaway data.

4. **Remove the worktree.**
   - Find its herdr workspace: in `herdr worktree list`, the `open_workspace_id` for this
     path.
   - If there is one, run `herdr worktree remove --workspace <id>`. That closes the workspace
     and its tabs.
   - If there isn't, run `git worktree remove <path>`.
   - If removal fails over leftover ignored files (e.g. `.venv`), report it and ask before
     using `--force`.

5. **Delete the branch.** `git branch -d <branch>`. Use `-d`, never `-D`: it refuses an
   unmerged branch, a second safety net.

6. **Beads.**
   - Look up the bead or epic whose notes record this worktree:
     `bd search "worktree: <branch>"`.
   - Append to its notes: `retired worktree <branch> <date>`. `/flow:kickoff` reads this line
     to know the worktree is gone.
   - **All children closed:** close it.
   - **Otherwise, pause it.**
     - Release the claim: `bd unclaim <id>`, which clears the assignee and sets the status
       back to `open`. If it refuses because another actor holds the claim, report that rather
       than passing `--force`.
     - Also release any of its children still `in_progress` that this worktree had claimed,
       after checking with the user that none of them is half-done. Half-done work shouldn't be
       here at all, since the worktree was fully landed.
     - List what's still open: ready, draft, directional, deferred.
     - **Offer to defer the tail** with `bd defer <ids>`, no date (the icebox):
       - directional children: defer them unless the user says otherwise
       - draft children: ask, since a draft may be next up for the specs worktree
       - ready children left over: ask. Usually they stay open, so the next `/flow:kickoff`
         picks them up.
     - If the user says the whole epic waits on something, defer the epic itself, with a
       `--reason`.

7. **Report.** What was removed, the bead status (closed, or paused with what's open and what
   was deferred), and `git worktree list`.
