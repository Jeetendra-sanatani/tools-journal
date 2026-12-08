# 🛡️ Cloud/DevOps Day 12: Extending cloudaudit.sh — Check 3: Dangerous Trust Policies

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_12-blue?style=for-the-badge" alt="Day 12"/>
  <img src="https://img.shields.io/badge/tool-cloudaudit.sh_v3-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-check_proven_both_ways-success?style=for-the-badge" alt="Result"/>
</p>

> Day 11 finally got CloudWatch Logs working and read a real `print()` output for the first time. Day 12 goes back to `cloudaudit.sh` — adding a third check, and this time proving it correctly distinguishes a dangerous role from a safe one, both directions, before and after a real fix.

---

## 🏆 Day 11 Recap — What Enabling Logs Taught Me

- `logs` worked this session with no explicit restart — possibly a fourth confirmation of LocalStack's lazy-loading pattern, left as an open question.
- A Lambda function's real `print()` output was read directly from CloudWatch Logs for the first time in this project.

---

## 🎯 Mission Briefing

Today extended `cloudaudit.sh` with a third check — this time for IAM **role trust policies** (the `Principal` field, deciding WHO can assume a role) rather than a permissions policy. Unlike Day 07's Check 2, which ran against zero real data, today built both a safe role and a dangerous one specifically so the new check had something real to prove itself against.

```
🛡️ MISSION: Add and Properly Test a Trust-Policy Check in cloudaudit.sh
──────────────────────────────────────────
[x] Found Day 07's original script (2 checks) - confirmed, not a later version
[x] Two test roles created: Day12SafeRole (scoped) and Day12DangerousRole (Principal: *)
[x] Check 3 added to cloudaudit.sh
[x] Full script run: Check 3 correctly WARNed on the dangerous role, OK'd the safe one
[x] Dangerous role's trust policy fixed with update-assume-role-policy
[x] Re-run confirmed: both roles now show OK
[!] Check 3's code ended up appended AFTER the script's "Audit complete" footer - a minor
    script-organization quirk, not a correctness issue
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 12 — Check 3 built and genuinely proven, both directions
```

---

## 💻 What I Actually Ran

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day12-audit-trust`)*

### 🏗️ Step 0 — Found Day 07's original script
```
$ curl http://localhost:4566/_localstack/health | grep -E '"iam"|"s3"'
"iam": "running", "s3": "running"

$ find ~/Desktop/kali -name "cloudaudit.sh" 2>/dev/null
/home/ruin/Desktop/kali/day07-cloud-audit/cloudaudit.sh

$ mkdir -p ~/Desktop/kali/day12-audit-trust && cd ~/Desktop/kali/day12-audit-trust
$ cp ~/Desktop/kali/day07-cloud-audit/cloudaudit.sh .
$ ls -l
-rwxrwxr-x 1 ruin ruin 1544 Dec  3 18:08 cloudaudit.sh
```
Confirmed: this is **Day 07's original two-check script** (1544 bytes, matching the Check 1 + Check 2 version), copied over correctly — not a later variant.

![Day 07's original script found and copied](Screenshots/01-day12-setup.png)

### 🔍 Part A — A safe role and a dangerous role, built for real testing
```
$ cat safe-trust-policy.json
{"Version": "2012-10-17", "Statement": [{"Effect": "Allow",
  "Principal": {"Service": "lambda.amazonaws.com"}, "Action": "sts:AssumeRole"}]}
$ aws --endpoint-url=http://localhost:4566 iam create-role \
  --role-name Day12SafeRole --assume-role-policy-document file://safe-trust-policy.json
"Arn": "arn:aws:iam::000000000000:role/Day12SafeRole"

$ cat dangerous-trust-policy.json
{"Version": "2012-10-17", "Statement": [{"Effect": "Allow", "Principal": "*", "Action": "sts:AssumeRole"}]}
```
![Both trust policies written](Screenshots/02-test-roles-created-1.png)

```
$ aws --endpoint-url=http://localhost:4566 iam create-role \
  --role-name Day12DangerousRole --assume-role-policy-document file://dangerous-trust-policy.json
"Arn": "arn:aws:iam::000000000000:role/Day12DangerousRole"

$ aws --endpoint-url=http://localhost:4566 iam list-roles \
  --query 'Roles[?starts_with(RoleName, `Day12`)].RoleName' --output table
+--------------------+
|     ListRoles      |
+--------------------+
|  Day12DangerousRole |
|  Day12SafeRole      |
+--------------------+
```
Both roles confirmed created — one genuinely dangerous (`Principal: "*"`), one properly scoped.

![Both roles confirmed via list-roles](Screenshots/02-test-roles-created-2.png)

### 🔍 Part B — Check 3 added
```
$ cat >> cloudaudit.sh <<'SCRIPTEOF'
echo "===== Check 3: IAM roles with dangerous trust policies (Principal: *) ====="
ROLE_NAMES=$(aws --endpoint-url=$ENDPOINT iam list-roles --query 'Roles[].RoleName' --output text)
for role in $ROLE_NAMES; do
  TRUST=$(aws --endpoint-url=$ENDPOINT iam get-role --role-name "$role" --query 'Role.AssumeRolePolicyDocument' --output json)
  if echo "$TRUST" | grep -q '"Principal": "\*"' || echo "$TRUST" | grep -q '"Principal":"\*"'; then
    echo "[WARN] Role '$role' can be assumed by ANYONE (Principal: *)!"
  else
    echo "[OK]   Role '$role' has a scoped trust policy."
  fi
done
SCRIPTEOF
```
Same structural pattern as Checks 1 and 2 — list, loop, grep for the dangerous string, WARN/OK.

![Check 3 code added to cloudaudit.sh](Screenshots/03-check3-added.png)

### 🔍 Part C — Full run: Check 3 correctly distinguishes both roles
```
$ bash cloudaudit.sh | tee day12-audit-report.txt
===== Check 1: S3 buckets with public (Principal: *) policies =====
===== Check 2: IAM policies with wildcard Action/Resource =====
===== Audit complete =====
This is a simple, read-only check - not a substitute for a full security review.
===== Check 3: IAM roles with dangerous trust policies (Principal: *) =====
[WARN] Role 'Day12DangerousRole' can be assumed by ANYONE (Principal: *)!
[OK]   Role 'Day12SafeRole' has a scoped trust policy.
```
**Check 3 worked exactly right** — correctly flagged the dangerous role and correctly left the safe one alone. Checks 1 and 2 ran against **zero** buckets and zero custom policies again (consistent with Day 07's finding that this environment doesn't retain those between sessions). One real, honest quirk: **Check 3's output printed AFTER the "Audit complete" footer** — because it was appended (`cat >>`) onto a script whose final lines were already that footer, so the new check physically landed after it rather than before. This doesn't affect correctness, just the script's read order.

![Check 3 correctly distinguishes dangerous vs safe](Screenshots/04-full-audit-run.png)

### 🔍 Part D — Fixed, re-run, confirmed cleared
```
$ aws --endpoint-url=http://localhost:4566 iam update-assume-role-policy \
  --role-name Day12DangerousRole --policy-document file://safe-trust-policy.json

$ bash cloudaudit.sh | grep -A 5 "Check 3"
===== Check 3: IAM roles with dangerous trust policies (Principal: *) =====
[OK]   Role 'Day12DangerousRole' has a scoped trust policy.
[OK]   Role 'Day12SafeRole' has a scoped trust policy.
```
After `update-assume-role-policy`, **the exact same role that was WARNed moments ago now correctly shows OK** — real proof the check reacts to genuine changes, not just a static snapshot.

![Fixed and re-confirmed: both roles now OK](Screenshots/05-day12-fixed.png)

---

## 🧪 What I Actually Found

- [x] Day 07's original script located and confirmed (not a later variant)
- [x] `Day12SafeRole` and `Day12DangerousRole` both created successfully, independently confirmed via `list-roles`
- [x] Check 3 added, following the same pattern as Checks 1 and 2
- [x] **Check 3 correctly WARNed on the dangerous role and OK'd the safe one** — a genuine true-positive AND true-negative in the same run
- [x] **The fix (`update-assume-role-policy`) was correctly detected** — re-running the script showed the same role flip from WARN to OK
- [x] Checks 1 and 2 still ran against zero real data (no buckets, no custom policies) — consistent with Day 07's finding
- [!] Check 3's code landed physically **after** the "Audit complete" footer in the script — a cosmetic/organizational issue, not a correctness one

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Does Today's Result Carry More Weight Than Day 07's Original Check 2 Test?**
> Both are IAM-related checks in the same script. What's different about how today was tested?

<details>
<summary>My answer</summary>

Day 07's Check 2 ran against an empty policy list — it never actually got to prove its detection logic worked. Today's Check 3 was deliberately tested against **both** a genuinely dangerous example and a genuinely safe one, in the same run, and then re-tested after a real fix. That's a true positive, a true negative, and a confirmed reaction to a real change — the full proof Check 2 never got.

</details>

> **🥊 Challenge 2: Does the Footer-Before-Check-3 Ordering Issue Need Fixing?**
> "Audit complete" now prints before Check 3's results. Is this worth fixing?

<details>
<summary>My answer</summary>

Cosmetically yes, eventually — a reader skimming the output could reasonably stop at "Audit complete" and miss Check 3's findings entirely, which defeats the point of having the check at all. It's a real usability issue even though the detection logic itself is correct. The fix is simple: move the footer lines to the true end of the file next time the script is edited, rather than appending new checks after it.

</details>

> **🥊 Challenge 3: Why Use `update-assume-role-policy` Instead of Deleting and Recreating the Role?**
> Both would end up with a safe trust policy. Why the more surgical approach?

<details>
<summary>My answer</summary>

Because a role often has other things attached to it — permissions policies, and (on real AWS) things actively using it, like running Lambda functions or EC2 instance profiles. Deleting and recreating would lose all of that and potentially break anything depending on the role's existing ARN. `update-assume-role-policy` changes only the trust relationship, leaving everything else about the role untouched — the correct, minimal fix for this specific problem.

</details>

> **🥊 Challenge 4: Why Does Check 1/2 Finding Zero Data Again Not Undermine Today's Overall Result?**
> The same emptiness from Day 07 showed up again. Doesn't that mean the script still has unproven checks?

<details>
<summary>My answer</summary>

It means Checks 1 and 2 *specifically* remain unproven in this environment (an honest, carried-forward gap, not a new problem) — but it says nothing about Check 3, which got its own dedicated, real test today, independent of what Checks 1/2 found. Each check's trustworthiness has to be established on its own evidence, not inherited from how well-tested its neighbors are.

</details>

---

## 🧩 Quick Brain Check

1. What two things together prove a detection check actually works, beyond just "it ran without error"?
2. Why might appending new code to a script matter for where it ends up relative to existing output?
3. Why is `update-assume-role-policy` a safer fix than deleting and recreating a role?
4. Why doesn't one check's lack of real-data testing affect confidence in a different, separately-tested check in the same script?
5. What would it take to also properly test Check 2, following today's example?

---

## 🐛 Errors / Gotchas I Hit

- **Check 3's code landed after the "Audit complete" footer** in the script's output order, since it was appended onto a script that already ended with that footer — a cosmetic issue worth fixing in a future edit, not a detection bug.
- **Checks 1 and 2 found zero real data again** (no buckets, no custom policies) — the same persistence gap Day 07 found, still unresolved for those two specific checks.
- Everything else — role creation, Check 3's logic, the fix, and the re-verification — worked correctly on the first attempt.

---

## 🔐 Security Relevance

A role's trust policy is arguably more important to audit than its permissions policy: a perfectly scoped set of permissions is meaningless if the trust policy lets the wrong entity assume the role in the first place. Today's `Principal: "*"` check targets exactly that — the same red-flag pattern as Days 03/05's examples, just applied to the "who can even get in the door" layer instead of the "what can they do once inside" layer. Proving the check catches a real dangerous example and leaves a real safe one alone is the minimum bar for trusting it on an actual account audit.

---

## 🧠 Today's Takeaway

Check 3 is now the most rigorously proven part of `cloudaudit.sh` — tested against a genuinely dangerous role and a genuinely safe one in the same run, then confirmed to correctly track a real fix. That's a meaningfully higher bar than Day 07's original checks ever cleared. The footer-ordering quirk is a small, honest loose end, and Check 2's zero-data problem from Day 07 is still carried forward — but today's actual deliverable, Check 3, earned real confidence rather than an assumed one.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 13**
