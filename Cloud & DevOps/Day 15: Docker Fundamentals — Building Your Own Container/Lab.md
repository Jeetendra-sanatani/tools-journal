# 🧪 Lab Sheet — Cloud/DevOps Day 15: Docker Fundamentals — Building Your Own Container

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🐳 **New focus, familiar tool:** Docker has been running `localstack` in the background since Day 01 (`docker ps`, `docker run`, `docker logs`). Today builds and runs YOUR OWN container from scratch — a small Python app, packaged into an image, run as a container — the actual skill behind every `docker run localstack/localstack` command used so far.

---

## Step 0: Confirm Docker, set up a workspace

```bash
docker --version
docker ps -a | head -5
mkdir -p ~/Desktop/kali/day15-docker && cd ~/Desktop/kali/day15-docker
```
📸 Screenshot: `01-docker-setup.png`

**Note down:**
- What Docker version do you have? What other containers (localstack, rocketchat, mongodb, nats from earlier days) show up in `docker ps -a`?

---

## Part A: write a tiny app and a Dockerfile

```bash
cat > app.py << 'PYEOF'
import datetime
print(f"Hello from inside a container! Current time: {datetime.datetime.now()}")
PYEOF

cat > Dockerfile << 'DOCKEREOF'
FROM python:3.12-slim
WORKDIR /app
COPY app.py .
CMD ["python", "app.py"]
DOCKEREOF
cat Dockerfile
```
📸 Screenshot: `02-dockerfile-written.png`

**Note down:**
- What does each Dockerfile instruction do: `FROM`, `WORKDIR`, `COPY`, `CMD`?
- Why `python:3.12-slim` specifically instead of a bare `python:3.12`? (Hint: think about image size.)

---

## Part B: build the image

```bash
docker build -t day15-hello-app .
docker images | grep day15-hello-app
```
📸 Screenshot: `03-docker-build.png`

**Note down:**
- How many "steps" did the build go through? Which base image layers did it reuse vs. build fresh?
- How large is the resulting image (check the `SIZE` column)?

---

## Part C: run the container, then run it again with a persistent name

```bash
docker run day15-hello-app

docker run --name day15-persistent day15-hello-app
docker ps -a | grep day15-persistent
docker logs day15-persistent
```
📸 Screenshot: `04-container-run.png`

**Note down:**
- Did the container print the expected message and then exit on its own? Why does it exit immediately here, unlike `localstack`'s container which keeps running?
- What status does `docker ps -a` show for `day15-persistent` after it finished (not `docker ps` alone — that only shows running containers)?

---

## Part D: clean up, and compare to a long-running container

```bash
docker rm day15-persistent
docker rmi day15-hello-app

docker ps | grep localstack   # still running, unlike your one-shot container
```
📸 Screenshot: `05-docker-cleanup.png`

**Note down:**
- Why does `localstack`'s container keep running indefinitely while yours exits right after printing one line? What would you need to change in `app.py`/the Dockerfile to make a long-running version (like a small web server)?
- In one sentence: what's the real difference between an "image" and a "container" based on everything you just did?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
