# 🧪 Lab Sheet — Cloud/DevOps Day 17: GitHub Actions — Basic CI/CD Pipeline

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> ⚙️ **Direct continuation of Day 15:** instead of building and running the Day 15 Docker image by hand, today a GitHub Actions workflow does it automatically, every time code is pushed to `tools-journal` — the actual CI/CD pattern behind "it works on my machine" vs. "it's verified automatically."

---

## Step 0: Set up a small workspace mirroring Day 15's app

```bash
mkdir -p ~/Desktop/kali/day17-github-actions/.github/workflows
cd ~/Desktop/kali/day17-github-actions
cp ~/Desktop/kali/day15-docker/app.py . 2>/dev/null || echo 'print("Hello from Day 17 CI")' > app.py
cp ~/Desktop/kali/day15-docker/Dockerfile . 2>/dev/null
ls -la
```
📸 Screenshot: `01-github-actions-setup.png`

**Note down:**
- Did Day 15's `app.py`/`Dockerfile` get reused successfully, or did you fall back to a fresh one?

---

## Part A: write a basic workflow file

```bash
cat > .github/workflows/ci.yml << 'YMLEOF'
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
YMLEOF
cat .github/workflows/ci.yml
```
📸 Screenshot: `02-workflow-file.png`

**Note down:**
- What do `on: push` / `on: pull_request` each control — when does this workflow actually run?
- Why does the workflow need an explicit `Checkout code` step at all — isn't the code already "there" on GitHub?

---

## Part B: test the build locally first, before trusting it to run on GitHub

```bash
docker build -t day17-ci-app .
docker run day17-ci-app
```
📸 Screenshot: `03-local-build-test.png`

**Note down:**
- Why test the exact same build locally before pushing, rather than just pushing and seeing if GitHub's run succeeds?

---

## Part C: commit, push, and watch the workflow run on GitHub

```bash
git init
git add .
git commit -m "Day 17: add basic CI pipeline"
# git remote add origin <your-repo-url>   (if not already set)
git push origin main
```
Then open the repo on GitHub → **Actions** tab.

📸 Screenshot: `04-workflow-running.png`

**Note down:**
- What status did the workflow show (green checkmark / red X / yellow in-progress)? How long did it take to finish?
- Click into the run — which step (if any) took the longest?

---

## Part D: intentionally break it, push again, see the failure

```bash
# introduce a deliberate break, e.g. a typo in the Dockerfile or app.py
echo "this line will break the build" >> Dockerfile
git add Dockerfile
git commit -m "Day 17: deliberately break the build to see CI catch it"
git push origin main
```
Check the Actions tab again.

📸 Screenshot: `05-workflow-failure.png`

**Note down:**
- Did the workflow correctly show a failure (red X) this time?
- Why is seeing a deliberate failure actually a GOOD sign about whether this pipeline is useful at all?
- Revert the breaking change and push once more to leave the repo in a working state.

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text / GitHub Actions UI screenshots)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
