# 🧪 Lab Sheet — Git Advanced Day 01: Git Internals — Objects, Blobs, Trees, and Commits

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🧠 **Why this comes first:** everything from Day 02 onward (interactive rebase, reflog, cherry-pick, bisect) is really just different ways of moving around and rewriting the same underlying object graph you'll build by hand today. Understanding what a commit, tree, and blob actually ARE makes every later "advanced" command much less mysterious.

---

## Step 0: A fresh, empty repo to experiment in

```bash
mkdir -p ~/Desktop/kali/day01-git-internals && cd ~/Desktop/kali/day01-git-internals
git init
git config --local user.name "ruin"
git config --local user.email "ruin@example.com"
ls -la .git
```
📸 Screenshot: `01-fresh-repo.png`

**Note down:**
- What does the `.git` folder contain right after `git init`, before you've made a single commit? (Look at `objects/`, `refs/`, `HEAD`.)

---

## Part A: create a blob by hand, without a commit or even a file

```bash
echo "hello git internals" | git hash-object -w --stdin
# copy the hash it prints, then:
git cat-file -t <paste-the-hash>
git cat-file -p <paste-the-hash>

find .git/objects -type f
```
📸 Screenshot: `02-blob-created.png`

**Note down:**
- `git hash-object -w --stdin` created a real object in `.git/objects` — but there's no file in your working directory and no commit. What IS this object, structurally (what does `-t` say its type is)?
- Where in `.git/objects/` did it actually get stored, and why does the folder name match the first 2 characters of the hash?

---

## Part B: build a tree and a commit manually, with plumbing commands

```bash
echo "print('hello from day 1')" > hello.py
git hash-object -w hello.py
# copy that hash, then build a tree containing it:
git update-index --add --cacheinfo 100644 <hello.py-hash> hello.py
git write-tree
# copy the tree hash, then:
git cat-file -p <tree-hash>

# now make a commit pointing at that tree, with no parent:
echo "Day 1: manual first commit" | git commit-tree <tree-hash>
# copy the resulting commit hash:
git cat-file -p <commit-hash>
```
📸 Screenshot: `03-tree-and-commit-built.png`

**Note down:**
- Look at the tree's content (`git cat-file -p <tree-hash>`) — what does each line actually describe (mode, type, hash, filename)?
- Look at the commit's content (`git cat-file -p <commit-hash>`) — what fields does a commit object actually contain, besides the tree it points to?
- At this point, does `git log` or `git status` show anything? Why or why not (hint: what's missing that normally connects a commit to the rest of the repo)?

---

## Part C: point a branch at your hand-built commit, and watch normal Git take over

```bash
git update-ref refs/heads/main <commit-hash>
git symbolic-ref HEAD refs/heads/main
git log --oneline
git status
cat hello.py
```
📸 Screenshot: `04-branch-pointed-at-manual-commit.png`

**Note down:**
- Did `git log` suddenly show your manually-built commit, even though you never ran `git commit`?
- What does this tell you about what a "branch" actually IS in Git — is it a container that holds commits, or something simpler?

---

## Part D: make one normal commit on top, then compare the object graph

```bash
echo "print('hello from day 1, take 2')" >> hello.py
git add hello.py
git commit -m "Day 1: first NORMAL commit, on top of the manual one"

git log --oneline
git cat-file -p HEAD
git cat-file -p HEAD^
find .git/objects -type f | wc -l
```
📸 Screenshot: `05-normal-commit-on-top.png`

**Note down:**
- Does this new, normal commit's object (`git cat-file -p HEAD`) have a `parent` line pointing at your manually-built commit? What does that confirm about how `git commit` actually works under the hood?
- How many total objects now exist in `.git/objects`? Roughly how many would you expect (one blob per unique file content, one tree per commit, one commit object per commit) — does the real count roughly match?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
