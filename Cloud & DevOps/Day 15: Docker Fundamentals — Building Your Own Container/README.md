# 🐳 Cloud/DevOps Day 15: Docker Fundamentals — Building Your Own Container

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_15-blue?style=for-the-badge" alt="Day 15"/>
  <img src="https://img.shields.io/badge/tool-Docker_28.5.2-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-beginner-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-clean_success_%2B_bonus_find-success?style=for-the-badge" alt="Result"/>
</p>

> The capstone closed out two weeks of AWS/LocalStack work. Day 15 steps back to the tool underneath all of it — and in the process of just listing existing containers, accidentally explained one of Day 11's open questions.

---

## 🏆 Capstone Recap — What the Two-Week Pipeline Taught Me

- `cloudaudit.sh` correctly audited a brand-new pipeline it had never seen, including a role built just for that session.
- The S3 bucket's creation was the slowest instance yet of a now three-times-confirmed Terraform slowdown pattern.

---

## 🎯 Mission Briefing

Today moved away from AWS entirely to look at Docker itself — the tool that's been quietly running `localstack` in the background since Day 01. Building, running, and cleaning up a tiny container of my own went exactly as planned, and `docker ps -a` turned up something genuinely useful along the way.

```
🐳 MISSION: Build and Run My Own Container, Start to Finish
──────────────────────────────────────────
[x] Docker confirmed (28.5.2); docker ps -a revealed a real clue about Day 11's open question
[x] app.py + Dockerfile written correctly
[x] Image built: 119MB, based on python:3.12-slim
[x] Container ran, printed its message, and exited with status 0 - as expected
[x] docker logs read correctly from the STOPPED container
[x] Full cleanup: container and image removed; localstack's container kept running throughout
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 15 — Clean, fully successful session, plus a retroactive answer to Day 11
```

---

## 💻 What I Actually Ran

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day15-docker`)*

### 🏗️ Step 0 — Docker confirmed, and an unexpected clue about Day 11
```
$ docker --version
Docker version 28.5.2+dfsg4

$ docker ps -a | head -5
CONTAINER ID   IMAGE          STATUS                 NAMES
ab96d91c58cf   b8d447a4eea2   Exited (0) 5 days ago  localstack-lambda-day11logtestfunction-2db43644b166b2ef60baa4d1371f9468
566da3bbd9a5   localstack/localstack:3.4   Up 3 hours (healthy)   localstack
0b483c7cc310   b8d447a4eea2   Exited (0) 5 days ago  localstack-lambda-day11logtestfunction-fffa700d3da1f714210b406e4aefef1b
bb74fc80f51d   percona/mongodb_exporter:0.44.0   Exited (2) 2 months ago   rocketchat-compose-mongodb-exporter-1
```
**This retroactively answers Day 11's open question.** Day 11 found two separate invocation cycles in one CloudWatch log stream and couldn't explain why from a single `invoke` command. Here's the answer: **LocalStack runs each Lambda invocation in its own disposable Docker container** — `localstack-lambda-day11logtestfunction-<hash>`, one per invocation, both now `Exited (0)`. Two invocations meant two separate ephemeral containers, which is exactly what produced two separate log stream entries.

![docker ps -a reveals LocalStack's per-invocation Lambda containers](Screenshots/01-docker-setup.png)

### 🔍 Part A — `app.py` and `Dockerfile`
```
$ cat app.py
import datetime
print(f"Hello from inside a container! Current time: {datetime.datetime.now()}")

$ cat Dockerfile
FROM python:3.12-slim
WORKDIR /app
COPY app.py .
CMD ["python", "app.py"]
```
![app.py and Dockerfile written](Screenshots/02-dockerfile-written.png)

### 🔍 Part B — Image built successfully
```
$ docker build -t day15-hello-app .
[+] Building 8.8s (8/8) FINISHED
 => [1/3] FROM docker.io/library/python:3.12-slim
 => [2/3] WORKDIR /app
 => [3/3] COPY app.py .
 => writing image sha256:91d50af83c900ec99ef4661d98d708dd3f379d2f8435456839917185e708d88c
 => naming to docker.io/library/day15-hello-app

$ docker images | grep day15-hello-app
day15-hello-app   latest   91d50af83c90   5 seconds ago   119MB
```
Built cleanly in 8.8 seconds, final image size **119MB**.

![Image built successfully, 119MB](Screenshots/03-docker-build.png)

### 🔍 Part C — Container ran, printed, and exited correctly
```
$ docker run day15-hello-app
Hello from inside a container! Current time: 2026-12-09 09:52:39.923806

$ docker run --name day15-persistent day15-hello-app
Hello from inside a container! Current time: 2026-12-09 09:52:46.061841

$ docker ps -a | grep day15-persistent
ba62ac9dc3da   day15-hello-app   "python app.py"   8 seconds ago   Exited (0) 7 seconds ago   day15-persistent

$ docker logs day15-persistent
Hello from inside a container! Current time: 2026-12-09 09:52:46.061841
```
Ran twice, printed the expected message both times, and **exited with status `0`** immediately after — because the container's only process (`python app.py`) finished running. `docker logs` correctly read the message back from the now-stopped container.

![Container ran, printed its message, exited (0) as expected](Screenshots/04-container-run.png)

### 🔍 Part D — Full cleanup, compared against `localstack`'s long-running container
```
$ docker rm 502282de6129
$ docker rmi day15-hello-app
Untagged: day15-hello-app:latest
Deleted: sha256:91d50af83c900ec99ef4661d98d708dd3f379d2f8435456839917185e708d88c

$ docker images | grep day15-hello-app
(nothing)

$ docker ps | grep localstack
566da3bbd9a5   localstack/localstack:3.4   Up 3 hours (healthy)   localstack
```
Container and image both removed and confirmed gone, while `localstack`'s container — a genuinely different kind of image running a persistent server process — kept running the entire time, untouched.

![Full cleanup: container + image removed, localstack still running](Screenshots/05-docker-cleanup.png)

---

## 🧪 What I Actually Found

- [x] Docker confirmed working (`28.5.2+dfsg4`)
- [x] **`docker ps -a` explained Day 11's unresolved "two invocation cycles" question** — LocalStack runs each Lambda invocation in its own disposable container
- [x] `app.py`/`Dockerfile` written correctly, image built cleanly (119MB, `python:3.12-slim` base, 8.8s build)
- [x] Container ran, printed the expected message, and exited with status `0`
- [x] `docker logs` correctly read output from a stopped (not running) container
- [x] Full cleanup confirmed: container and image removed; `localstack`'s own container, a long-running server, kept going the entire time

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Does Day 15's `docker ps -a` Output Retroactively Explain Day 11's Mystery?**
> Day 11 never ran `docker ps -a` itself. How does today's unrelated check answer that old question?

<details>
<summary>My answer</summary>

Because the evidence (the two ephemeral `localstack-lambda-day11logtestfunction-*` containers) was sitting there on disk the whole time, left over from Day 11's session — it just wasn't checked until today's unrelated Docker exploration happened to surface it. This is a good reminder that useful evidence for an old open question doesn't have to come from re-investigating that exact topic; it can turn up as a side effect of something else entirely.

</details>

> **🥊 Challenge 2: Why Does `day15-hello-app`'s Container Exit Immediately, While `localstack`'s Stays "Up 3 Hours"?**
> Both are Docker containers. Why such different lifetimes?

<details>
<summary>My answer</summary>

A container's lifetime is tied directly to its main process (`CMD`). `day15-hello-app`'s `CMD ["python", "app.py"]` runs a script that finishes almost instantly, so the container has nothing left to do and exits. `localstack`'s image runs a persistent server process that's designed to keep listening for requests indefinitely — it only stops when explicitly told to (or the container is killed), not when "done," because for a server, there is no natural "done."

</details>

> **🥊 Challenge 3: Why Did `docker logs` Still Work on a Container That Had Already Exited?**
> The container wasn't running anymore when `docker logs day15-persistent` was called. Why did it return output anyway?

<details>
<summary>My answer</summary>

Because Docker retains a stopped container's metadata (and its stdout/stderr history) until it's explicitly removed with `docker rm` — a stopped container isn't gone, it's just not currently executing. `docker ps -a` showing it as `Exited` confirms it still exists as an object Docker is tracking; `docker logs` reads from that retained output, not from a live process.

</details>

> **🥊 Challenge 4: Why Confirm `localstack` Was Still Running at the End, Rather Than Just Assuming It Was Unaffected?**
> The cleanup commands only referenced `day15-hello-app` by name. Why check `localstack` too?

<details>
<summary>My answer</summary>

Because assuming "I only touched X, so Y must be fine" is exactly the kind of shortcut this whole project has learned to avoid — a quick, independent check costs almost nothing and turns an assumption into a confirmed fact. In this case it also doubles as a nice, concrete illustration of the one-shot-vs-long-running container contrast from Challenge 2.

</details>

---

## 🧩 Quick Brain Check

1. What did `docker ps -a` reveal about how LocalStack actually runs Lambda invocations under the hood?
2. Why does a container's lifetime depend entirely on its main process finishing or not?
3. What's the difference between a "stopped" container and a "removed" one?
4. Why is checking an unrelated container's state a cheap way to confirm an assumption rather than just trusting it?
5. Why might useful evidence for an old question show up unexpectedly while investigating something unrelated?

---

## 🐛 Errors / Gotchas I Hit

- None from today's actual Docker work — build, run, logs, and cleanup all worked correctly on the first attempt.
- **A genuinely useful, unplanned discovery**: `docker ps -a` revealed LocalStack's per-invocation ephemeral Lambda containers, retroactively explaining Day 11's unresolved "two invocation cycles" finding.
- Also visible in the same listing: an unrelated `percona/mongodb_exporter` container from an existing `rocketchat-compose` setup on this machine — confirms other Docker Compose projects are already present, relevant context for Day 16.

---

## 🔐 Security Relevance

Ephemeral per-invocation containers (as seen in LocalStack's Lambda implementation here) are actually a reasonable security pattern on real AWS too — isolating each function invocation into its own disposable execution environment limits how much state or compromise could persist or leak between separate invocations. Recognizing this pattern in LocalStack's own internals is a small but genuine piece of real serverless architecture knowledge, not just a LocalStack quirk.

---

## 🧠 Today's Takeaway

A clean, fully successful first dive into Docker fundamentals — build, run, inspect, clean up, all exactly as expected — plus a genuinely satisfying bonus: an old, unresolved question from Day 11 got answered by accident, just from listing what containers already existed on this machine. It's a good reminder that documenting "I don't know why" honestly (as Day 11 did) sometimes pays off later, when an unrelated day's work happens to supply the missing piece.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 16**
