# 🧪 Lab Sheet — Git Advanced Day 04: Reflog, Stash, Cherry-pick, and Bisect

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🔗 **Closes the loop on Day 01/02:** Day 01 showed mistaken objects never actually disappear; Day 02 showed `reset`/`rebase` just move refs around. Today's `reflog` is the tool that lets you find and recover exactly those "disappeared" commits — directly proving Day 01's immutability lesson has a practical payoff.

---

## Step 0: A repo with a bit of real history to work with

```bash
mkdir -p ~/Desktop/kali/day04-recovery && cd ~/Desktop/kali/day04-recovery
git init
git config --local user.name "ruin"
git config --local user.email "ruin@example.com"

for msg in "init project" "add feature A" "add feature B" "add feature C"; do
  echo "$msg" >> log.txt
  git add log.txt && git commit -m "$msg"
done
git log --oneline
```
📸 Screenshot: `01-base-history.png`

---

## Part A: lose a commit on purpose with `reset --hard`, then recover it with `reflog`

```bash
git log --oneline
git reset --hard HEAD~2
git log --oneline
```
At this point, 2 commits are "gone" from the log. Now recover them:
```bash
git reflog
# find the entry for where you were BEFORE the reset, copy its hash, then:
git reset --hard <that-hash>
git log --oneline
```
📸 Screenshot: `02-reflog-recovery.png`

**Note down:**
- Right after `reset --hard HEAD~2`, did `git log` show the 2 "lost" commits? Did they actually get deleted from `.git/objects`, or just become unreferenced (connect this to Day 01's immutability lesson)?
- How did `git reflog` know where `HEAD` used to point, even though no branch or tag referenced those commits anymore?

---

## Part B: stash a work-in-progress change, switch context, then bring it back

```bash
echo "half-finished feature D" >> log.txt
git status

git stash
git status
cat log.txt

git stash list
git stash pop
git status
cat log.txt
```
📸 Screenshot: `03-stash-and-pop.png`

**Note down:**
- What did `git status` show immediately after `git stash` — was the uncommitted change really gone from the working directory, or just set aside?
- What's the real difference between `git stash pop` and `git stash apply` (check `git stash list` after each, if you try both)?

---

## Part C: cherry-pick one specific commit onto a different branch

```bash
git log --oneline
git checkout -b hotfix-branch HEAD~3
git log --oneline

# cherry-pick just ONE commit from main's history (pick the "add feature B" one)
git cherry-pick <hash-of-feature-B-commit>
git log --oneline
cat log.txt
```
📸 Screenshot: `04-cherry-pick-result.png`

**Note down:**
- Does `hotfix-branch` now have feature B's change, WITHOUT feature C's change? Confirm by checking `log.txt`'s actual content.
- Is the cherry-picked commit's hash on `hotfix-branch` the SAME as the original commit's hash on `main`, or different? Why (same reasoning as Day 02's rebase question)?

---

## Part D: use `git bisect` to find which commit introduced a bug

```bash
git checkout main
# create a deliberate "bug": a commit a few steps back that breaks something testable
for msg in "add feature E" "BUG: break the feature" "add feature F" "add feature G"; do
  echo "$msg" >> log.txt
  git add log.txt && git commit -m "$msg"
done

git log --oneline

git bisect start
git bisect bad HEAD
git bisect good <hash-of-a-commit-you-know-was-fine-before-the-bug>
```
Git will check out a commit in the middle. Test it (e.g. `grep -q "BUG" log.txt && echo BAD || echo GOOD`), then tell Git:
```bash
grep -q "BUG" log.txt && git bisect bad || git bisect good
```
Repeat following Git's prompts until it identifies the exact commit, then:
```bash
git bisect reset
```
📸 Screenshot: `05-bisect-found-it.png`

**Note down:**
- How many steps did `git bisect` actually need to find the bad commit, out of the total commits involved? Does that roughly match what you'd expect from a binary search?
- What does `git bisect reset` do, and why is running it important after you're done (what state would you be left in if you forgot)?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
