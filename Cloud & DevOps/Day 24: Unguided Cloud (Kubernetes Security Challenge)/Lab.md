# 🧪 Lab Sheet — Cloud/DevOps Day 24: Unguided Cloud/Kubernetes Security Challenge

No step-by-step today — same format as the Pentesting phase's Day 24. Pick a real room and work it using everything from Days 01-23: LocalStack/AWS CLI, Terraform, Docker, Kubernetes, and the audit scripts you've built yourself.

> 🚩 **Same spirit as the Pentesting phase's unguided room day:** no prescribed commands, no "note down" prompts for every step — just pick something real, work it with your own judgement, and document what actually happened, including where you got stuck.

---

## Pick ONE of these approaches

**Option A — A real TryHackMe/HackTheBox room with a cloud or Kubernetes theme**
Search TryHackMe or HackTheBox for a free room tagged "AWS," "Cloud," or "Kubernetes" (e.g. TryHackMe's "AWS Cloud Security" path, or any free Kubernetes-security-themed room). Connect via their platform the same way Day 24 of the Pentesting phase did, and work the room with your own judgement.

**Option B — A self-made "hidden misconfiguration" challenge**
Have someone else (or do this to yourself without looking at the list) deliberately introduce 2-3 real misconfigurations into your LocalStack + Kubernetes environment — mixing AWS and K8s findings — WITHOUT telling you what they are. Then use `securityaudit.sh` (Day 23) plus your own manual digging to find and fix all of them, confirming each one properly.

---

## What to actually do, either way

1. **Reconnaissance** — figure out what's actually there before trying anything. For Option A, this is the room's own scope/targets. For Option B, this is running `securityaudit.sh` first and treating its WARN lines as your starting leads, then manually checking for anything the script might have missed (remember Day 10's `Principal: *`-with-Condition nuance, and Day 22's built-in-role false-positive risk — a real review needs more than just the automated script's output).
2. **Work the findings** — for each real issue found, confirm it properly (the same "don't just trust a tool's claim, verify the actual state" discipline from Days 05/06/08/09/14), note what it actually was, and fix it if that's in scope.
3. **Document as you go** — screenshot the genuinely interesting moments: a real finding, a mistake you made and caught, a dead end you hit and how you got past it (or didn't).

📸 Take however many screenshots actually matter — there's no fixed count today, same as the Pentesting phase's Day 24. Aim for at least 4-5 covering: what you chose and why, your recon, your findings, and where things stood at the end (fully solved, partially solved, or stopped at a specific honest blocker).

---

## Note down, whatever you end up doing

- What did you pick (Option A or B), and specifically what/who was it against?
- What's the ONE finding you're most confident is real and well-understood?
- What's the ONE thing you either didn't finish, or aren't fully sure about — stated plainly, not glossed over?
- Did `securityaudit.sh` (if used) catch everything, or did manual digging find something it missed?

---

## When you're done

Send me:
1. Your screenshots (however many make sense)
2. Honest notes on what you picked, what you found, and where you stopped
3. Anything that errored or didn't go as planned

I'll turn this into the final `README.md` — written the same honest way as every other day, including if today's challenge is only partially solved.
