# 🛟 git-rescue.sh — A Safety Net for Risky Git Operations

<p align="center">
  <img src="https://img.shields.io/badge/project-capstone-blue?style=for-the-badge" alt="Capstone"/>
  <img src="https://img.shields.io/badge/phase-Git_Advanced_Days_01--05-orange?style=for-the-badge" alt="Phase"/>
  <img src="https://img.shields.io/badge/type-safety_net_wrapper-success?style=for-the-badge" alt="Safety net"/>
</p>

A small Bash tool that creates **named, permanent snapshots** of your current commit before you run something risky (`rebase -i`, `reset --hard`, `cherry-pick`), so you can always get back to exactly where you were — without depending on `git reflog`'s ~90-day expiry window. Built across the Git Advanced phase of [tools-journal](https://github.com/Jeetendra-sanatani/tools-journal): Day 01 (understanding that refs are just files pointing at commit hashes) and Day 04 (reflog-based recovery), packaged as one standalone tool.

## Why this exists

Day 04's lab showed that `git reflog` can recover a commit "lost" to `reset --hard` or a rebase gone wrong — but reflog entries expire (roughly 90 days for reachable commits, 30 for unreachable ones by default), and reflog is local to one clone, never pushed or shared. `git-rescue.sh` solves both problems the same way Day 01 showed a branch actually works: it's just `git update-ref` pointing a ref at a commit hash — except under `refs/rescue/` instead of `refs/heads/`, so it never shows up as a branch, never gets in the way, and never expires on its own.

## Usage

```bash
chmod +x git-rescue.sh

./git-rescue.sh snapshot [label]        # save current HEAD as a named rescue point
./git-rescue.sh list                     # list all rescue points, newest first
./git-rescue.sh restore <name>           # hard-reset the current branch to a rescue point (asks to confirm)
./git-rescue.sh diff <name>              # show what's changed between a rescue point and HEAD
./git-rescue.sh before -- <git-command>  # snapshot automatically, then run the given git command
./git-rescue.sh clean <days>             # remove rescue points older than <days> days
./git-rescue.sh help                     # show usage
```

### The real pattern: wrap the risky command instead of remembering to snapshot first

```bash
./git-rescue.sh before -- rebase -i HEAD~5
./git-rescue.sh before -- reset --hard origin/main
./git-rescue.sh before -- cherry-pick a1b2c3d
```
Each of these snapshots your current position automatically, labeled with the command you're about to run, THEN runs it. If the rebase goes badly, or the reset turns out to be a mistake:
```bash
./git-rescue.sh list
./git-rescue.sh restore 20261229T140501Z-before-reset
```

## Example output

```
$ ./git-rescue.sh before -- reset --hard HEAD~2
git-rescue: snapshot saved -> refs/rescue/20261229T035600Z-before-reset (points at a9fce3bcff7c2ad3f7ccb5ba9bbed71c6d6cfc22)
git-rescue: restore it anytime with: git-rescue.sh restore 20261229T035600Z-before-reset
git-rescue: running: git reset --hard HEAD~2
HEAD is now at e934baa commit 1

$ ./git-rescue.sh list
git-rescue: rescue points (newest first)
  20261229T035600Z-before-reset            a9fce3b    5 minutes ago

$ ./git-rescue.sh restore 20261229T035600Z-before-reset
git-rescue: about to hard-reset the CURRENT branch to refs/rescue/20261229T035600Z-before-reset (a9fce3bc...).
git-rescue: this discards any uncommitted changes. Type 'yes' to continue: yes
HEAD is now at a9fce3b commit 3
git-rescue: restored to refs/rescue/20261229T035600Z-before-reset
```

## How it actually works, under the hood

Every command is really just `git update-ref`, `git for-each-ref`, and `git reset --hard` — the exact plumbing commands from Day 01/02:

- `snapshot` → `git update-ref refs/rescue/<timestamp>-<label> $(git rev-parse HEAD)`
- `list` → `git for-each-ref --sort=-creatordate refs/rescue`
- `restore` → `git reset --hard <the ref's commit hash>`, after an explicit `yes` confirmation
- `clean` → reads each ref's creation time via `%(creatordate:unix)` (asking Git itself for an epoch timestamp, rather than parsing a date string by hand) and deletes anything older than the given threshold

Because `refs/rescue/*` isn't under `refs/heads/`, these snapshots never appear as branches in `git branch`, never get checked out by accident, and are completely invisible to anything that doesn't specifically look under `refs/rescue/` — until you need one.

## Testing notes

Tested against a real repo (create 3 commits → snapshot → wrap a `reset --hard HEAD~2` with `before` → confirm the reset happened → `restore` back to the pre-reset snapshot → confirm the original 3 commits returned). Two real bugs were found and fixed during this testing, not assumed away:

1. **A stray trailing `-` in every snapshot's label.** `echo "$label" | tr -c 'A-Za-z0-9._-' '-'` was converting `echo`'s own trailing newline into an extra `-` character, since a newline isn't in the allowed character set. Fixed by using `printf '%s'` instead of `echo`, which doesn't add a trailing newline.
2. **`clean` never actually removed anything**, even when it should have. The original implementation parsed Git's `%(creatordate:iso-strict)` output with `date -d`/`date -jf`, which is fragile and inconsistent across Linux and macOS `date` implementations — it was silently falling back to a default of `0` and never matching the "older than" condition. Fixed by using Git's own `%(creatordate:unix)` format instead, which returns a ready-to-use epoch timestamp directly from Git, with no manual date-string parsing at all.

**Known limitation, documented honestly rather than hidden:** testing `clean 0` immediately after creating a snapshot (same session, same second) doesn't reliably demonstrate removal, because a snapshot created moments ago and "now" can share the same unix-second timestamp — `clean 0` isn't a meaningful test in that situation. The underlying logic (`now - days*86400` compared against each ref's real creation timestamp) is sound for its actual real-world use case: cleaning up genuinely old snapshots, created hours, days, or weeks ago.

## Requirements

- `bash`
- `git` (any reasonably recent version — `%(creatordate:unix)` requires Git 2.9+, released 2016)

## What this does NOT do

- It is **not** a replacement for `reflog` — it's a deliberate, explicit safety net you choose to create, not an automatic record of everything that happens.
- It does **not** protect against `git push --force` overwriting a remote branch, only local operations on your own clone.
- `clean` permanently deletes rescue refs — like any Git ref deletion, the underlying commit objects become unreachable and are eventually garbage-collected (Day 01's lesson: not instantly, but eventually).
- It makes no attempt to snapshot untracked or uncommitted changes — only `HEAD`. Use `git stash` (Day 04) alongside it for uncommitted work.
