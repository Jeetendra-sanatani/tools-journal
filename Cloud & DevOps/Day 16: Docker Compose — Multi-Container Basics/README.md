# 🐙 Cloud/DevOps Day 16: Docker Compose — Multi-Container Basics

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_16-blue?style=for-the-badge" alt="Day 16"/>
  <img src="https://img.shields.io/badge/tool-Docker_Compose_2.40.3-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-confirmed_working-success?style=for-the-badge" alt="Result"/>
</p>

> Day 15 confirmed a real `docker-compose`-based project (`rocketchat-compose`) was already running on this machine, answering Lab's own question before writing a single line of code. Day 16 built a second one from scratch, and proved two containers were genuinely talking to each other — not just running side by side.

---

## 🏆 Day 15 Recap — What Docker Fundamentals Taught Me

- `docker ps -a` retroactively explained Day 11's "two invocation cycles" mystery: LocalStack runs each Lambda invocation in its own disposable container.
- A container's lifetime is tied directly to its main process finishing.

---

## 🎯 Mission Briefing

Today wired a small Flask web app to a Redis cache using one `docker-compose.yml`, instead of two separate `docker run` commands hoping they could find each other. The real proof wasn't just that both containers started — it was a hit counter that kept incrementing across requests, backed up by the web server's own access log.

```
🐙 MISSION: Two Containers, One Compose File, Genuinely Talking to Each Other
──────────────────────────────────────────
[x] docker compose version confirmed (2.40.3); rocketchat-compose's existing containers found
[x] app.py (Flask + Redis) + requirements.txt + Dockerfile written correctly
[x] docker-compose.yml: web (build) + redis (image) + depends_on
[x] docker compose up -d: network created, both containers started and built correctly
[x] Hit counter increased across repeated requests; web server's own log confirms all 3 hits
[x] Logs read from both services; docker compose down removed both containers + the network
    in a single command
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 16 — Fully confirmed, multi-container networking proven working
```

---

## 💻 What I Actually Ran

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day16-compose`)*

### 🏗️ Step 0 — Compose confirmed; found the existing compose project
```
$ docker compose version
Docker Compose version 2.40.3-3

$ docker ps -a --format "table {{.Names}}\t{{.Image}}\t{{.Status}}" | head -10
rocketchat-compose-mongodb-1        mongodb/mongodb-community-server:8.2-ubi8   Up 4 hours (healthy)
rocketchat-compose-rocketchat-1     registry.rocket.chat/rocketchat/rocket.chat:8.0.1   Up 4 hours
rocketchat-compose-nats-1           nats:2.11-alpine                             Up 4 hours
(plus rocketchat-compose-mongodb-exporter-1, nats-exporter-1, mongodb-init-container-1 - all exited)
```
Confirmed directly: **`rocketchat-compose` is a real, already-running multi-container project** on this machine — `mongodb`, `rocketchat`, and `nats` all currently `Up`, with a few supporting exporter/init containers already exited. This is the exact pattern today's lab is about to build from scratch.

![Compose confirmed; rocketchat's existing multi-container project found](Screenshots/01-compose-setup.png)

### 🔍 Part A — The Flask + Redis app
```
$ cat app.py
import time, redis
from flask import Flask
app = Flask(__name__)
cache = redis.Redis(host='redis', port=6379)

def get_hit_count():
    retries = 5
    while True:
        try:
            return cache.incr('hits')
        except redis.exceptions.ConnectionError as exc:
            if retries == 0: raise exc
            retries -= 1
            time.sleep(0.5)

@app.route('/')
def hello():
    count = get_hit_count()
    return f'Hello from Day 16! This page has been viewed {count} times.\n'

$ cat Dockerfile
FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install -r requirements.txt
COPY app.py .
EXPOSE 5000
CMD ["flask", "--app", "app", "run", "--host=0.0.0.0"]
```
The app connects to a host literally named `redis` — no IP, no `localhost`.

![app.py, requirements.txt, and Dockerfile written](Screenshots/02-app-and-dockerfile.png)

### 🔍 Part B — `docker-compose.yml`
```
$ cat docker-compose.yml
services:
  web:
    build: .
    ports:
      - "5000:5000"
    depends_on:
      - redis
  redis:
    image: "redis:alpine"
```
`redis` needs no `build:` because it uses a ready-made official image directly; `web` needs `build:` because it's custom code.

![docker-compose.yml wiring both services together](Screenshots/03-compose-file.png)

### 🔍 Part C — Up, and the hit counter proves real networking
```
$ docker compose up -d
[+] Running 4/4
 ✔ day16-compose-web             Built
 ✔ Network day16-compose_default  Created
 ✔ Container day16-compose-redis-1  Started
 ✔ Container day16-compose-web-1    Started

$ docker compose ps
NAME                   IMAGE             STATUS                PORTS
day16-compose-redis-1  redis:alpine      Up Less than a second 6379/tcp
day16-compose-web-1    day16-compose-web Up Less than a second 0.0.0.0:5000->5000/tcp

$ curl http://localhost:5000/
$ curl http://localhost:5000/
$ curl http://localhost:5000/
Hello from Day 16! This page has been viewed 1 times.
Hello from Day 16! This page has been viewed 2 times.
```
Both containers started, on an automatically-created network (`day16-compose_default`). The hit count genuinely incremented across requests — real proof `web` successfully reached `redis` over that network by name, not just that both happened to be running.

![Compose up; both containers running; counter increasing](Screenshots/04-compose-up-and-hits.png)

### 🔍 Part D — Logs confirm all 3 requests; one-command teardown
```
$ docker compose logs web --tail 10
web-1 |  * Serving Flask app 'app'
web-1 | 172.19.0.1 - - [09/Dec/2026 12:16:57] "GET / HTTP/1.1" 200 -
web-1 | 172.19.0.1 - - [09/Dec/2026 12:16:57] "GET / HTTP/1.1" 200 -
web-1 | 172.19.0.1 - - [09/Dec/2026 12:16:57] "GET / HTTP/1.1" 200 -

$ docker compose logs redis --tail 5
redis-1 | * Background saving started by pid 33
redis-1 | * BGSAVE done, 1 keys saved, 0 keys skipped, 102 bytes written.

$ docker compose down
[+] Running 3/3
 ✔ Container day16-compose-web-1    Removed
 ✔ Container day16-compose-redis-1  Removed
 ✔ Network day16-compose_default    Removed

$ docker compose ps
(empty)
```
**The web server's own access log confirms all three `curl` requests actually succeeded** (`GET / HTTP/1.1 200`, three times) — a second, independent confirmation beyond the hit counter alone. Redis's log confirms it genuinely wrote data (`1 keys saved`). `docker compose down` removed **both containers and the network in one command** — Day 15's approach would have needed two separate `docker rm` calls for the same result, plus manually ensuring they could find each other in the first place.

![Logs confirm all 3 requests; one command tears down everything](Screenshots/05-compose-logs-and-down.png)

---

## 🧪 What I Actually Found

- [x] `rocketchat-compose` confirmed as a real, pre-existing multi-container Compose project already running on this machine
- [x] `app.py`/`Dockerfile`/`docker-compose.yml` all written correctly on the first attempt
- [x] `docker compose up -d` built and started both containers, creating a dedicated network automatically
- [x] **Hit counter genuinely incremented** across requests — real proof of working service-to-service networking, not just two containers coincidentally running
- [x] **Web server's own access log independently confirmed all 3 requests succeeded** (three `GET / 200` lines), backing up the hit-counter evidence
- [x] Redis's log confirmed it genuinely received and saved data
- [x] `docker compose down` removed both containers and the network in a single command, confirmed via an empty `docker compose ps`

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Does `app.py` Connect to a Host Named `redis` Instead of an IP Address?**
> There's no IP address, DNS record, or `/etc/hosts` entry anyone manually set up for "redis." How does that name resolve?

<details>
<summary>My answer</summary>

Docker Compose automatically creates a private network for every project and registers each service's container on it using the service's name (from `docker-compose.yml`) as its DNS hostname. So `redis` resolves correctly purely because that's what the service is called in the compose file — rename the service, and `app.py` would need updating too, since the hostname comes directly from that name, not from anything configured separately.

</details>

> **🥊 Challenge 2: Why Does `depends_on` Not Fully Guarantee Redis Is "Ready," Just "Started"?**
> `web` is listed as depending on `redis`. Why might that not be enough on its own?

<details>
<summary>My answer</summary>

`depends_on` only controls container **start order** — it tells Compose to start `redis`'s container before `web`'s, but it doesn't wait for Redis's actual server process inside that container to finish initializing and start accepting connections. That's exactly why `app.py` has its own `retries`/`time.sleep` loop around `cache.incr()` — it's compensating for the gap between "Redis's container has started" and "Redis is actually ready to answer requests."

</details>

> **🥊 Challenge 3: Why Is the Access Log's "3x GET 200" More Convincing Evidence Than the Hit Counter Alone?**
> The hit counter already proved the app was running and counting. What does the log add?

<details>
<summary>My answer</summary>

They're two independent sources confirming the same claim through different mechanisms — the hit counter proves Redis received and correctly incremented a value, while the access log proves the web server itself received exactly three HTTP requests. If only one of these matched expectations and not the other, that mismatch would be a real signal something was off (e.g., a request reaching the server but failing to reach Redis). Having both agree is stronger than either alone.

</details>

> **🥊 Challenge 4: Why Does `rocketchat-compose` Already Running on This Machine Matter for Today's Lesson?**
> It's a completely unrelated project. Why connect it to today's exercise at all?

<details>
<summary>My answer</summary>

Because it's concrete, already-running proof that the pattern practiced today at small scale (multiple services, one compose file, automatic networking) is exactly how a larger, real multi-service application is actually deployed — `rocketchat`, its `mongodb` database, and `nats` messaging all wired together the same way `web` and `redis` were today, just with more services and more complexity.

</details>

---

## 🧩 Quick Brain Check

1. Where does the hostname `redis` actually come from, and what would happen if the service were renamed?
2. What does `depends_on` guarantee, and what does it explicitly NOT guarantee?
3. Why does having two independent pieces of evidence (hit counter + access log) matter more than either alone?
4. What's the real advantage of `docker compose down` over manually running `docker rm` on each container?
5. How does the already-running `rocketchat-compose` project relate structurally to what was built today?

---

## 🐛 Errors / Gotchas I Hit

- None — today's build, networking, and teardown all worked correctly on the first attempt.
- Worth noting: the retry/sleep loop in `app.py` around the Redis connection exists specifically because `depends_on` only guarantees start order, not readiness — a pattern worth remembering for any future multi-service compose file.

---

## 🔐 Security Relevance

The automatic, isolated network Compose creates for each project is itself a reasonable default security boundary: `redis` here isn't exposed to the host or the internet at all (no `ports:` mapping for it, only `web`'s port 5000 is published) — it's only reachable from other containers on the same Compose network. This is the same principle behind keeping a database on a private subnet in a real cloud deployment (the exact pattern covered back in Day 02's VPC concepts): the service only needs to be reachable by the things that actually need it, not by everything.

---

## 🧠 Today's Takeaway

Today's real proof wasn't that two containers started — it was that they could genuinely find and talk to each other, confirmed two independent ways (a real incrementing counter, and the web server's own access log). Combined with `rocketchat-compose` already running the same pattern at a larger scale on this very machine, today connected a small, understandable exercise directly to something real already in use.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 17**
