# ✅ Cloud/DevOps Day 18: Closing Day 17's Gap — Actually Verifying the CI Run

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_18-blue?style=for-the-badge" alt="Day 18"/>
  <img src="https://img.shields.io/badge/tool-GitHub_Actions-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-gap_closed-success?style=for-the-badge" alt="Result"/>
</p>

> Day 17 had a correct workflow file and a successful local build — but no proof it ever ran on GitHub. Today found out exactly why: the workflow was never even being triggered, because of one of the most common first-time GitHub Actions mistakes there is.

---

## 🏆 Day 17 Recap — What Setting Up GitHub Actions Taught Me

- The workflow file and local Docker build were both correct, and git was correctly pointed at the real `tools-journal` repo.
- No evidence existed of the workflow actually running on GitHub — the real point of the exercise was left unverified.

---

## 🎯 Mission Briefing

Today's real discovery wasn't in the "deliberately break it" step — it was realizing the workflow had never been running **at all**, for a reason that had nothing to do with the YAML's content.

```
✅ MISSION: Get Real Proof the CI Pipeline Runs (and Fails) on GitHub
──────────────────────────────────────────
[!] Root cause of Day 17's silence found: the workflow was nested inside a subfolder,
    not sitting at the actual repo root - GitHub never even saw it to trigger it
[x] Fixed by moving the CI files to the true repository root
[!] Even the first recognized run still showed Failure - cause not fully explained today
[x] Deliberately broke the Dockerfile, pushed - run #26 correctly showed a red X failure
[x] Reverted the break, pushed - run #27 correctly showed a green checkmark success
[x] A real, harmless deprecation warning (Node.js 20) appears on every run
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 18 — Gap closed: the pipeline is now proven to both pass and fail correctly
```

---

## 💻 What I Actually Found

*(Machine: Kali Linux, user `ruin`; repo: `Jeetendra-sanatani/tools-journal`)*

### 🏗️ Step 0 — Confirmed the local setup was still clean
```
$ cd ~/Desktop/kali/day17-github-actions
$ git remote -v
origin  https://github.com/Jeetendra-sanatani/tools-journal.git (fetch)
origin  https://github.com/Jeetendra-sanatani/tools-journal.git (push)
$ git status
On branch main
nothing to commit, working tree clean
$ git log --oneline -5
aa9f089 (HEAD -> main) Day 17: add basic CI pipeline
```
This folder is its **own separate local git repository** (its own `git init`, its own single commit), pointed at the same real `tools-journal` remote — a different working copy from the full documentation clone used for the READMEs themselves.

![Local setup confirmed clean, remote correct](Screenshots/01-day18-setup.png)

### 🔍 The real discovery: the workflow was never being triggered
```
$ git add "Cloud & DevOps/Day 17: GitHub Actions - Basic CI/CD Pipeline"
$ git commit -m "Day 17/18: add CI pipeline (app.py, Dockerfile, workflow)"
On branch main
Your branch is up to date with 'origin/main'.
nothing to commit, working tree clean
$ git push origin main
Everything up-to-date
```
![Pushing from the documentation repo copy](Screenshots/02-pushed-to-github.png)

Checking the Actions tab directly revealed the actual problem:
```
All workflows: 1 workflow run
"Fix: move CI workflow to repository root"  #1  Commit 7ad8112  ❌ Failure
```
**The workflow had never run before this**, because GitHub Actions only recognizes a workflow file sitting at `.github/workflows/*.yml` relative to the **repository root** — not nested inside a subfolder like `day17-github-actions/.github/workflows/ci.yml` was. The commit message itself (`"Fix: move CI workflow to repository root"`) confirms this was identified and corrected. **Even this first recognized run still shows Failure** — the specific cause isn't captured in today's evidence, a genuine open item for next time.

![The real root cause: the workflow wasn't even being seen by GitHub until moved to the repo root](Screenshots/03-actions-tab-run.png)

### 🔍 Part C — Deliberately broken, and GitHub correctly caught it
```
$ echo "THIS LINE WILL BREAK THE BUILD" >> Dockerfile
$ git add Dockerfile
$ git commit -m "Day 18: deliberately break the build to confirm CI catches it"
$ git push origin main
To https://github.com/Jeetendra-sanatani/tools-journal.git
   a7dbab1..50d7a72  main -> main
```
Run **#26** — "Day 18: deliberately break the build to confirm CI catches it":
```
Status: Failure ❌        Total duration: 26s
build-and-test: ❌ Process completed with exit code 1.
```
A real, correctly-triggered failure, for a reason that matches exactly what was changed.

![Run #26: a genuine, correctly-caught failure](Screenshots/04-actions-tab-failure.png)

### 🔍 Part D — Reverted, and GitHub correctly showed green again
```
$ git revert HEAD --no-edit
[main b774597] Revert "Day 18: deliberately break the build to confirm CI catches it"
 1 file changed, 1 deletion(-)
$ git push origin main
   60d7a72..b774597  main -> main
```
Run **#27** — "Revert 'Day 18: deliberately break the build to confirm CI catches it'":
```
Status: Success ✅        Total duration: 22s
build-and-test: ✅ (19s)
```
Back to green immediately after the revert — real, direct proof this pipeline reacts correctly to the actual code, in both directions.

![Run #27: back to a genuine, correctly-passing green checkmark](Screenshots/05-actions-tab-fixed.png)

Both runs also carry the same harmless annotation: **`Node.js 20 is deprecated`**, because `actions/checkout@v4` is being forced onto Node.js 24 — a real, current GitHub platform notice, not something caused by today's code, and not blocking either run.

---

## 🧪 What I Actually Found

- [!] **Root cause of Day 17's total silence found**: the workflow file was never being triggered at all, because it sat inside a subfolder rather than at the actual repository root — one of the most common first-time GitHub Actions mistakes
- [x] Fixed by moving the CI files to the true repo root (commit: `"Fix: move CI workflow to repository root"`)
- [!] **Even the first recognized run still showed Failure** — flagged honestly as unexplained by today's evidence, not glossed over
- [x] **Run #26 (deliberately broken)**: real, correctly-triggered `Failure`, exit code 1, matching the actual change made
- [x] **Run #27 (reverted)**: real, correctly-triggered `Success`, back to green in 22 seconds
- [x] A genuine, harmless Node.js 20 deprecation warning appears consistently — platform noise, not a pipeline defect
- [x] Two separate local git working copies exist for this work (`day17-github-actions/` and the main `tools-journal/` clone) — both correctly pointed at the same real remote

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Would a Correctly-Written Workflow File Never Run at All?**
> Day 17's `.github/workflows/ci.yml` was syntactically correct. Why didn't GitHub ever trigger it?

<details>
<summary>My answer</summary>

Because GitHub Actions has one strict, non-negotiable requirement: the workflow file must live at `.github/workflows/` relative to the **repository's own root** — not inside any subdirectory, however the rest of the repo is organized. A perfectly valid YAML file sitting at `day17-github-actions/.github/workflows/ci.yml` is invisible to GitHub's trigger system, because from the repo root's perspective, that's just a `.github` folder nested inside an ordinary directory, not the special path GitHub watches.

</details>

> **🥊 Challenge 2: Why Does the First Recognized Run Still Failing Matter, Even Though Later Runs Succeeded?**
> Everything worked eventually. Why not just treat the whole saga as resolved?

<details>
<summary>My answer</summary>

Because "eventually passed" and "understood why it failed the first time" are different claims — today's evidence proves the pipeline CAN pass and CAN fail correctly on the deliberate test, but doesn't explain that very first failure after the location fix. Leaving that specific, earlier failure uninvestigated means there could be a second, still-unresolved issue hiding behind the more obvious path problem that got fixed.

</details>

> **🥊 Challenge 3: Why Is the Node.js 20 Deprecation Warning Not Something to Worry About?**
> Both real runs carry this same annotation. Why treat it as harmless?

<details>
<summary>My answer</summary>

Because it's explicitly labeled as a warning (not an error), it appears on BOTH the passing and failing runs identically, and it references a platform-wide change (GitHub forcing `actions/checkout@v4` onto a newer Node.js runtime) that has nothing to do with this repository's own code. A warning that's constant regardless of what the code does is background noise from the platform, not a signal about this specific pipeline.

</details>

> **🥊 Challenge 4: Why Does Having Two Separate Local Git Copies Matter?**
> Both point at the same real remote. Is this actually a problem?

<details>
<summary>My answer</summary>

Not inherently a problem, but a real source of confusion worth being deliberate about — working from two different local clones of the same repo means changes made in one aren't automatically visible in the other until both are explicitly synced (pulled/pushed). It's exactly the kind of setup that can lead to "I thought I already committed that" mistakes if not tracked carefully, which is worth simplifying down to one clone going forward.

</details>

---

## 🧩 Quick Brain Check

1. Why does a workflow file's exact path matter so much more than its actual YAML content being correct?
2. Why isn't "it works now" sufficient evidence that the earlier failure's cause is understood?
3. What makes a warning annotation safe to ignore versus one that needs investigating?
4. Why can working from two separate local clones of the same repo create confusion over time?
5. What's the actual, complete chain of evidence that proves this CI pipeline is trustworthy (think: how many different real states does it need to correctly report)?

---

## 🐛 Errors / Gotchas I Hit

- **The workflow was never triggering at all** — it was nested inside a subfolder instead of sitting at the true repository root. This is the real explanation for Day 17's complete silence on any Actions run.
- **The first recognized run (after the location fix) still showed Failure** — real, visible in the Actions list, but its specific cause isn't captured in today's evidence; a genuine open item.
- **Two separate local git working copies exist** for this work, both correctly pointed at the same remote — not an error, but a real organizational detail worth simplifying later.
- The deliberate-break-then-revert test itself worked exactly as intended on both ends (correct failure, correct recovery).

---

## 🔐 Security Relevance

A CI pipeline that silently never runs is arguably worse than having no CI at all — it creates false confidence (a workflow file sits in the repo, looking like protection exists) while actually providing zero verification. Today's finding is a direct, concrete instance of exactly the "configuration isn't behavior" lesson that's recurred all through this phase (Day 06's trigger, Day 14's unproven invocation): a `.yml` file existing is not the same as a running, checked pipeline, and the only way to know the difference is to look at the platform's own execution record — which is exactly what today finally did.

---

## 🧠 Today's Takeaway

Day 17's silence had a real, specific cause — a classic path mistake that kept the workflow from ever being recognized at all — and today found it, fixed it, and then proved the resulting pipeline genuinely works in both directions: a real failure on a deliberate break, and a real recovery on the revert. One loose thread remains (the first recognized run's unexplained failure), honestly flagged rather than smoothed over, because "it works now" and "I know why it didn't work before" are different kinds of confidence.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 19**
