# 🧪 Lab Sheet — Cloud/DevOps Day 20: DevOps Toolchain Capstone

No new concept today — this ties together Days 15-19 into one cohesive pipeline: build an image (Day 15), test it locally (Day 16's habit), deploy it to a real Kubernetes cluster (Day 19), and have CI verify the build automatically on every push (Day 17/18). Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🔁 **Honors Day 18's lesson directly:** today's workflow MUST be verified by an actual screenshot of the GitHub Actions tab, not just a local success message — exactly the gap Day 17 left open and Day 18 was meant to close.

---

## Step 0: Confirm everything from Days 15-19 is still available

```bash
docker --version
docker compose version
kind get clusters
git -C ~/Desktop/kali/day17-github-actions remote -v
```
📸 Screenshot: `01-toolchain-setup.png`

**Note down:**
- Is Day 19's `kind` cluster still running, or does it need recreating?

---

## Part A: one repo, three artifacts — Dockerfile, Kubernetes manifest, CI workflow

```bash
mkdir -p ~/Desktop/kali/day20-capstone/.github/workflows && cd ~/Desktop/kali/day20-capstone

cat > app.py << 'PYEOF'
import datetime
print(f"Day 20 capstone: full toolchain, {datetime.datetime.now()}")
PYEOF

cat > Dockerfile << 'DOCKEREOF'
FROM python:3.12-slim
WORKDIR /app
COPY app.py .
CMD ["python", "app.py"]
DOCKEREOF

cat > deployment.yaml << 'YAMLEOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: day20-capstone-app
spec:
  replicas: 2
  selector:
    matchLabels:
      app: day20-capstone-app
  template:
    metadata:
      labels:
        app: day20-capstone-app
    spec:
      containers:
      - name: day20-capstone-app
        image: day20-capstone-app:latest
        imagePullPolicy: Never
YAMLEOF

cat > .github/workflows/ci.yml << 'YMLEOF'
name: Day 20 Capstone CI
on:
  push:
    branches: [ main ]
jobs:
  build-and-test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Build Docker image
        run: docker build -t day20-capstone-app .
      - name: Run the container
        run: docker run day20-capstone-app
      - name: Validate Kubernetes manifest (dry run)
        run: |
          curl -Lo kubectl "https://dl.k8s.io/release/v1.31.0/bin/linux/amd64/kubectl"
          chmod +x kubectl
          ./kubectl apply --dry-run=client -f deployment.yaml --validate=false
YMLEOF
ls -la
```
📸 Screenshot: `02-capstone-artifacts.png`

**Note down:**
- Why does the workflow's "Validate Kubernetes manifest" step use `--dry-run=client` instead of actually applying it to a real cluster?

---

## Part B: build, load into kind, deploy, confirm it's running

```bash
docker build -t day20-capstone-app:latest .
kind load docker-image day20-capstone-app:latest --name day19-cluster 2>/dev/null || \
  (kind create cluster --name day20-cluster && kind load docker-image day20-capstone-app:latest --name day20-cluster)

kubectl apply -f deployment.yaml
kubectl get pods -l app=day20-capstone-app -o wide
```
📸 Screenshot: `03-deployed-to-k8s.png`

**Note down:**
- Did both replicas come up successfully? What image and `imagePullPolicy` are they using, and why does that matter given the image was built locally?

---

## Part C: push, and get a REAL screenshot of the Actions tab

```bash
git init
git add .
git commit -m "Day 20: full toolchain capstone"
git remote add origin https://github.com/Jeetendra-sanatani/tools-journal.git 2>/dev/null || git remote set-url origin https://github.com/Jeetendra-sanatani/tools-journal.git
git push origin main
```
Then open the Actions tab in a browser.

📸 Screenshot: `04-ci-actually-running.png` (the real GitHub web UI — not a terminal)

**Note down:**
- What status did this run show? This is the actual proof Day 17/18 were working toward — does it finally exist today?

---

## Part D: full teardown of everything built today

```bash
kubectl delete -f deployment.yaml
kind delete cluster --name day20-cluster 2>/dev/null || kind delete cluster --name day19-cluster
docker rmi day20-capstone-app:latest

kubectl get pods
docker images | grep day20-capstone-app
```
📸 Screenshot: `05-capstone-teardown.png`

**Note down:**
- Confirmed independently: is everything from today's build actually gone?
- Looking back at Days 15-20 together: which single tool (Docker, Compose, kind/Kubernetes, or GitHub Actions) do you feel least confident about, and what's the smallest next step to fix that?

---

## When you're done

Send me:
1. The 5 screenshots (terminal AND the real GitHub Actions web UI screenshot)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
