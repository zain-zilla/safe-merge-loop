---
name: safe-merge-loop
description: Windows-first build-and-check loop. Claude builds a change in an isolated git worktree, a different model (Antigravity CLI agy by default, or Gemini CLI) reviews the diff, and nothing goes near main until the checker's last line is exactly SAFE TO MERGE. At most 3 fix rounds, then it hands off to the human. Every round is logged in plain English. Use when the user asks for a safe change, a gated change, a cross-model check, "build it and have Gemini check it", or "safe merge loop".
license: MIT
compatibility: Windows with PowerShell 7, git and Claude Code. Needs one checker CLI installed and signed in (Antigravity CLI agy, or Gemini CLI). The checker CLI sends the reviewer prompt and the diff to its model provider; the helper script itself makes no network calls.
---

# Safe Merge Loop (v0.2, Windows / PowerShell 7)

You are the **builder**. Antigravity CLI (`agy`, default) or Gemini CLI (`gemini`) is the **checker**. You never grade your own work.
The helper script `scripts/sml.ps1` (in this skill's folder) does every mechanical step and keeps the state in a file, so nothing depends on shell variables surviving between your commands.

## Rules (never break these)
1. **Never** edit, commit to, or merge into the base branch. Build only inside the worktree that `start` prints.
2. **Never** run the merge. When the result is PASSED, show the user the commands the script prints.
3. Only the script decides the verdict. Never write or claim a verdict yourself.
4. **Never** edit anything in the run folder (`sml-runs\...`): not the checker prompt, not the log, not `state.json`. Add notes only with the `log` command.
5. **Never** edit `sml.ps1` or `checker-prompt.template.md` during a run.
6. **Never** put the phrase "SAFE TO MERGE" in the code you write. The script stops the run if the diff contains it.
7. **Never** ask for, print or store API keys. Use the CLIs the user has already signed into.
8. When the script says HANDED TO HUMAN, **stop**. Don't retry or start a new run unless the user asks.

## How to call the script
From inside the user's repo (or the worktree):
```
pwsh -NoProfile -File "<this skill's folder>/scripts/sml.ps1" <command> -Slug <slug> [options]
```
Exit codes: **0** = PASSED · **3** = fix needed · **1** = handed to human · **2** = setup or usage error (read the ERROR line and tell the user).
Exit codes **1** and **3** are **normal results, not failures**, even though your terminal may label them "failed". Read the `VERDICT:` / `RESULT:` line and act on it. Never retry a command just because it exited 1 or 3.

## Inputs (ask only for what's missing)
- **Task**: what to build or fix, in one or two sentences.
- **Base**: base branch (default `main`).
- **Max rounds**: default 3, allowed 1–5.
- **Checker**: `agy` (default) or `gemini`. Use `gemini` only if the user asks for it or doesn't have `agy`; that path is built from Gemini CLI's documented flags but not yet tested. With either checker, an error, an empty answer or a hang stops the run and hands off.
- **Timeout**: seconds per check, default 600 (30–3600).
- **Slug**: a short kebab-case name made from the task, e.g. `fix-date-sort`.

## Step 1: Start
```
... sml.ps1 start -Slug <slug> -Task "<task>" [-Base main] [-MaxRounds 3] [-Checker agy|gemini] [-TimeoutSec 600]
```
This checks PowerShell 7, a clean repo, the base branch and the chosen checker CLI, then creates:
- the **worktree** `<repo>-sml-<slug>` on branch `sml/<slug>` (next to the repo)
- the **run folder** `sml-runs\<repo>-<slug>` with a read-only checker prompt (fingerprint recorded), `state.json` and `REVIEW-LOG.md`

**If `start` says the repo has uncommitted changes:** look at `git status --porcelain`.
- If the only changes are **untracked cache or build files** (e.g. `__pycache__/`, `node_modules/`, `bin/`, `obj/`), offer to add them to `.git/info/exclude`. That ignores them on this machine without a commit, and every worktree shares it. Ask the user first.
- Otherwise ask the user to commit or stash. **Never** commit to the base branch yourself.

## Step 2: Build
Make the change **only** in the worktree path printed by `start`. If the project has tests, run them **inside the worktree** before committing. Then commit it there:
```
git -C "<worktree>" add -A
git -C "<worktree>" commit -m "sml round <n>: <one-line summary>"
```

## Step 3: Check
```
... sml.ps1 check -Slug <slug>
```
The script does all of this:
- stops if the checker prompt was changed
- saves the diff to `round-<n>.diff`
- stops if the diff contains "SAFE TO MERGE"
- sends prompt + diff to the checker through stdin, in plan (read-only) mode, as its own process with a time limit
- stops if the checker errors, times out, answers nothing, or changes any file
- reads the verdict and logs the round

## Step 4: Act on the exit code
- **0 PASSED** → tell the user it passed, the rounds used and the log path. Show the merge commands the script printed. **Do not run them.**
- **3 fix needed** → read the checker file the script points to (`READ:`). Then:
  - Fix **only** the listed reasons, in the worktree.
  - If you disagree with a reason, don't change code for it. Record it:
    `... sml.ps1 log -Slug <slug> -Text "Fixed 1, 2. Disputed 3: <why>"`
  - If **every** remaining reason is disputed, hand off:
    `... sml.ps1 finish -Slug <slug> -Reason "all remaining reasons disputed"`
  - Otherwise commit (Step 2) and run `check` again (Step 3).
- **1 handed to human** → tell the user why (the RESULT line), list the open and disputed reasons, and give the log and worktree paths. **Do not** delete the worktree.

## Anytime
`... sml.ps1 status -Slug <slug>` shows the round, the status and the log path.

## Demo data
Demo only on a **made-up** sample repo (for example `pebble-notes`, a tiny to-do app with fake entries). No real brands, people or customer data.
