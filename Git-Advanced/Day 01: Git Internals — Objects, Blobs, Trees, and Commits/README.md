# 🧬 Git Advanced Day 01: Git Internals — Objects, Blobs, Trees, and Commits

<p align="center">
  <img src="https://img.shields.io/badge/git--advanced-day_01-blue?style=for-the-badge" alt="Day 01"/>
  <img src="https://img.shields.io/badge/topic-plumbing_commands-orange?style=for-the-badge" alt="Topic"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-real_mistake_caught_by_git-success?style=for-the-badge" alt="Result"/>
</p>

> First day of a new phase. Built a commit entirely by hand with plumbing commands — and along the way, made a genuine copy-paste mistake that `git status` caught in real time, which turned out to be a better lesson than a clean run would have been.

---

## 🎯 Mission Briefing

Today skipped `git commit` entirely and built the exact same thing — a blob, a tree, and a commit — using Git's low-level "plumbing" commands instead. The goal: see that a commit isn't a special, magic container, it's just a small text object with a tree hash and a parent hash in it.

```
🧬 MISSION: Build a Commit by Hand, No git commit Allowed
──────────────────────────────────────────
[x] Fresh repo initialized; .git structure inspected before any commit existed
[x] A blob created with no file and no commit involved (hash-object --stdin)
[!] user.email config silently failed (a broken quote mid-command) - every commit
    ended up attributed to Git's auto-generated ruin@ruin.ruin instead
[!] A real copy-paste mistake: the tree was built pointing at the WRONG blob hash
    (Part A's blob, not hello.py's actual content) - caught live by git status
[x] A branch ref pointed directly at the hand-built commit - git log recognized it instantly
[x] A normal commit made on top, correctly fixing the tree and confirmed parented
    to the hand-built commit
──────────────────────────────────────────
STATUS: Git Advanced Day 01 — Core concept proven; two real, instructive mistakes along the way
```

---

## 💻 What I Actually Found

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day01-git-internals`)*

### 🏗️ Step 0 — A fresh repo, and a config command that quietly broke
```
$ git init
Initialized empty Git repository in .../day01-git-internals/.git/
$ git config --local user.name "ruin"
$ git config --local user.email "ruin@example.com"
dquote>
dquote>
```
**The email config command never actually completed** — the terminal shows `dquote>`, meaning a quote was left unclosed and the shell was still waiting for input. This silently failed, and (as confirmed later) every commit today ended up attributed to Git's own auto-generated default instead.
```
$ ls -la .git
branches/  config  description  HEAD  hooks/  info/  objects/  refs/
```
The empty skeleton — `objects/` already exists, but contains nothing yet.

![Fresh repo; the email config command visibly hanging on an unclosed quote](Screenshots/01-fresh-repo.png)

### 🔍 Part A — A blob, with no file and no commit
```
$ echo "hello git internals" | git hash-object -w --stdin
b00f56f95b66e87d8d2f3baff7ee67f101c7bfc6
$ git cat-file -t b00f56f9...
blob
$ git cat-file -p b00f56f9...
hello git internals
$ find .git/objects -type f
.git/objects/b0/0f56f95b66e87d8d2f3baff7ee67f101c7bfc6
```
A real object now exists in `.git/objects`, stored under a folder named for the hash's first 2 characters (`b0`) — despite no file in the working directory and no commit anywhere.

![A blob created purely from stdin, no file involved](Screenshots/02-blob-created.png)

### 🔍 Part B — Building a tree and commit, with a real mistake along the way
```
$ echo "print('hello from day 1')" > hello.py
$ git hash-object -w hello.py
ca6cb9a63c24da93457065bb6676a2a0b9823811

$ git update-index --add --cacheinfo 100644 b00f56f95b66e87d8d2f3baff7ee67f101c7bfc6 hello.py
```
**Here's the mistake**: this command uses `b00f56f9...` — Part A's "hello git internals" blob — instead of the freshly-generated `ca6cb9a6...` hash for `hello.py`'s actual content. A copy-paste from the wrong part of the terminal history.
```
$ git write-tree
64dae839e821a406478229372e3acebf662cc4f9
$ git cat-file -p 64dae839...
100644 blob b00f56f95b66e87d8d2f3baff7ee67f101c7bfc6    hello.py
```
The tree genuinely maps `hello.py` to the wrong blob — confirmed right here in the tree's own content.
```
$ echo "Day 1: manual first commit" | git commit-tree 64dae839...
42a4652c9aab9d2aad47343ae44068f0ff3c80f9
$ git cat-file -p 42a4652c...
tree 64dae839e821a406478229372e3acebf662cc4f9
author ruin <ruin@ruin.ruin> 1797836680 +0530
committer ruin <ruin@ruin.ruin> 1797836680 +0530

Day 1: manual first commit
```
A real commit object — just a tree hash, author/committer lines, and a message, nothing more exotic than that. The `ruin@ruin.ruin` author confirms the earlier `user.email` command really did fail.

![Tree and commit built by hand; the wrong blob hash baked into the tree](Screenshots/03-tree-and-commit-built.png)

### 🔍 Part C — A branch ref, and Git catching the mistake live
```
$ git update-ref refs/heads/main 42a4652c...
$ git symbolic-ref HEAD refs/heads/main
$ git log --oneline
42a4652 (HEAD -> main) Day 1: manual first commit
```
**Confirmed**: `git log` recognized the hand-built commit the instant a branch pointed at it — no `git commit` was ever run.
```
$ git status
On branch main
Changes not staged for commit:
        modified:   hello.py
$ cat hello.py
print('hello from day 1')
```
**Git itself caught the mistake here, live**: `hello.py` on disk says `print('hello from day 1')`, but the tree (because of the wrong hash) says it should contain `hello git internals`. `git status` correctly flags this mismatch as "modified" — without anyone telling it there was an error, just by comparing the working directory against what's actually recorded.

![git log recognizes the manual commit; git status catches the wrong-blob mistake](Screenshots/04-branch-pointed-at-manual-commit.png)

### 🔍 Part D — A normal commit, correctly fixing it and confirming the parent
```
$ echo "print('hello from day 1, take 2')" >> hello.py
$ git add hello.py
$ git commit -m "Day 1: first NORMAL commit, on top of the manual one"
Your name and email were configured automatically based on username and hostname...
[main b53bb0f] ... 1 file changed, 2 insertions(+), 1 deletion(-)
```
Git's own warning here **directly confirms** the email config never took effect. The diff stats (`2 insertions, 1 deletion`) reflect replacing the WRONG previously-committed line with the two correct lines — Git diffing against what was actually recorded, not against what the file always really said.
```
$ git log --oneline
b53bb0f (HEAD -> main) Day 1: first NORMAL commit, on top of the manual one
42a4652 Day 1: manual first commit

$ git cat-file -p HEAD
tree f04ab71e2382eac376b3d3299a4ef6005926de0d
parent 42a4652c9aab9d2aad47343ae44068f0ff3c80f9
...

$ git cat-file -p HEAD^
tree 64dae839e821a406478229372e3acebf662cc4f9
...
Day 1: manual first commit

$ find .git/objects -type f | wc -l
7
```
**Confirmed**: the new commit's `parent` line points exactly at the hand-built commit's hash, and `HEAD^` correctly resolves to that same commit's tree. **7 total objects** exist — exactly matching what's expected: 2 blobs from the mistake (the wrong one and the real `hello.py` v1), 1 tree from the mistake, 1 manual commit, 1 more blob (`hello.py` v2), 1 corrected tree, 1 normal commit.

![Normal commit's parent confirmed; object count matches expectations exactly](Screenshots/05-normal-commit-on-top.png)

---

## 🧪 What I Actually Found

- [!] **`user.email` config silently failed** mid-command (an unclosed quote) — every commit today was attributed to Git's auto-generated `ruin@ruin.ruin` instead of the intended address
- [x] A blob created purely from `hash-object --stdin`, with no file and no commit anywhere
- [!] **A real copy-paste mistake**: the tree was built pointing `hello.py` at Part A's unrelated blob hash, instead of the hash just generated for `hello.py`'s actual content
- [x] **`git status` caught that mistake live**, correctly reporting `hello.py` as "modified" purely by comparing the working directory to the (wrong) recorded tree
- [x] `git log` recognized the hand-built commit the instant a branch (`refs/heads/main`) pointed at it — confirming a branch is just a pointer, not a container
- [x] The follow-up normal commit correctly fixed the content, and its `parent` field was confirmed to genuinely point at the hand-built commit
- [x] Final object count (7) matches exactly what the day's actual sequence of blobs/trees/commits would produce

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Did `git status` Report "Modified" When Nothing Had Changed Since the File Was Written?**
> `hello.py` on disk never changed between writing it and checking `git status`. Why the "modified" flag?

<details>
<summary>My answer</summary>

Because "modified" doesn't mean "changed recently" — it means "the working directory's content doesn't match what's currently recorded in the index/tree." Since the tree was built pointing at the wrong blob (via the copy-paste mistake), Git was comparing the real file content against a DIFFERENT recorded content than what was ever actually written — a mismatch that had existed since the moment the wrong hash was used, not something that happened afterward.

</details>

> **🥊 Challenge 2: Why Does the Wrong Tree/Commit from the Mistake Still Exist in `.git/objects`, Even After It Was "Fixed"?**
> The follow-up commit corrected the content. Shouldn't the mistaken objects be gone?

<details>
<summary>My answer</summary>

Because Git objects are immutable and content-addressed — once created, they're never edited or deleted by normal operations, only ever superseded by new objects that something (like a branch ref) points to instead. "Fixing" a mistake in Git almost always means creating new, correct objects and moving a ref to point at them, not editing the old ones — which is exactly why the mistaken tree/commit from Part B are still sitting in `.git/objects`, just no longer referenced by `main`.

</details>

> **🥊 Challenge 3: Why Does the Broken `user.email` Command Matter for Interpreting Today's Evidence?**
> Every commit shows `ruin@ruin.ruin` as the author. Does that affect anything else observed today?

<details>
<summary>My answer</summary>

Not the structural lessons (blob/tree/commit mechanics worked identically regardless of whose email is attached), but it IS itself useful evidence: Git's own commit warning ("Your name and email were configured automatically...") is a second, independent confirmation that the earlier `dquote>` hang really did mean the config command failed — two separate pieces of evidence agreeing on the same conclusion, rather than one being assumed from the other.

</details>

> **🥊 Challenge 4: What Does Today's Mistake Reveal About What `git commit` Actually Automates?**
> The manual process needed a correct hash typed/pasted by hand at each step. What does `git commit` do differently?

<details>
<summary>My answer</summary>

`git commit` reads the CURRENT state of the index (built up via `git add`, which itself hashes file content automatically) rather than requiring a human to manually type or paste a hash at each step — removing exactly the manual-copy-paste opportunity that caused today's mistake. The high-level command isn't doing anything structurally different from the plumbing commands; it's just removing the specific human error surface (mistyped/miscopied hashes) that manual plumbing use exposes.

</details>

---

## 🧩 Quick Brain Check

1. Why did `git status` flag `hello.py` as modified even though the file itself was never edited after being written?
2. Why do mistaken Git objects stay in `.git/objects` forever, even after being "fixed"?
3. What two independent pieces of evidence confirmed the `user.email` config had actually failed?
4. What specific human-error opportunity does `git commit` remove that manual plumbing commands expose?
5. Structurally, what are the only three things a Git commit object actually contains?

---

## 🐛 Errors / Gotchas I Hit

- **`git config --local user.email "..."` silently hung on an unclosed quote** — every commit today was attributed to Git's own auto-generated default instead of the intended email, confirmed independently via both the terminal's `dquote>` prompt and Git's own later commit warning.
- **A copy-paste mistake reused Part A's blob hash instead of `hello.py`'s own freshly-generated hash** when building the tree — caught live by `git status` correctly reporting the file as "modified" due to the resulting content mismatch.
- Both mistakes were genuinely instructive rather than purely inconvenient — they demonstrated real Git behavior (status detection, object immutability) better than a clean run would have.

---

## 🔐 Security Relevance

Understanding that Git objects are immutable and content-addressed (never edited, only superseded) has real security implications: a "fixed" or "removed" secret committed by mistake doesn't actually disappear from the repository just because a later commit no longer shows it — the original blob still exists in `.git/objects` and remains retrievable by its hash, exactly like today's mistaken tree and commit are still sitting there. This is the actual reason leaked credentials require a proper history rewrite (or, in the worst case, a full rotation) rather than just "committing the fix on top."

---

## 🧠 Today's Takeaway

Building a commit entirely by hand — blob, tree, commit, then a branch ref — confirmed the whole mental model in one sitting: a blob is just content, a tree is a filename-to-hash mapping, a commit is a tree hash plus a parent and some metadata, and a branch is nothing more than a file holding one commit hash. The two real mistakes made along the way (a silently-failed email config, a copy-pasted wrong hash) turned out to be the most useful part of the day — `git status` catching the second one live is a much better demonstration of how Git actually detects changes than a clean run would ever have shown.

---

➡️ Next up: **Git Advanced Day 02 — Interactive Rebase & History Rewriting**
