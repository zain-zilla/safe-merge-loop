# safe-merge-loop

**A Windows-first agent skill: Claude builds a change in an isolated git worktree, a different model checks it, and nothing goes near `main` until the checker's last line is exactly `SAFE TO MERGE`.**

Works with **Claude Code** as the builder and **Antigravity CLI (`agy`, default since v0.2)** or **Gemini CLI (`gemini`)** as the checker. Written in PowerShell 7: no bash, no WSL.

Also listed (free) on Agensi: https://www.agensi.io/skills/safe-merge-loop-cross-model-code-review-gate

---

## Why

- **A model reviewing its own code shares its own blind spots.** A second model from a different provider catches different bugs.
- **Review tools usually advise. This one gates.** The checker must answer with one exact phrase, and a **script** reads that phrase, not the agent.
- **Most agent skills assume bash.** This one is built and tested on Windows.

## How it works

1. **Isolate:** creates a git **worktree** on branch `sml/<slug>`. `main` is never touched.
2. **Build:** Claude makes the change inside the worktree only and commits it there.
3. **Check:** the diff plus a locked reviewer prompt go to the checker through stdin, in **plan (read-only) mode**, as a separate process with a **time limit**.
4. **Verdict:** the script reads the checker's **last line**. Exactly `SAFE TO MERGE` passes. Anything else counts as not safe (**fail closed**).
5. **Fix or stop:** if NOT SAFE, Claude fixes only the listed reasons and commits again. At most **3 rounds** (you can set 1–5), then it **hands off to you**.
6. **Merge is yours:** on a pass, the skill **shows** the merge commands. It never runs them.

Every round goes into a plain-English **`REVIEW-LOG.md`**, next to the exact diff, checker input and checker output.

## Safety checks (all fail closed, all hand off to you)

| Situation | What happens |
|---|---|
| Repo has uncommitted changes at start | Refuses to start |
| Checker prompt was edited during the run | Stops (SHA-256 fingerprint mismatch) |
| The diff contains the phrase "SAFE TO MERGE" | Stops before calling the checker (prompt-injection guard) |
| Checker errors, times out, or returns nothing | Stops |
| Checker changes a file | Stops |
| No new commit since the last check | Stops |
| Verdict line is anything but the exact phrase | Counts as NOT SAFE |
| Round limit reached | Stops and hands off |

## Requirements

- **Windows** with **PowerShell 7** (Windows ships with 5.1, which won't work). Install it:
  ```powershell
  winget install --id Microsoft.PowerShell --source winget
  ```
  Then open "PowerShell 7" from the Start menu and check with `pwsh -v`.
- **git**
- **Claude Code** (the builder)
- **One checker CLI**, installed and signed in:
  - **Antigravity CLI** (`agy`): the **default** checker. **Tested** on real runs (Windows, Dec 2026).
  - **Gemini CLI** (`gemini`): use `Checker: gemini`. Built from its documented flags, **not yet tested** with the real CLI.

## Install

```powershell
git clone https://github.com/zain-zilla/safe-merge-loop.git "$HOME\.claude\skills\safe-merge-loop"
```
Claude Code picks up the skill from `SKILL.md` in that folder. Start a new Claude Code session afterwards.

## Use

In Claude Code, inside your repo:
```
Use the safe-merge-loop skill. Slug: fix-date-sort.
Task: <what to build or fix>. <how to check it, e.g. "python test_notes.py must pass">.
```
Optional: `Checker: gemini` (default is `agy`), `Max rounds: 1-5`, `Base: <branch>`, `Timeout: <seconds>`.

**Your job while it runs:** approve edits only inside `<repo>-sml-<slug>\`, and never approve a merge. When it passes, run the merge commands it shows you.

The worktree is created next to your repo (`<repo>-sml-<slug>`), and the logs go to `sml-runs\<repo>-<slug>\` (outside every repo, so they're never merged).

## Try the demo (made-up data)

```powershell
pwsh -File "$HOME\.claude\skills\safe-merge-loop\demo\make-pebble-notes.ps1"
cd "$HOME\sml-demo\pebble-notes"
python test_notes.py   # fails: 2 planted bugs
```
Then run the skill on it with the task: *"fix overdue() so a note due today is not overdue, and make sort_by_due() put the soonest date first. python test_notes.py must pass."*

**Results on the first real run (Windows, Claude Code + agy 1.5.19, Dec 2026):**
- **Normal run:** both bugs fixed in 1 round → `SAFE TO MERGE`. `main` untouched until the human merged.
- **Round-cap run (max 1, half fix on purpose):** `NOT SAFE` with `notes.py:19` and the right fix → handed to the human, worktree kept.

## Exit codes (`scripts/sml.ps1`)

| Code | Meaning |
|---|---|
| 0 | Passed: show the merge commands |
| 3 | Fix needed: fix the listed reasons, commit, check again |
| 1 | Handed to the human |
| 2 | Setup or usage error |

Codes 1 and 3 are normal results. Some terminals label them "failed".

## Privacy and network use

- `sml.ps1` itself makes **no network calls**.
- The **checker CLI you choose** sends the reviewer prompt + diff to its model provider (Google, for agy and Gemini CLI) under **your own signed-in account**.
- **Claude Code** sends your code to Anthropic as usual.
- Don't run it on code you aren't allowed to share with those providers.
- It never asks for, prints or stores API keys.

## Limits (v0.2)

- Windows + PowerShell 7 only (macOS/Linux not tested).
- One checker per run: no panels or voting.
- Disputed findings go to you; it doesn't argue with the checker.
- The checker can be wrong (false positives). The round cap and hand-off are the safety valve.
- Gemini CLI path not yet tested with the real CLI.

## Files

| File | What it is |
|---|---|
| `SKILL.md` | Instructions the agent follows |
| `scripts/sml.ps1` | Does every mechanical step and keeps state in `state.json` |
| `checker-prompt.template.md` | The reviewer prompt (locked during a run) |
| `demo/make-pebble-notes.ps1` | Builds the made-up demo repo |

## Changelog

- **v0.2 (Dec 2026):** `agy` (Antigravity CLI) is now the **default checker**, since it's the tested path. The agy checker also runs with `--disable-slash-commands`, so text in a diff can't trigger slash commands or skills. Gemini CLI is still available with `Checker: gemini`.
- **v0.1 (Dec 2026):** first release.

## License

MIT, © 2026 ZAINSHAZ. See `LICENSE`.
