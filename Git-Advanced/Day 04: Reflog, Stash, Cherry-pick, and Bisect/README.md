# 🛟 Git Advanced Day 04: Reflog, Stash, Cherry-pick, and Bisect

<p align="center">
  <img src="https://img.shields.io/badge/git--advanced-day_04-blue?style=for-the-badge" alt="Day 04"/>
  <img src="https://img.shields.io/badge/topic-recovery_%26_advanced_workflows-orange?style=for-the-badge" alt="Topic"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-half_succeeded,_honestly-informational?style=for-the-badge" alt="Result"/>
</p>

> Day 03 was a fully clean session on both paths. Day 04 split cleanly in two: `reflog` and `stash` worked exactly as intended, genuinely proving Day 01's "objects never really disappear" lesson — while `cherry-pick` and `bisect` both tripped on the exact same kind of mistake, typing the Lab's own placeholder text straight into the shell instead of substituting a real value.

---

## 🏆 Day 03 Recap — What Merge vs Rebase Taught Me

- The same conflict, resolved two ways, produced a genuine 2-parent merge commit (diamond shape) versus a fully linear rebase result.
- A follow-up merge after rebasing was a clean, instant fast-forward — no second conflict.

---

## 🎯 Mission Briefing

Today had four parts, and they split into two very different outcomes: reflog recovery and stash both worked cleanly, with real evidence at every step. Cherry-pick and bisect both stalled — not because the concepts didn't make sense, but because of a very real, very relatable mistake: copying the Lab sheet's own example placeholders (`abc1234`, `<actual-good-commit-hash>`) literally into the terminal instead of substituting genuine values.

```
🛟 MISSION: Recover, Set Aside, Replay, and Binary-Search Through Real History
──────────────────────────────────────────
[x] A real 4-commit base history built cleanly
[x] reset --hard HEAD~2 correctly "lost" 2 commits (confirmed via a failed retry from the
    new position, and reflog's own record of the original reset)
[x] reflog + reset --hard <hash> GENUINELY recovered the "lost" commits
[x] stash correctly set aside an uncommitted change, confirmed gone, then pop brought it
    back exactly
[!] checkout -b failed correctly - an uncommitted change was still sitting in the working
    directory, blocking the branch switch
[!] cherry-pick used the Lab's literal placeholder hash ("abc1234") instead of a real one -
    failed, the actual exercise never completed
[!] bisect's "good" commit was set using the Lab's literal placeholder text
    ("<actual-good-commit-hash>") instead of a real hash - a shell parse error, then an
    incomplete bisect session
──────────────────────────────────────────
STATUS: Git Advanced Day 04 — reflog/stash genuinely proven; cherry-pick/bisect unfinished
```

---

## 💻 What I Actually Found

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day04-recovery`)*

### 🏗️ Step 0 — A real 4-commit base history
```
$ for msg in "init project" "add feature A" "add feature B" "add feature C"; do ...; done
[master (root-commit) d7e17b3] init project
[master 24813e3] add feature A
[master d25ce61] add feature B
[master c56613e] add feature C

$ git log --oneline
c56613e (HEAD -> master) add feature C
d25ce61 add feature B
24813e3 add feature A
d7e17b3 init project
```
![Base history: 4 real commits](Screenshots/01-base-history.png)

### 🔍 Part A — Losing commits, then genuinely recovering them via reflog
```
$ git reset --hard HEAD~2
$ git log --oneline
fatal: ambiguous argument 'HEAD~2': unknown revision or path not in the working tree.
```
**This error is itself real evidence**: by the time this specific command ran, `HEAD` was already sitting at `24813e3` (the second commit overall) — which only has ONE ancestor, so `HEAD~2` genuinely doesn't resolve from there. This confirms an earlier `reset --hard HEAD~2` had already succeeded (moving from `c56613e` down to `24813e3`), even though that first successful reset itself wasn't separately screenshotted.
```
$ git reflog --oneline
24813e3 (HEAD -> master) HEAD@{0}: reset: moving to HEAD~2
c56613e HEAD@{1}: commit: add feature C
d25ce61 HEAD@{2}: commit: add feature B
24813e3 (HEAD -> master) HEAD@{3}: commit: add feature A
d7e17b3 HEAD@{4}: commit (initial): init project

$ git reset --hard c56613e
HEAD is now at c56613e add feature C

$ git log --oneline
c56613e (HEAD -> master) add feature C
d25ce61 add feature B
24813e3 add feature A
d7e17b3 init project
```
**Genuine recovery, confirmed**: `reflog` remembered exactly where `HEAD` had been, even though no branch or tag pointed there anymore — and resetting directly to that hash brought all 4 commits back.

![reflog confirming the reset happened, then genuine recovery to the real hash](Screenshots/02-reflog-recovery.png)

### 🔍 Part B — Stash: set aside, confirmed gone, then confirmed restored
```
$ echo "half-finished feature D" >> log.txt
$ git status
modified:   log.txt

$ git stash
Saved working directory and index state WIP on master: c56613e add feature C
$ git status
nothing to commit, working tree clean
$ cat log.txt
init project
add feature A
add feature B
add feature C
```
The change is genuinely gone from the working directory — not hidden, actually removed and set aside.
```
$ git stash list
stash@{0}: WIP on master: c56613e add feature C
$ git stash pop
Dropped refs/stash@{0} ...
$ git status
modified:   log.txt
$ cat log.txt
init project
add feature A
add feature B
add feature C
half-finished feature D
```
**Confirmed brought back exactly** — `pop` both reapplied the change and removed it from the stash list in one step.

![Stash genuinely set aside, then genuinely restored](Screenshots/03-stash-and-pop.png)

### 🔍 Part C — Cherry-pick: blocked, then a placeholder mistake
```
$ git checkout -b hotfix-branch HEAD~3
error: Your local changes to the following files would be overwritten by checkout:
        log.txt
Please commit your changes or stash them before you switch branches.
Aborting
```
A real, correct Git safety check — the leftover "half-finished feature D" change from Part B (never committed or re-stashed) was still sitting in the working directory, and Git correctly refused to risk losing it during a branch switch.
```
$ git cherry-pick abc1234
fatal: bad revision 'abc1234'
```
`abc1234` is the Lab sheet's own literal example placeholder — typed directly into the shell instead of being replaced with a real commit hash from this session's own `git log`. **`hotfix-branch` was never actually created, and the cherry-pick exercise itself never ran.**

![checkout blocked by an uncommitted change; cherry-pick failed on a literal placeholder hash](Screenshots/04-cherry-pick-attempt.png)

### 🔍 Part D — Bisect: the same kind of mistake, one step further in
```
$ git checkout main
error: pathspec 'main' did not match any file(s) known to git
```
This repo's branch is genuinely named `master` (no rename to `main` happened here) — a harmless, quickly-diagnosable mismatch, not a real error.
```
$ for msg in "add feature E" "BUG: break the feature" "add feature F" "add feature G"; do ...; done
[master 4a17eaa] add feature E
[master c2cc064] BUG: break the feature
[master 81c5fab] add feature F
[master f18981d] add feature G
```
Since the leftover "half-finished feature D" line was still uncommitted at this point, it got silently folded into the very first of these new commits (`add feature E`) — `git add log.txt` staged both the old leftover change and the new line together.
```
$ git bisect start
$ git bisect bad HEAD
$ git bisect good <actual-good-commit-hash>
zsh: parse error near `\n'
```
Same root cause as Part C — `<actual-good-commit-hash>` is the Lab's own literal placeholder text, including the angle brackets, which the shell tried (and failed) to interpret as redirection syntax.
```
$ grep -q "BUG" log.txt && git bisect bad || git bisect good
You need to start by "git bisect start"
...
$ git bisect reset
Already on 'master'
```
**The bisect session never had a valid "good" commit set**, so the actual binary search never ran — `bisect reset` cleanly exited a search that had already stalled.

![The same placeholder-text mistake, now blocking bisect's good-commit step](Screenshots/05-bisect-found-it.png)

---

## 🧪 What I Actually Found

- [x] `reset --hard HEAD~2` genuinely "lost" 2 commits — confirmed two ways: a failed retry from the new position, and `reflog`'s own record of the original move
- [x] **`reflog` + `reset --hard <hash>` genuinely recovered all 4 commits** — real, concrete proof that reset never deletes objects, only moves refs
- [x] **`stash`/`stash pop` genuinely worked** — the change was confirmed gone from the working directory, then confirmed restored exactly
- [!] **`checkout -b` correctly failed**, blocked by an uncommitted leftover change from Part B that was never cleaned up
- [!] **`cherry-pick` never actually ran** — the Lab's literal example hash (`abc1234`) was used instead of a real one
- [!] **`bisect`'s good-commit step never completed** — the Lab's literal placeholder text (`<actual-good-commit-hash>`) caused a shell parse error, and the bisect session stalled without ever searching
- [x] The leftover uncommitted change was silently absorbed into a later commit (`add feature E`) once a fresh `git add` + `commit` cycle started

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Does the Failed `HEAD~2` Retry Count as Real Evidence, Rather Than Just a Mistake to Ignore?**
> The command errored out. Why treat that as useful information?

<details>
<summary>My answer</summary>

Because the SPECIFIC way it failed is informative: `HEAD~2` being "unknown" only makes sense if `HEAD` was already sitting somewhere with fewer than 2 ancestors — which is exactly consistent with an earlier, successful reset having already moved it there. An error message's exact wording often reveals more about the actual state of things than just "something went wrong."

</details>

> **🥊 Challenge 2: Why Did `checkout -b` Refuse to Run, When Part B's Stash/Pop Had Already Shown the Change Could Be Safely Set Aside?**
> The same kind of leftover change existed in both cases. Why did Git behave differently?

<details>
<summary>My answer</summary>

Because in Part B, stashing was a deliberate choice — the change was explicitly set aside on purpose. By Part C, that same change had been popped back and left sitting uncommitted, with no further action taken. Git's checkout safety check doesn't know or care that a change was ONCE safely stashed; it only sees the CURRENT state of the working directory, and correctly refuses to risk silently discarding whatever is there right now.

</details>

> **🥊 Challenge 3: Why Do Both Cherry-pick and Bisect Fail for "The Same Reason," Even Though They're Different Commands?**
> `abc1234` and `<actual-good-commit-hash>` look like different mistakes on the surface. What's actually shared between them?

<details>
<summary>My answer</summary>

Both are cases of treating a Lab sheet's illustrative EXAMPLE text as if it were a literal, ready-to-run command — rather than recognizing it as a placeholder meant to be replaced with a real value looked up from the session's own `git log`/`git bisect` output. It's the same underlying habit (copy the example as-is) producing two different surface errors, because the two commands validate their input differently (`cherry-pick` checks if the revision exists at all; the shell itself chokes on the angle brackets before `bisect` even gets a chance to check anything).

</details>

> **🥊 Challenge 4: Is Today Still a Successful Learning Day, Given Half the Exercises Never Actually Completed?**
> Cherry-pick and bisect's real lessons were never demonstrated. Does that make today a failure?

<details>
<summary>My answer</summary>

Not a failure — a different kind of lesson than planned. Reflog and stash were both genuinely, convincingly proven working, which was the harder and more foundational half of today's goal (directly building on Day 01's immutability concept). The cherry-pick/bisect gap is now a clearly understood, specific, fixable thing — substitute real hashes next time — rather than a vague "didn't get to it," which is a much better starting point for actually completing it properly later.

</details>

---

## 🧩 Quick Brain Check

1. Why does the exact wording of an error message sometimes reveal more than just "this failed"?
2. Why did `checkout -b` refuse to run even though the same leftover change had been safely stashed earlier in the session?
3. What's the shared underlying mistake behind both the cherry-pick and bisect failures today?
4. Why is a clearly-diagnosed incomplete exercise more useful going forward than one that's vaguely unfinished?
5. What would the very next two commands need to be to actually complete Part C's cherry-pick exercise from here?

---

## 🐛 Errors / Gotchas I Hit

- **`reset --hard HEAD~2` retried from an already-moved position failed** with "unknown revision" — itself confirming an earlier reset had already succeeded.
- **`checkout -b` correctly refused to run**, blocked by an uncommitted leftover change from Part B.
- **`cherry-pick abc1234` failed** — the Lab's own literal example hash was used instead of a real commit hash.
- **`bisect good <actual-good-commit-hash>` caused a shell parse error** — the Lab's own literal placeholder text, angle brackets included, was typed directly into the shell.
- **`git checkout main` failed** — this repo's branch is genuinely named `master`, a harmless naming mismatch, not a real problem.
- Reflog recovery and stash/pop both worked exactly as intended, with no issues.

---

## 🔐 Security Relevance

Today's repeated placeholder-text mistake is a good, low-stakes example of a much higher-stakes real-world pattern: copying example commands or configuration from documentation without substituting the actual values for your own environment. The exact same habit, applied to something like a security tool's example config (a placeholder API key, a sample IP range, a demo credential) rather than a Git hash, is a genuinely common source of real misconfigurations — catching it here, on a harmless local Git exercise, is good practice for catching it somewhere that would actually matter.

---

## 🧠 Today's Takeaway

Half of today came together exactly as intended: `reflog` and `stash` were both genuinely demonstrated, not just described, directly paying off Day 01's lesson that Git objects don't really disappear. The other half stalled on a clearly-identified, entirely fixable mistake — treating the Lab sheet's illustrative placeholders as literal, copy-paste-ready commands. That's a much more useful outcome than it might look like: the next session knows exactly what to do differently (substitute real hashes from `git log`/`git bisect`'s own output) rather than starting from scratch on cherry-pick and bisect.

---

⬅️ [Back to Git Advanced index](../README.md) | ➡️ Next up: **Git Advanced Day 05 — Phase Retrospective + Mini Capstone**
