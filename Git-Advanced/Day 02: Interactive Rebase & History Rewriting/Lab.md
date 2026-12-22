# 🧪 Lab Sheet — Git Advanced Day 02: Interactive Rebase & History Rewriting

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🔗 **Direct continuation of Day 01:** now that you've seen that a commit is just a tree hash + a parent hash, interactive rebase will make a lot more sense — it's literally building a NEW chain of commits (new hashes) that happen to have the same tree content as your old ones, then moving the branch ref to point at the new chain instead.

---

## Step 0: A fresh repo with a messy, realistic commit history

```bash
mkdir -p ~/Desktop/kali/day02-rebase && cd ~/Desktop/kali/day02-rebase
git init
git config --local user.name "ruin"
git config --local user.email "ruin@example.com"
git config --local user.email   # confirm it actually took, learning from Day 01's mistake

echo "def add(a, b):" > calc.py
echo "    return a + b" >> calc.py
git add calc.py && git commit -m "add calc.py with add function"

echo "oops typo" >> calc.py
git add calc.py && git commit -m "fix typo"

echo "" >> calc.py
echo "def subtract(a, b):" >> calc.py
echo "    return a - b" >> calc.py
git add calc.py && git commit -m "WIP subtract"

echo "    # fixed subtract bug" >> calc.py
git add calc.py && git commit -m "actually fix subtract"

git log --oneline
```
📸 Screenshot: `01-messy-history-created.png`

**Note down:**
- Did `git config --local user.email` actually print back the address this time (confirming Day 01's mistake doesn't repeat)?
- Looking at the 4 commit messages, which ones look like they shouldn't exist as separate, permanent history entries in a clean project log?

---

## Part A: interactive rebase to squash the messy commits into clean ones

```bash
git log --oneline
# count how many commits exist, then:
git rebase -i HEAD~4
```
This opens an editor. Change the file so it reads something like:
```
pick <hash1> add calc.py with add function
squash <hash2> fix typo
pick <hash3> WIP subtract
squash <hash4> actually fix subtract
```
Save and close. Git will then prompt you (possibly more than once) to write a new combined commit message for each squashed pair.

📸 Screenshot: `02-rebase-todo-and-messages.png` (the todo list screen, and/or the resulting commit message prompts)

**Note down:**
- After saving the todo list, what messages did Git ask you to write for each squashed commit?

---

## Part B: confirm the result — fewer commits, same final content

```bash
git log --oneline
cat calc.py
git log --format="%H" | wc -l
```
📸 Screenshot: `03-rebase-result.png`

**Note down:**
- How many commits exist now, compared to the original 4?
- Does `calc.py`'s final content match exactly what it was before the rebase (the file itself shouldn't change, only the commit history describing how it got there)?
- Are the commit hashes for these 2 remaining commits the SAME as before, or completely different? Why (think back to Day 01 — what determines a commit's hash)?

---

## Part C: reword a commit message after the fact

```bash
git log --oneline
git rebase -i HEAD~2
```
Change `pick` to `reword` on the oldest of the two remaining commits, save, and when the editor reopens for that commit's message, change it to something more descriptive.
```bash
git log --oneline
```
📸 Screenshot: `04-reworded-commit.png`

**Note down:**
- Did only the message change, or did the commit's hash also change? Why (connect this back to what a commit object actually contains)?

---

## Part D: a rebase that goes wrong, and recovering from it

```bash
# deliberately create a conflict: edit calc.py differently on purpose in two commits
echo "def multiply(a, b):" >> calc.py
echo "    return a * b" >> calc.py
git add calc.py && git commit -m "add multiply"

# now rewrite the SAME line a different way in an earlier commit via rebase -i (edit mode)
git rebase -i HEAD~2
```
Change `pick` to `edit` on the older of the two commits. When it stops there:
```bash
echo "    return a + b  # edited during rebase" > /tmp/patch_line
# deliberately cause a conflict on purpose however makes sense for your repo state, then:
git status
git diff
# resolve it (edit the file to fix the conflict markers if any appear), then:
git add calc.py
git rebase --continue
git log --oneline
```
If you don't hit a real conflict naturally, that's fine — note that instead, and explain why `edit` mode stopped there regardless.

📸 Screenshot: `05-rebase-edit-and-continue.png`

**Note down:**
- Did Git actually stop at the commit marked `edit`? What command would you have used to back out entirely if this had gone wrong (`git rebase --abort`)?
- What's the real difference between `git rebase --abort` and `git rebase --continue` in terms of what each does to your branch?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
