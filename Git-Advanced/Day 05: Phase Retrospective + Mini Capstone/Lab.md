# 🧪 Lab Sheet — Git Advanced Day 05: Phase Retrospective + Mini Capstone (Final Day)

Last day of this 5-day phase. Two parts: a small practical capstone combining everything from Days 01-04 into one real exercise, then the usual honest retrospective (self-grading, next-steps, repo inventory).

> ⚠️ **Learned from the Cloud/DevOps phase's own Day 25:** this time, actually fill in the self-grading file with THIS phase's real categories (git internals, rebase, merge/rebase, recovery tools) — not a copy-pasted template from a different phase. And check the real GitHub repo structure, not just the local folders, before calling this phase done.

---

## Part A: Mini Capstone — clean up a deliberately messy history, end to end

```bash
mkdir -p ~/Desktop/kali/day05-capstone && cd ~/Desktop/kali/day05-capstone
git init
git config --local user.name "ruin"
git config --local user.email "ruin@example.com"

# build a deliberately messy history, like a real feature branch might look
for msg in "start feature" "typo fix" "wip" "wip 2" "actually working now" "forgot a file"; do
  echo "$msg" >> feature.txt
  git add feature.txt && git commit -m "$msg"
done
git log --oneline
```
📸 Screenshot: `01-capstone-messy-start.png`

**Now, using what you learned across Days 01-04, in whatever order makes sense:**
1. Use interactive rebase (Day 02) to squash the messy WIP commits into 1-2 clean, well-described commits
2. Deliberately lose a commit with `reset --hard` partway through, then recover it with `reflog` (Day 04) — to prove to yourself you understand the safety net before relying on it for real
3. Create a second branch, make it diverge, and merge it back in — resolving any real conflict that comes up (Day 03)
4. End with a clean `git log --oneline --all --graph` that tells a clear, readable story

📸 Screenshot: `02-capstone-mid-cleanup.png` (whichever step felt most important to capture)
📸 Screenshot: `03-capstone-final-clean-history.png` (the final result)

**Note down:**
- Which Day 01-04 concept did you actually reach for first when cleaning this up, and why?
- Did anything about combining these techniques together (rather than practicing each in isolation) surprise you or trip you up?

---

## Part B: Inventory — local AND the real GitHub repo

```bash
find ~/Desktop/kali -maxdepth 1 -type d -iname "day*" | sort
cd ~/Desktop/kali/tools-journal 2>/dev/null && ls "Git Advanced" 2>/dev/null | sort
git -C ~/Desktop/kali/tools-journal log --oneline -5
git -C ~/Desktop/kali/tools-journal status
```
📸 Screenshot: `04-retro-inventory.png`

**Note down:**
- Do all 5 days' folders actually exist locally? Does the real GitHub repo's "Git Advanced" folder (or equivalent) actually contain all 5 days, correctly named, with no duplicates? (Check this directly — don't assume, given what the Cloud/DevOps phase's own Day 25 found.)

---

## Part C: self-grading — filled in for real, with THIS phase's actual topics

```bash
mkdir -p ~/Desktop/kali/day05/
cat > ~/Desktop/kali/day05/self-grading.txt << 'EOF'
GIT ADVANCED DAYS 01-04: SELF-GRADING

1. Git Internals (objects, blobs, trees, commits)
Rating: ___/5
Strong / Need Improvement: ________

2. Interactive Rebase (squash, reword, edit)
Rating: ___/5
Strong / Need Improvement: ________

3. Merge vs Rebase, Conflict Resolution
Rating: ___/5
Strong / Need Improvement: ________

4. Reflog, Stash, Cherry-pick, Bisect
Rating: ___/5
Strong / Need Improvement: ________

OVERALL:
What I learned:
What I need to improve:
Next learning goal:
EOF
```
Fill this in for real this time, with this phase's actual topics.

📸 Screenshot: `05-retro-self-grading-filled.png` — the FILLED IN version

---

## When you're done

Send me:
1. The 5 screenshots
2. Your honest answers throughout
3. Anything that surprised you doing the mini capstone or the review

I'll turn this into the final `README.md` for this phase's last day.
