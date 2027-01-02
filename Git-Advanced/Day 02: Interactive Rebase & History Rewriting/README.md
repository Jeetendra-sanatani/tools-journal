# 🔧 Git Advanced Day 02: Interactive Rebase & History Rewriting

<p align="center">
  <img src="https://img.shields.io/badge/git--advanced-day_02-blue?style=for-the-badge" alt="Day 02"/>
  <img src="https://img.shields.io/badge/topic-interactive_rebase-orange?style=for-the-badge" alt="Topic"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-genuinely_messy,_genuinely_instructive-success?style=for-the-badge" alt="Result"/>
</p>

> Day 01 proved a commit is just a tree hash + a parent hash. Today put that to the test with real interactive rebasing — and a setup mistake (a "fix typo" commit that never actually fixed anything) turned into the clearest possible demonstration that squashing rewrites HISTORY, not file CONTENT.

---

## 🏆 Day 01 Recap — What Git Internals Taught Me

- A blob is just content, a tree is a filename-to-hash mapping, a commit is a tree hash + parent + metadata, and a branch is just a file holding one commit hash.
- Git objects are immutable — "fixing" something always means creating new objects and moving a ref, never editing the old ones.

---

## 🎯 Mission Briefing

Today's starting history had 5 commits, not the planned 4 — because the "fix typo" step accidentally ran twice, each time just appending the SAME "oops typo" text again rather than removing it. That turned out to be a genuinely useful accident: it meant the squashed result still contained the literal bug, proving squashing combines history, not file correctness.

```
🔧 MISSION: Squash a Messy History, Reword a Commit, Survive an Edit-Mode Rebase
──────────────────────────────────────────
[!] Setup accidentally created 5 commits instead of 4 - a "fix typo" step ran twice,
    both times appending the same bad text rather than fixing it
[x] git rebase -i --root squashed all 5 into 2 clean commits
[!] The literal "oops typo" text survived the squash - proof rebase rewrites commit
    HISTORY, not the actual file content inside it
[x] Rewording the OLDER of 2 commits changed BOTH commits' hashes - confirmed directly
[!] An edit-mode rebase (Part D) produced a genuinely duplicated commit and a
    duplicated function body - a real, messy, still-instructive outcome
──────────────────────────────────────────
STATUS: Git Advanced Day 02 — Core concepts proven; two real mistakes made the lessons sharper
```

---

## 💻 What I Actually Found

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day02-rebase`)*

### 🏗️ Step 0 — A messier-than-planned history
```
$ echo "def add(a, b):" > calc.py && echo "    return a + b" >> calc.py
$ git commit -m "add calc.py with add function"
[master (root-commit) 26107a0] ...

$ echo "oops typo" >> calc.py && git commit -m "fix typo"
[master a72257d] fix typo

$ echo "oops typo" >> calc.py && git commit -m "fix typo"
[master f6a89e6] fix typo
```
**The "fix typo" step ran twice, and both times it literally just appended "oops typo" again** — neither commit actually fixed anything. This wasn't planned, but it's a perfect setup for what squashing can and can't do.
```
$ echo "" >> calc.py && echo "def subtract(a, b):" >> calc.py && echo "    return a - b" >> calc.py
$ git commit -m "WIP subtract"
[master 794cb64] WIP subtract
$ echo "    # fixed subtract bug" >> calc.py && git commit -m "actually fix subtract"
[master 02961ca] actually fix subtract

$ git log --oneline
02961ca (HEAD -> master) actually fix subtract
794cb64 WIP subtract
f6a89e6 fix typo
a72257d fix typo
26107a0 add calc.py with add function
```
**5 commits**, not 4 — a real, honest deviation from the plan.

![The real starting history: 5 messy commits, including a duplicated "fix typo"](Screenshots/01-messy-history-created.png)

### 🔍 Part A/B — Squashed with `rebase -i --root`
```
$ git rebase -i --root
[detached HEAD aaef940] add subtract function
 Date: Mon Dec 28 18:24:20 2026 +0530
 1 file changed, 4 insertions(+)
Successfully rebased and updated refs/heads/master.

$ git log --oneline
aaef940 (HEAD -> master) add subtract function
084862a add calc.py with add function
```
With 5 real commits instead of 4, the squash groups adapted naturally: commits 1-3 (the add-function commit plus both no-op "fix typo" commits) combined into `084862a`, and commits 4-5 (WIP subtract + the actual fix) combined into `aaef940`.

```
$ cat calc.py
def add(a, b):
    return a + b
oops typo

def subtract(a, b):
    return a - b
    # fixed subtract bug

$ git log --format="%H" | wc -l
2
```
**The literal "oops typo" line is still there.** This is the real lesson: squashing combines commit HISTORY and messages — it does not retroactively edit what was actually written into the file. Since neither "fix typo" commit ever contained a real fix, there was nothing for the squash to "absorb" — the bug text is baked into the combined diff exactly as it always was.

![Squashed to 2 commits via rebase --root; oops typo confirmed still present](Screenshots/03-rebase-result.png)
![The rebase --root command and its result](Screenshots/02-rebase-todo-and-messages.png)

### 🔍 Part C — Rewording, and watching both hashes change
```
$ git log --oneline
3485936 (HEAD -> master) add subtract function
2423599 add calculator module with addition function
```
The OLDER commit's message changed from `"add calc.py with add function"` to **`"add calculator module with addition function"`** — and both hashes are now different from the pre-reword state (`aaef940`/`084862a` → `3485936`/`2423599`). **Rewording only the older commit still changed the hash of the commit built on top of it**, because that newer commit's own hash depends on its parent's hash — change the parent, and every descendant's hash changes too, even if nothing about the descendant's own message or content was touched.

![Reworded the older commit; both hashes changed as a result](Screenshots/04-reworded-commit.png)

### 🔍 Part D — An edit-mode rebase that genuinely went a bit sideways
```
$ git log --oneline
925bffa (HEAD -> master) add multiply
b1d61db add multiply
d8344e6 add subtract function
2423599 add calculator module with addition function

$ cat calc.py
def add(a, b):
    return a + b
oops typo

def subtract(a, b):
    return a - b
    # fixed subtract bug
# edited during rebase

def multiply(a, b):
    return a * b
def multiply(a, b):
    return a * b
```
Two real, honest outcomes from this step: **`"add multiply"` appears as a commit message twice**, and **the `multiply` function body is genuinely duplicated** in the file, with a stray `# edited during rebase` comment floating on its own line outside any function. The edit-mode rebase clearly didn't cleanly replace content the way intended — it added alongside rather than replacing.

![The edit-mode rebase result: a duplicated commit and a duplicated function](Screenshots/05-rebase-edit-and-continue.png)

---

## 🧪 What I Actually Found

- [!] **Step 0 produced 5 real commits instead of the planned 4** — a duplicated "fix typo" step that never fixed anything, both times appending identical junk text
- [x] `git rebase -i --root` correctly squashed all 5 into 2 clean commits
- [!] **The literal "oops typo" text survived the squash** — direct, concrete proof that squashing rewrites commit history/messages, not the actual recorded file content
- [x] **Rewording the older of 2 commits changed BOTH their hashes** — confirmed directly by comparing `git log --oneline` before and after
- [!] **The edit-mode rebase produced a duplicated commit (`"add multiply"` × 2) and a duplicated function body** in `calc.py`, plus a stray comment line outside any function — a real, messy, but genuinely informative result
- [x] Every core Day 02 concept (squash reduces commit count, reword changes descendant hashes, edit stops mid-rebase) was directly observed, not just read about

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Didn't Squashing Fix the "oops typo" Bug, Even Though It Combined the "Fix Typo" Commits?**
> Both "fix typo" commits got absorbed into the first squashed commit. Shouldn't that have cleaned things up?

<details>
<summary>My answer</summary>

Because neither "fix typo" commit ever contained an actual fix — both literally just appended the same "oops typo" text again. Squashing combines what commits ACTUALLY DID (their diffs), it doesn't retroactively infer what they were SUPPOSED to do based on their messages. A commit message promising a fix means nothing to Git; only the real diff matters, and the real diff here never removed anything.

</details>

> **🥊 Challenge 2: Why Did Rewording Only One Commit's Message Change a DIFFERENT Commit's Hash Too?**
> Only the older commit's message was edited. Why did the newer one's hash change as well?

<details>
<summary>My answer</summary>

Because a commit's hash is computed from its ENTIRE object content, including its `parent` line — which stores the parent's hash, not just a logical reference to "whatever the parent currently is." When the older commit's content changed (new message → new hash), the newer commit's `parent` field now points at a different hash than before, which makes the newer commit's own object content different too, which gives it a new hash — even though its own message and tree never changed. This cascades to every commit built on top, which is exactly why rebasing/rewording anywhere in a history changes every hash downstream of that point.

</details>

> **🥊 Challenge 3: Why Did the Edit-Mode Rebase Produce a Duplicate Instead of Cleanly Replacing Content?**
> The function ended up written twice instead of modified in place. What likely happened?

<details>
<summary>My answer</summary>

Most likely, during the `edit` stop, the new/corrected content was appended to the file (e.g., via `>>` or re-adding a new version) rather than the existing lines being edited or replaced first — so both the original and the "corrected" version ended up coexisting in the same commit. This is a very realistic mistake: `edit` mode gives you a chance to change a commit's content, but it's still your responsibility to actually remove what you don't want, not just add what you do.

</details>

> **🥊 Challenge 4: Is Today's Messy Result a Failure, Given How Many Things Went Sideways?**
> Five commits instead of four, a surviving bug, a duplicated function. Should this count as a clean pass?

<details>
<summary>My answer</summary>

No — and that's not a dodge. Every single "mistake" today directly demonstrated a real Git behavior more convincingly than a clean run would have: the surviving typo proved squash doesn't auto-fix content, the cascading hash change proved parent-hash dependency, and the duplicated function is a genuine, useful example of how an edit-mode rebase can go wrong if you're not careful with what you remove versus add. A session that hit real, instructive friction teaches more than one that went perfectly according to script.

</details>

---

## 🧩 Quick Brain Check

1. Why does a commit message promising a fix mean nothing to how squashing actually behaves?
2. Why does changing one commit's content cascade into new hashes for every commit built after it?
3. What's the practical difference between "editing existing lines" and "appending new lines" during an `edit`-mode rebase stop?
4. Why can a messier-than-planned session still be considered a successful learning day?
5. If you wanted to ACTUALLY fix the "oops typo" bug today, what would you need to do differently (hint: it's not just squashing harder)?

---

## 🐛 Errors / Gotchas I Hit

- **Step 0's "fix typo" step ran twice**, both times appending the same unfixed text — a real setup mistake that turned into the day's clearest lesson about what squashing does and doesn't do.
- **The literal bug text survived the squash**, exactly as it should given squashing only combines history, not content correctness.
- **The edit-mode rebase in Part D produced a duplicated commit and a duplicated function body** rather than cleanly replacing content — a genuine, worth-remembering lesson about being careful with `edit` mode.
- `rebase -i --root` (rebasing from the very beginning, since there was no older commit to anchor `HEAD~4` against cleanly) worked correctly as a sensible adaptation to the 5-commit reality.

---

## 🔐 Security Relevance

Today's biggest real lesson — that squashing rewrites history shape but never retroactively corrects file content — has a direct security parallel to Day 01's takeaway about leaked secrets: if a commit ever contained a real secret (not just a typo), squashing it together with a later "remove the secret" commit would NOT make the secret disappear from the resulting diff, for exactly the same reason "oops typo" survived today. Properly removing sensitive content from history requires actually rewriting the content itself (or in the worst case, rotating the secret), not just restructuring which commits contain it.

---

## 🧠 Today's Takeaway

A genuinely messy session ended up demonstrating every core concept more convincingly than a clean one would have: a duplicated "fix" that never fixed anything proved squashing doesn't auto-correct content, a single reworded message cascading into a second changed hash proved exactly how parent-hash dependency works, and an imperfect edit-mode rebase left behind a real, visible duplicate as a concrete reminder to be deliberate about removing old content, not just adding new content, when amending a commit.

---

⬅️ [Back to Git Advanced index](/Git-Advanced) | ➡️ Next up: **Git Advanced Day 03 — Branching Strategies: Merge vs Rebase, Conflict Resolution**
