# 🏆 Cloud/DevOps Day 20: DevOps Toolchain Capstone

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_20-blue?style=for-the-badge" alt="Day 20"/>
  <img src="https://img.shields.io/badge/CI-passing_%E2%9C%93-success?style=for-the-badge" alt="CI Passing"/>
  <img src="https://img.shields.io/badge/k8s_workload-same_issue_recurred-critical?style=for-the-badge" alt="K8s issue"/>
</p>

> Day 18 finally got a real GitHub Actions screenshot. Day 19 found a genuine `CrashLoopBackOff` caused by a one-shot script inside a Deployment. Today, the CI gap stayed closed — a real, passing run now exists — but the exact same one-shot-script issue from Day 19 shows every sign of recurring in the capstone's own pods.

---

## 🏆 Day 19 Recap — What Kubernetes Basics Taught Me

- All 3 pods cycled through `CrashLoopBackOff`/`Completed` because a one-shot script conflicts with a Deployment's default `restartPolicy: Always`.
- Self-healing itself worked correctly — a deleted pod was immediately replaced — even though the replacement inherited the same root problem.

---

## 🎯 Mission Briefing

Today tied Days 15-19 together: a Dockerfile, a Kubernetes Deployment, and a GitHub Actions workflow, all in one project. The CI piece — the actual point of Days 17/18 — worked and is now genuinely proven with a real passing screenshot. The Kubernetes piece repeated Day 19's unresolved lesson, because the same kind of one-shot app was reused again without being turned into a long-running process first.

```
🏆 MISSION: One Pipeline, Built as Code, Genuinely Verified on GitHub
──────────────────────────────────────────
[x] Day 19's cluster confirmed properly gone (kind get clusters -> none found)
[x] Dockerfile, deployment.yaml (2 replicas), and a new ci.yml all written
[!] A stray `find` result surfaced unrelated-looking filenames - a minor, unexplained oddity
[x] Image built and loaded; since day19-cluster no longer existed, a fresh day20-cluster
    was correctly created via the fallback
[!] Both pods showed "Completed" status almost immediately - the SAME root cause as Day 19
    (a one-shot script inside a Deployment) appears to have recurred, uncorrected
[x] REAL PROOF, FINALLY: GitHub Actions run #28 "Day 20: full toolchain capstone" -
    Status: Success, 25s - a genuine, confirmed passing CI run
[x] Full teardown: deployment deleted, cluster deleted (confirmed via kubectl's own
    "connection refused" once the cluster was gone), image removed
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 20 — CI gap genuinely closed; K8s workload issue recurred unaddressed
```

---

## 💻 What I Actually Found

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day20-capstone`)*

### 🏗️ Step 0 — Confirmed Day 19's cluster was properly gone
```
$ kind get clusters
No kind clusters found.
$ git -C ~/Desktop/kali/tools-journal remote -v
origin  https://github.com/Jeetendra-sanatani/tools-journal.git (fetch/push)
```

### 🔍 Part A — Artifacts written, plus one odd detail
```
$ cat Dockerfile
FROM python:3.12-slim
WORKDIR /app
COPY app.py .
CMD ["python", "app.py"]

$ cat deployment.yaml
spec:
  replicas: 2
  template:
    spec:
      containers:
      - name: day20-capstone-app
        image: day20-capstone-app:latest
        imagePullPolicy: Never

$ cat .github/workflows/ci.yml
name: Day 20 Capstone CI
on:
  push:
    branches: [ main ]
jobs:
  build-and-test:
    steps:
      - uses: actions/checkout@v4
      - run: docker build -t day20-capstone-app .
      - run: docker run day20-capstone-app
      - name: Validate Kubernetes manifest (dry run)
        run: |
          curl -Lo kubectl "https://dl.k8s.io/release/v1.31.0/bin/linux/amd64/kubectl"
          ./kubectl apply --dry-run=client -f deployment.yaml --validate=false
```
The Dockerfile is a plain 3-step build — the same minimal, one-shot pattern as Day 15/19, carried forward unchanged.

A stray `find . -maxdepth 3 -type f` turned up filenames like `00-target-confirmation.txt`, `01-full-portscan.txt`, `02-smb-enum.txt` — these look like leftover files from the **Pentesting phase**, not anything related to today's capstone. Worth flagging as an odd, unexplained detail rather than ignoring it.

### 🔍 Part B — Built, deployed, and the same crash risk reappeared
```
$ docker build -t day20-capstone-app:latest .
[+] Building 1.8s (8/8) FINISHED
CACHED [2/3] WORKDIR /app
=> naming to docker.io/library/day20-capstone-app:latest

$ kind load docker-image day20-capstone-app:latest --name day19-cluster 2>/dev/null || \
  (kind create cluster --name day20-cluster && kind load docker-image day20-capstone-app:latest --name day20-cluster)
Creating cluster "day20-cluster" ...
 ✓ Ensuring node image (kindest/node:v1.31.0)
 ✓ Preparing nodes
 ✓ Starting control-plane
 ✓ Installing CNI
 ✓ Installing StorageClass
Set kubectl context to "kind-day20-cluster"

$ kubectl apply -f deployment.yaml
deployment.apps/day20-capstone-app created

$ kubectl get pods -l app=day20-capstone-app -o wide
NAME                                    READY   STATUS      RESTARTS    AGE
day20-capstone-app-6cffc7fb47-72cq4     0/1     Completed   1 (5s ago)  6s
day20-capstone-app-6cffc7fb47-djtnv     0/1     Completed   1 (5s ago)  6s
```
Since `day19-cluster` no longer existed (confirmed in Step 0), the fallback correctly created a **fresh `day20-cluster`** instead — exactly as the command was designed to handle. **But both pods immediately show `Completed`, with a restart already counted** — the exact same early-stage signature Day 19 showed right before escalating into `CrashLoopBackOff`. The Dockerfile here is just as minimal as Day 19's, so this is almost certainly the same root cause recurring, uncorrected from last time.

### 🔍 Part C — Real, confirmed proof the pipeline runs on GitHub
This is the actual headline result of today: a genuine screenshot of the GitHub Actions tab.
```
Day 20: full toolchain capstone   #28
Status: Success ✅        Total duration: 25s
build-and-test: ✅ (20s)
```
Terminal overlay confirms the workflow was placed correctly this time — inside the real `tools-journal` clone's own `.github/workflows/day20-capstone.yml`, not a separate nested folder like Day 17's original mistake. `git status` shows clean, `git branch --show-current` confirms `main`. The same harmless Node.js 20 deprecation annotation appears again (platform noise, not a defect).

**This directly closes the loop Day 17 opened and Day 18 diagnosed**: the workflow is genuinely running, on GitHub's own infrastructure, and genuinely passing.

### 🔍 Part D — Teardown
```
$ kubectl delete -f deployment.yaml
deployment.apps "day20-capstone-app" deleted from default namespace

$ kind delete cluster --name day20-cluster 2>/dev/null || kind delete cluster --name day19-cluster

$ docker rmi day20-capstone-app:latest
Untagged: day20-capstone-app:latest
Deleted: sha256:f55c3ce884dd14fce9886d02de9586d356e04d7a57d4d4905144e78f71da0312

$ kubectl get pods
E1215 ... "Unhandled Error" err="couldn't get current server API group list: ... dial tcp [::1]:8080: connect: connection refused"
The connection to the server localhost:8080 was refused - did you specify the right host or port?
```
Cluster deletion confirmed **indirectly but validly**: `kubectl get pods` now fails with a connection-refused error rather than returning an empty list, because there's no cluster left for `kubectl` to even reach. The image was confirmed untagged and deleted.

---

## 🧪 What I Actually Found

- [x] Day 19's cluster confirmed properly gone before today's work began
- [x] Dockerfile, `deployment.yaml`, and a new CI workflow all written correctly
- [!] **A stray `find` result surfaced unrelated, Pentesting-phase-looking filenames** — unexplained, flagged rather than ignored
- [x] Fallback cluster-creation logic worked exactly as designed, correctly detecting `day19-cluster` was gone and creating `day20-cluster` instead
- [!] **Both capstone pods showed the same early "Completed" signature as Day 19's unresolved crash-loop issue** — the one-shot `app.py`/`Dockerfile` pattern was carried forward unchanged, so the same root cause likely recurred
- [x] **Real, confirmed GitHub Actions success** — run #28, `Success`, 25s — genuine proof the pipeline runs and passes on GitHub's own infrastructure, closing Day 17/18's gap for good
- [x] Full teardown completed; cluster deletion confirmed indirectly via `kubectl`'s own connection-refused error afterward

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Does the Capstone's Pod Behavior Matter, Even Though It Wasn't the Main Point of Today?**
> CI was the real focus today. Why dwell on the pods again?

<details>
<summary>My answer</summary>

Because carrying forward an unfixed issue into a new project, without noticing or addressing it, is itself worth catching — Day 19 clearly diagnosed the cause (a one-shot script fighting a Deployment's restart policy), and today's capstone reused the exact same pattern without applying that lesson. Documenting the recurrence honestly is more useful than letting it quietly repeat unremarked.

</details>

> **🥊 Challenge 2: Why Does a Real GitHub Actions Screenshot Matter So Much More Than Day 17's Local Success Message?**
> Both "prove" the pipeline works, in some sense. Why is one worth so much more than the other?

<details>
<summary>My answer</summary>

Because Day 17's local success only proved the Docker build and script worked on this one machine — it said nothing about whether GitHub's own infrastructure could even see, trigger, or correctly execute the workflow, which turned out to be genuinely broken (Day 18's repo-root discovery). Today's screenshot is proof of the actual, specific thing that matters: GitHub's real runners, running this real workflow, reporting a real, verifiable result.

</details>

> **🥊 Challenge 3: Why Treat the Stray Pentesting-Looking Filenames as Worth Mentioning Rather Than Ignoring?**
> They're clearly unrelated to today's actual work. Why not just leave them out of the writeup?

<details>
<summary>My answer</summary>

Because an unexplained result — even one that seems obviously irrelevant — is exactly the kind of thing that's cheap to note now and potentially expensive to have silently missed later (a scoping mistake in a command, a misplaced directory, cross-contamination between project folders). Noting it honestly costs one sentence; investigating it properly is a cheap follow-up, but only if it's written down in the first place.

</details>

> **🥊 Challenge 4: What's the Single Fix That Would Resolve Both of Today's K8s-Related Findings?**
> Both the crash-loop and the stray-file oddity point at something. What's the one next step?

<details>
<summary>My answer</summary>

Swap the capstone's `app.py` for a genuinely long-running process (Day 16's Flask-style app, rather than Day 15/19's print-and-exit script) before any future Kubernetes deployment — that single change would resolve the recurring crash-loop at its actual root, rather than at the symptom level, and is now a known, well-understood fix carried forward from Day 19's own diagnosis.

</details>

---

## 🧩 Quick Brain Check

1. Why does reusing an unfixed pattern from an earlier day matter, even in an unrelated day's capstone?
2. Why is a real platform screenshot stronger evidence than a local success message, specifically for CI?
3. What's the value of noting an unexplained, seemingly-irrelevant result rather than silently discarding it?
4. Why does `kubectl get pods` failing with a connection error still count as valid confirmation a cluster is gone?
5. What's the one concrete change that would make today's capstone pods actually reach `Running`?

---

## 🐛 Errors / Gotchas I Hit

- **The same one-shot-script crash-loop pattern from Day 19 likely recurred** in the capstone's pods — not newly investigated today, but a real, carried-forward gap worth fixing before the next Kubernetes-involving day.
- **A stray `find` command turned up unrelated, Pentesting-phase-looking filenames** — unexplained, flagged honestly rather than dismissed.
- Everything else — the fallback cluster-creation logic, the CI workflow's placement and execution, and the full teardown — worked exactly as intended.

---

## 🔐 Security Relevance

Today is a good example of why fixing a known issue matters even when it isn't the day's main focus: an unaddressed `CrashLoopBackOff` in a real deployment can mask a more serious problem behind "oh, that's just the app" — the same diagnostic discipline from Day 19 (actually checking restart counts and reasons, not just restarting and hoping) needs to be applied every time a crash-loop reappears, not just the first time it's diagnosed.

---

## 🧠 Today's Takeaway

The real win today is concrete and hard-won: after Day 17's silent failure and Day 18's root-cause fix, a genuine, screenshot-confirmed GitHub Actions success now exists for this toolchain — the actual proof this two-day arc was working toward. Alongside that win, Day 19's Kubernetes lesson resurfaced unaddressed, a reminder that diagnosing a problem once doesn't automatically prevent it from recurring in the next project that reuses the same pattern.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 21**
