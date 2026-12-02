#Requires -Version 7.0
# Creates the made-up demo repo for testing safe-merge-loop.
# pebble-notes = a tiny to-do helper with fake data and 2 planted bugs:
#   1) a note due TODAY is counted as overdue
#   2) sort_by_due() puts the latest date first instead of the soonest
param([string]$Root = (Join-Path $HOME 'sml-demo'))
$ErrorActionPreference = 'Stop'
$Repo = Join-Path $Root 'pebble-notes'
if (Test-Path $Repo) { Write-Output "Already exists: $Repo (delete it first for a fresh start)"; exit 1 }
New-Item -ItemType Directory -Force $Repo | Out-Null

$notes = @'
from datetime import date


def load_notes():
    """Made-up sample notes."""
    return [
        {"title": "Water the fern", "due": date(2026, 12, 1), "done": False},
        {"title": "Buy oat milk", "due": date(2026, 12, 3), "done": False},
        {"title": "Call the bike shop", "due": date(2026, 11, 28), "done": True},
        {"title": "Return library book", "due": date(2026, 12, 2), "done": False},
    ]


def overdue(notes, today):
    """Notes that are not done and were due BEFORE today (due today is not overdue)."""
    return [n for n in notes if n["due"] <= today and not n["done"]]


def sort_by_due(notes):
    """Soonest due date first."""
    return sorted(notes, key=lambda n: n["due"], reverse=True)
'@

$tests = @'
from datetime import date
from notes import load_notes, overdue, sort_by_due

TODAY = date(2026, 12, 2)
notes = load_notes()

late = [n["title"] for n in overdue(notes, TODAY)]
assert late == ["Water the fern"], f"overdue() gave {late}"

# Edge case named directly: a note due today is NOT overdue.
due_today = {"title": "Due today", "due": TODAY, "done": False}
assert overdue([due_today], TODAY) == [], "a note due today was counted as overdue"

order = [n["title"] for n in sort_by_due(notes)]
assert order[0] == "Call the bike shop", f"sort_by_due() gave {order}"

print("all tests pass")
'@

$readme = @'
# pebble-notes (demo)

A tiny made-up to-do helper used to test the safe-merge-loop skill.
Run the tests: `python test_notes.py`
'@

# Running the tests creates __pycache__/; ignore it so the repo stays clean for the loop.
$gitignore = @'
__pycache__/
*.pyc
'@

Set-Content -LiteralPath (Join-Path $Repo 'notes.py') -Value $notes -Encoding utf8NoBOM
Set-Content -LiteralPath (Join-Path $Repo 'test_notes.py') -Value $tests -Encoding utf8NoBOM
Set-Content -LiteralPath (Join-Path $Repo 'README.md') -Value $readme -Encoding utf8NoBOM
Set-Content -LiteralPath (Join-Path $Repo '.gitignore') -Value $gitignore -Encoding utf8NoBOM

git -C $Repo init -q -b main
git -C $Repo add -A
git -C $Repo commit -q -m "pebble-notes: starting point"
Write-Output "Created $Repo"
Write-Output "Run the tests: cd $Repo ; python test_notes.py   (they should FAIL right now)"
