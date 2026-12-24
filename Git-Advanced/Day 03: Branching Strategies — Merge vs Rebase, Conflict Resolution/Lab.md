# 🧪 Lab Sheet — Git Advanced Day 03: Branching Strategies — Merge vs Rebase, Conflict Resolution

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🔗 **Building on Days 01-02:** you've seen a commit is just a tree+parent hash, and that rebase creates NEW commits on top of a different base. Today does the same divergent-history scenario TWICE — once resolved with `merge`, once with `rebase` — so you can see exactly how the resulting history differs for identical starting conditions.

---

## Step 0: A repo with a feature branch that's diverged from main

```bash
mkdir -p ~/Desktop/kali/day03-branching && cd ~/Desktop/kali/day03-branching
git init
git config --local user.name "ruin"
git config --local user.email "ruin@example.com"

echo "Line 1: main file" > shared.txt
git add shared.txt && git commit -m "initial commit on main"

git branch -M main
git checkout -b feature-a
echo "Line 2: feature-a's addition" >> shared.txt
git commit -am "feature-a: add line 2"

git checkout main
echo "Line 2: main's OWN different addition" >> shared.txt
git commit -am "main: add a different line 2"

git log --oneline --all --graph
```
📸 Screenshot: `01-diverged-branches.png`

**Note down:**
- Both branches added a "line 2" to the exact same file, but with different content. Why is this guaranteed to conflict when you try to combine them?

---

## Part A: resolve the divergence with `merge`

```bash
git checkout main
git merge feature-a
```
This should conflict. Then:
```bash
git status
cat shared.txt
```
Edit `shared.txt` to resolve the conflict markers (keep whichever content makes sense, or both), then:
```bash
git add shared.txt
git commit
git log --oneline --all --graph
```
📸 Screenshot: `02-merge-conflict-resolved.png`

**Note down:**
- What did the conflict markers (`<<<<<<<`, `=======`, `>>>>>>>`) actually look like in `shared.txt`?
- After committing the merge, how many PARENTS does that merge commit have (check with `git cat-file -p HEAD` or `git log -1 --format=%P`)? Why does a merge commit need more than one parent, connecting back to Day 01's commit structure?

---

## Part B: reset and try the SAME divergence again, resolved with `rebase` instead

```bash
# reset main back to before the merge, recreate the exact same diverged state
git reset --hard HEAD~1
git log --oneline --all --graph
```
This should show the same diverged state as Step 0, before any merge happened.
```bash
git checkout feature-a
git rebase main
```
This should conflict too. Then:
```bash
git status
cat shared.txt
```
Resolve it (edit the file), then:
```bash
git add shared.txt
git rebase --continue
git log --oneline --all --graph
```
📸 Screenshot: `03-rebase-conflict-resolved.png`

**Note down:**
- Did the conflict resolution process (edit, `git add`, then continue) feel meaningfully different from the merge conflict, or basically identical at the moment of resolving?
- Compare the two `git log --oneline --all --graph` outputs (merge vs rebase) — what's structurally different about the shape of the history?

---

## Part C: fast-forward the rest of the way, and compare final states

```bash
git checkout main
git merge feature-a
git log --oneline --all --graph
```
📸 Screenshot: `04-fast-forward-merge.png`

**Note down:**
- Did this second `git merge feature-a` (after the rebase) need any conflict resolution at all? Why not, given the first merge attempt definitely conflicted?
- What does "fast-forward" actually mean here — is `main` gaining a new commit, or just moving its pointer?

---

## Part D: write down the actual tradeoff, in your own words

No new commands — just reflection, based on what you directly observed today.

📸 Screenshot: `05-merge-vs-rebase-notes.png` (your own written comparison)

**Note down:**
- Based on today's two graphs, when would you actually prefer `merge` (what does its extra structure preserve that rebase throws away)?
- When would you prefer `rebase` (what does its linear result make easier later)?
- Is there a real team/project situation where mixing both (rebase your own feature branch, merge into main) makes sense? Why?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
