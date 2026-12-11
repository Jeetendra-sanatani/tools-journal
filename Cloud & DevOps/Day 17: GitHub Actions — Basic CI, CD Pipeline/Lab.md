# ⚙️ Cloud/DevOps Day 17: GitHub Actions — Basic CI/CD Pipeline

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_17-blue?style=for-the-badge" alt="Day 17"/>
  <img src="https://img.shields.io/badge/tool-GitHub_Actions-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-setup_done;_CI_run_unverified-informational?style=for-the-badge" alt="Result"/>
</p>

> Day 16 proved two containers could genuinely talk to each other. Day 17 was supposed to prove something similar for CI — that a workflow actually runs (and fails) on GitHub, not just locally. The workflow and the local build are solid; whether it actually ran on GitHub wasn't captured.

---

## 🏆 Day 16 Recap — What Docker Compose Taught Me

- A hit counter and a web server's own access log together proved two containers were genuinely networked, not just both running.
- `docker compose down` tore down both containers and the shared network in one command.

---

## 🎯 Mission Briefing

Today's goal was a basic CI pipeline: a workflow file, tested locally first, then pushed and watched running (and deliberately failing) on GitHub itself. The workflow file and local verification came together correctly. The git remote was confirmed pointing at the real `tools-journal` repo. What's missing from today's evidence is any actual screenshot of the GitHub Actions tab — no passing run, no failing run.

```
⚙️ MISSION: A Workflow That Actually Runs (and Fails) on GitHub
──────────────────────────────────────────
[x] Workspace set up; Day 15's Dockerfile and (ultimately) its app.py content reused
[x] .github/workflows/ci.yml written correctly (checkout, build, run, basic lint step)
[x] Local build + run tested BEFORE trusting it to CI - matched Day 15's image exactly (cached layers)
[x] git remote correctly set to the real https://github.com/Jeetendra-sanatani/tools-journal.git
[x] A fresh clone of that real repo confirms all 15 earlier days' READMEs are already live on GitHub
[ ] The actual push-and-watch-it-run-on-GitHub step (Part C) was never captured
[ ] The deliberate-break-and-watch-it-fail step (Part D) was never captured
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 17 — Local pieces solid; the actual CI execution is unverified
```

---

## 💻 What I Actually Ran

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day17-github-actions`)*

### 🏗️ Step 0 — Workspace set up
```
$ mkdir -p ~/Desktop/kali/day17-github-actions/.github/workflows
$ cp ~/Desktop/kali/day15-docker/app.py . 2>/dev/null || echo 'print("Hello from Day 17 CI")' > app.py
$ cp ~/Desktop/kali/day15-docker/Dockerfile . 2>/dev/null
$ ls -la
app.py (97 bytes)   Dockerfile (74 bytes)   .github/
```
![Workspace set up](Screenshots/01-github-actions-setup.png)

### 🔍 Part A — The workflow file
```
$ cat .github/workflows/ci.yml
name: Day 17 CI Pipeline
on:
  push:
    branches: [ main ]
  pull_request:
    branches: [ main ]
jobs:
  build-and-test:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout code
        uses: actions/checkout@v4
      - name: Build Docker image
        run: docker build -t day17-ci-app .
      - name: Run the container
        run: docker run day17-ci-app
      - name: Lint the Dockerfile (basic check)
        run: |
          test -f Dockerfile || (echo "No Dockerfile found!" && exit 1)
          echo "Dockerfile present - basic check passed"
```
Written correctly on the first attempt, matching the plan exactly.

![Workflow file written correctly](Screenshots/02-workflow-file.png)

### 🔍 Part B — Local build and run, tested before trusting it to CI
```
$ docker build -t day17-ci-app .
[+] Building 2.5s (8/8) FINISHED
CACHED [2/3] WORKDIR /app
CACHED [3/3] COPY app.py .
=> naming to docker.io/library/day17-ci-app

$ docker run day17-ci-app
Hello from inside a container! Current time: 2026-12-09 12:23:17.696248
```
**The build reused cached layers and produced the exact same output as Day 15's original app** (the datetime message, not the fallback one-liner) — confirming Day 15's `app.py` was successfully reused after all, byte-for-byte, despite the Step 0 command's `cp` having an uncertain outcome at the time.

![Local build and run, matching Day 15's output exactly](Screenshots/03-local-build-test.png)

### 🔍 Part C — Git configured, pointing at the real repo
```
$ git config --global user.name "Jeetendra-sanatani"
$ git config --global user.email "jeetendrakushwah957@gmail.com"
$ git remote set-url origin https://github.com/Jeetendra-sanatani/tools-journal.git
$ git remote -v
origin  https://github.com/Jeetendra-sanatani/tools-journal.git (fetch)
origin  https://github.com/Jeetendra-sanatani/tools-journal.git (push)
$ git status
On branch main
nothing to commit, working tree clean
$ git branch -M main
```
Git identity and remote correctly configured, pointing at the real `tools-journal` repository.

![Git configured correctly, pointing at the real repo](Screenshots/04-git-remote-setup.png)

### 🔍 Part D — What's actually confirmed: the real repo already has 15 days of work
```
$ cd ~/Desktop/kali
$ git clone https://github.com/Jeetendra-sanatani/tools-journal.git
Receiving objects: 100% (3405/3405), 120.72 MiB | 16.33 MiB/s, done.

$ ls "tools-journal/Cloud & DevOps"
'Day 01: LocalStack Setup + AWS CLI Basics (S3 + IAM)'   'Day 09: SNS + SQS - Messaging & Decoupling'
'Day 02: EC2 + VPC Concepts, DynamoDB Hands-On'           'Day 10: Terraform for SNS + SQS - Messaging as Code'
'Day 03: IAM Deep Dive - Policies, Roles & Least Privilege'  'Day 11: Properly Enable Logs + Verify Lambda Execution Ou...'
'Day 04: Lambda Functions - Serverless Basics'            'Day 12: Extending cloudaudit.sh - Check 3: Dangerous Trus...'
'Day 05: S3 Security Misconfigurations - Bucket Policies & Public Access'   'Day 13: Properly Testing Check 2 (IAM Policy Wildcards)'
'Day 06: S3 Event-Driven Lambda - Connecting the Dots'    'Day 14: Two-Week Capstone - Terraform-Powered Serverless...'
'Day 07: Mini Cloud Security Audit'                       'Day 15: Docker Fundamentals - Building Your Own Container'
'Day 08: Terraform Basics with LocalStack'
```
**This is genuinely confirmed, good news**: a fresh clone of the real repo shows all 15 earlier days' folders already live on GitHub. **What's NOT in today's evidence is anything from the Actions tab itself** — no screenshot of a workflow run, passing or failing, after today's code was actually pushed. The filename intended for this step suggested a captured failure, but the actual content here is just the clone and folder listing — unrelated to a CI run's pass/fail status.

![A fresh clone confirms all 15 earlier days already live on GitHub](Screenshots/05-repo-clone-confirmed.png)

---

## 🧪 What I Actually Found

- [x] Workflow file (`.github/workflows/ci.yml`) written correctly
- [x] Local build/run tested successfully before pushing, exactly as the Lab recommended
- [x] Day 15's original `app.py` content was confirmed reused (matching cached build output), despite an uncertain `cp` result at Step 0
- [x] Git identity and remote correctly configured, pointing at the real `tools-journal` repository
- [x] **Confirmed independently**: all 15 earlier days' work is genuinely live on GitHub (via a fresh clone)
- [ ] **No evidence of the workflow actually running on GitHub** — no Actions tab screenshot, passing or failing
- [ ] **The deliberate-break-and-watch-it-fail step was never captured**

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Doesn't a Correctly-Written Workflow File Prove the Pipeline Works?**
> `.github/workflows/ci.yml` is syntactically correct and matches the plan exactly. Isn't that enough?

<details>
<summary>My answer</summary>

No — a workflow file is just configuration describing what *should* happen; it doesn't prove GitHub's runners actually execute it successfully. The same lesson as Day 06's trigger (configuration isn't behavior) applies directly here: the only real proof is watching an actual run complete, which requires a push and a look at the Actions tab — neither of which happened in today's captured evidence.

</details>

> **🥊 Challenge 2: Why Does the Local Build Matching Day 15's Exact Output Matter?**
> The Step 0 `cp` command for `app.py` had an uncertain result. How does the later build output resolve that?

<details>
<summary>My answer</summary>

Because the actual output — the exact datetime-based message, not the fallback one-liner — is direct, observable proof of which file ended up in the image, regardless of what the earlier `cp` command's exit status implied. Trusting the final, observable result over an ambiguous intermediate step is a more reliable way to know what actually happened.

</details>

> **🥊 Challenge 3: Why Treat "The Repo Already Has 15 Days of Work" as Good News Separate From Today's Unproven CI Run?**
> Both are about the same repo. Why keep them as separate findings?

<details>
<summary>My answer</summary>

Because they answer different questions: the clone confirms the repo's existing CONTENT is correctly published, which says nothing about whether today's NEW workflow file actually executes correctly when pushed. Conflating "the repo is in good shape" with "today's CI pipeline works" would be exactly the kind of unearned confidence this whole project has tried to avoid.

</details>

> **🥊 Challenge 4: What's the One Thing That Would Actually Finish Today's Mission?**
> Everything local is ready. What's the smallest next step?

<details>
<summary>My answer</summary>

Push today's `.github/workflows/ci.yml` (and the rest of this folder) to the real repo, then open the Actions tab and take an actual screenshot of the run — ideally once passing, and once after deliberately breaking something (as the Lab's Part D planned) to confirm it correctly reports failure too. Until that screenshot exists, the CI pipeline's core claim — "this actually checks something on GitHub" — remains unverified.

</details>

---

## 🧩 Quick Brain Check

1. Why is a syntactically correct workflow file not the same as a proven-working CI pipeline?
2. Why trust the final build's actual output over an earlier command's ambiguous result?
3. Why keep "the repo's existing content is fine" separate from "today's new pipeline works"?
4. What's the minimum evidence needed to actually prove a GitHub Actions workflow ran successfully?
5. Why does seeing a pipeline correctly FAIL on a deliberately broken push matter just as much as seeing it pass?

---

## 🐛 Errors / Gotchas I Hit

- **Step 0's `cp` of Day 15's `app.py` had an uncertain outcome** — resolved later by the build's actual output matching Day 15's exact content, but worth noting the ambiguity rather than assuming success from the command alone.
- **No evidence exists of the workflow actually running on GitHub** — neither a passing run nor the deliberately-broken failing run from the Lab's Part D were captured this session.
- Everything that WAS captured (workflow file, local build/run, git configuration, the repo clone) worked correctly.

---

## 🔐 Security Relevance

A CI pipeline's actual value is in automatically catching problems before they reach anyone else — but that value only exists if the pipeline is confirmed to genuinely run and genuinely fail when it should. A workflow file that looks correct but has never been observed running (or failing) on real infrastructure is, from a trust perspective, in the same category as an audit script that's never been tested against real dangerous data (exactly Day 07's original Check 2 problem) — plausible, but unproven.

---

## 🧠 Today's Takeaway

Every local piece of today's CI pipeline came together correctly: a well-formed workflow file, a local build/run that matched Day 15's output exactly, and git correctly pointed at the real, already-populated `tools-journal` repository. What's missing is the actual point of the exercise — proof that this workflow runs (and correctly fails) on GitHub's own infrastructure. That's a clean, specific next step, not a failure of today's work: push it, open the Actions tab, and screenshot what's actually there.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 18**
