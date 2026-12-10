# 🧪 Lab Sheet — Cloud/DevOps Day 16: Docker Compose — Multi-Container Basics

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🐳 **Building directly on Day 15:** instead of one container built from one `Dockerfile`, today wires TWO containers together (a small web app + a database) using one `docker-compose.yml` file — the same tool actually running the `rocketchat`/`mongodb`/`nats` containers already present on this machine from earlier work.

---

## Step 0: Confirm Docker Compose, set up a workspace

```bash
docker compose version
mkdir -p ~/Desktop/kali/day16-compose && cd ~/Desktop/kali/day16-compose
docker ps -a --format "table {{.Names}}\t{{.Image}}\t{{.Status}}" | head -10
```
📸 Screenshot: `01-compose-setup.png`

**Note down:**
- What Docker Compose version do you have?
- Which already-running containers on this machine (if any) were themselves started by a `docker-compose.yml`?

---

## Part A: write a tiny Flask-style app that talks to Redis

```bash
cat > app.py << 'PYEOF'
import time
import redis
from flask import Flask

app = Flask(__name__)
cache = redis.Redis(host='redis', port=6379)

def get_hit_count():
    retries = 5
    while True:
        try:
            return cache.incr('hits')
        except redis.exceptions.ConnectionError as exc:
            if retries == 0:
                raise exc
            retries -= 1
            time.sleep(0.5)

@app.route('/')
def hello():
    count = get_hit_count()
    return f'Hello from Day 16! This page has been viewed {count} times.\n'
PYEOF

cat > requirements.txt << 'REQEOF'
flask
redis
REQEOF

cat > Dockerfile << 'DOCKEREOF'
FROM python:3.12-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install -r requirements.txt
COPY app.py .
EXPOSE 5000
CMD ["flask", "--app", "app", "run", "--host=0.0.0.0"]
DOCKEREOF
cat Dockerfile
```
📸 Screenshot: `02-app-and-dockerfile.png`

**Note down:**
- Why does `app.py` connect to a host literally named `redis` rather than `localhost` or an IP address? Where does that name have to come from for it to actually resolve?

---

## Part B: write `docker-compose.yml` wiring both services together

```bash
cat > docker-compose.yml << 'COMPOSEEOF'
services:
  web:
    build: .
    ports:
      - "5000:5000"
    depends_on:
      - redis
  redis:
    image: "redis:alpine"
COMPOSEEOF
cat docker-compose.yml
```
📸 Screenshot: `03-compose-file.png`

**Note down:**
- What does `depends_on` actually guarantee here — does it ensure Redis is fully ready, or just that its container has started?
- Why doesn't the `redis` service need a `build:` line the way `web` does?

---

## Part C: bring it up, hit the web app a few times

```bash
docker compose up -d
docker compose ps

curl http://localhost:5000/
curl http://localhost:5000/
curl http://localhost:5000/
```
📸 Screenshot: `04-compose-up-and-hits.png`

**Note down:**
- Did the hit counter actually increase across the three `curl` calls (proving `web` and `redis` are really talking to each other over the network Compose created)?
- Run `docker network ls` — what network did Compose create automatically, and why does that matter for how `web` found `redis` by name?

---

## Part D: logs, then full teardown

```bash
docker compose logs web --tail 10
docker compose logs redis --tail 5

docker compose down
docker compose ps
docker ps -a | grep day16
```
📸 Screenshot: `05-compose-logs-and-down.png`

**Note down:**
- Did `docker compose down` remove both containers at once, with a single command (compare: how many separate `docker rm` calls would Day 15's approach have needed for two containers)?
- In one sentence: what's the real advantage of `docker-compose.yml` over manually running two separate `docker run` commands and hoping they can find each other?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
