# 🧪 Lab Sheet — Cloud/DevOps Day 18: Closing Day 17's Gap — Actually Verifying the CI Run

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🔁 **Closing a real gap from Day 17:** everything local was solid (workflow file, local build, git remote pointed at the real repo) — but no screenshot ever showed the workflow actually running on GitHub, passing or failing. Today closes that gap for real: push, open the Actions tab, screenshot what's actually there.

---

## Step 0: Confirm the workspace and remote are still correct

```bash
cd ~/Desktop/kali/day17-github-actions
git remote -v
git status
git log --oneline -5
```
📸 Screenshot: `01-day18-setup.png`

**Note down:**
- Is today's workflow file (`.github/workflows/ci.yml`) already committed, or still uncommitted from Day 17?

---

## Part A: commit and push for real this time

```bash
git add .
git commit -m "Day 17/18: add CI pipeline (app.py, Dockerfile, workflow)"
git push origin main
```
📸 Screenshot: `02-pushed-to-github.png`

**Note down:**
- Did the push succeed? If it was rejected (e.g. "fetch first"), what did you have to do to resolve it (`git pull --rebase` or similar)?

---

## Part B: open the Actions tab, screenshot the actual run

Go to `https://github.com/Jeetendra-sanatani/tools-journal/actions` in a browser.

📸 Screenshot: `03-actions-tab-run.png` (the actual GitHub web UI, not a terminal)

**Note down:**
- What status does the run show: a green checkmark (success), a yellow dot (in progress), or a red X (failure)?
- Click into the run — which individual step (Checkout / Build / Run / Lint) is shown, and did each one pass?
- If it FAILED and you didn't expect that, read the actual error in the failed step's log before changing anything — what does it say?

---

## Part C: if it passed — deliberately break it, to prove it can actually fail

```bash
echo "THIS LINE WILL BREAK THE BUILD" >> Dockerfile
git add Dockerfile
git commit -m "Day 18: deliberately break the build to confirm CI catches it"
git push origin main
```
Open the Actions tab again.

📸 Screenshot: `04-actions-tab-failure.png` (the actual GitHub web UI)

**Note down:**
- Did this run correctly show a red X this time?
- Which step failed, and does the error message make sense given what you just changed?

---

## Part D: revert the break, confirm it's green again

```bash
git revert HEAD --no-edit
git push origin main
```
Open the Actions tab one more time.

📸 Screenshot: `05-actions-tab-fixed.png` (the actual GitHub web UI)

**Note down:**
- Did the run go back to a green checkmark after the revert?
- Looking back at Days 17 and 18 together: what's the one habit worth keeping from this (hint: what does "local success" vs. "actually verified on GitHub" teach about trusting your own setup)?

---

## When you're done

Send me:
1. The 5 screenshots (terminal AND the GitHub Actions web UI screenshots — both matter today)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
