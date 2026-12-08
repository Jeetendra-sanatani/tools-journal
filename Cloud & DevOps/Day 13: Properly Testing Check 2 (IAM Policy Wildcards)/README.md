# ✅ Cloud/DevOps Day 13: Properly Testing Check 2 (IAM Policy Wildcards)

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_13-blue?style=for-the-badge" alt="Day 13"/>
  <img src="https://img.shields.io/badge/tool-cloudaudit.sh_v3-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-last_gap_closed-success?style=for-the-badge" alt="Result"/>
</p>

> Day 12 proved Check 3 both ways and flagged that Check 3's own output prints after the script's "Audit complete" footer. Today closed the last remaining gap — Check 2 finally had real data to prove itself against — and the footer-ordering quirk showed up again, independently, confirming it's real.

---

## 🏆 Day 12 Recap — What Extending cloudaudit.sh Taught Me

- Check 3 (role trust policies) was properly proven: correctly WARNed on a dangerous role, OK'd a safe one, and correctly tracked a real fix.
- Found that Check 3's code physically landed after the script's "Audit complete" footer — a cosmetic ordering issue, not a correctness one.

---

## 🎯 Mission Briefing

Check 1 was tested on Day 07. Check 3 was tested on Day 12. Check 2 — the IAM policy wildcard check — had sat untested since Day 07, because the policy list was empty every time anyone checked. Today fixed that properly: a dangerous policy and a safe one, built specifically to give Check 2 its first real test.

```
✅ MISSION: Give Check 2 Its First Real Test
──────────────────────────────────────────
[x] Found TWO existing copies of cloudaudit.sh (Day 07's and Day 12's); used Day 12's
[x] Confirmed IAM policies still empty at the start - same persistence gap as before
[x] Day13OverlyPermissivePolicy (s3:*, Resource:*) and Day13SafePolicy created and attached
[x] Check 2 correctly WARNed on the dangerous policy, OK'd the safe one
[x] The footer-ordering quirk from Day 12 reappeared independently, confirming it's real
[x] Dangerous policy detached and fully deleted; re-run showed only the safe policy as OK
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 13 — All three of cloudaudit.sh's checks now properly proven
```

---

## 💻 What I Actually Ran

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day13-testing-check2`)*

### 🏗️ Step 0 — Found two script copies, confirmed IAM is still empty
```
$ curl http://localhost:4566/_localstack/health | grep '"iam"'
"iam": "available"

$ find ~/Desktop/kali -name "cloudaudit.sh" 2>/dev/null
/home/ruin/Desktop/kali/day07-cloud-audit/cloudaudit.sh
/home/ruin/Desktop/kali/day12-audit-trust/cloudaudit.sh

$ cp ~/Desktop/kali/day12-audit-trust/cloudaudit.sh . 2>/dev/null || cp ~/Desktop/kali/day07-cloud-audit/cloudaudit.sh .
$ aws --endpoint-url=http://localhost:4566 iam list-policies --scope Local
{"Policies": []}
```
**Day 12's version** (with Check 3) was found and copied. IAM policies are **empty again** — the same persistence gap Day 07 first found, still holding true three days later.

![Two script copies found; Day 12's version used; policies empty again](Screenshots/01-check2-setup.png)

### 🔍 Part A — Day 03's exact dangerous pattern, recreated
```
$ cat overly-permissive-policy.json
{"Version": "2012-10-17", "Statement": [{"Effect": "Allow", "Action": "s3:*", "Resource": "*"}]}

$ aws --endpoint-url=http://localhost:4566 iam create-user --user-name day13-test-user
$ aws --endpoint-url=http://localhost:4566 iam create-policy \
  --policy-name Day13OverlyPermissivePolicy --policy-document file://overly-permissive-policy.json
$ POLICY_ARN=$(aws --endpoint-url=http://localhost:4566 iam list-policies --scope Local \
  --query "Policies[?PolicyName=='Day13OverlyPermissivePolicy'].Arn | [0]" --output text)
$ aws --endpoint-url=http://localhost:4566 iam attach-user-policy --user-name day13-test-user --policy-arn "$POLICY_ARN"
$ aws --endpoint-url=http://localhost:4566 iam list-attached-user-policies --user-name day13-test-user
{"AttachedPolicies": [{"PolicyName": "Day13OverlyPermissivePolicy", ...}]}
```
![Dangerous policy recreated and attached](Screenshots/02-dangerous-policy-recreated.png)

### 🔍 Part B — A safe policy added, for a true-negative test
```
$ cat safe-policy.json
{"Version": "2012-10-17", "Statement": [{"Effect": "Allow", "Action": ["s3:GetObject"], "Resource": "arn:aws:s3:::day13-bucket/*"}]}

$ aws --endpoint-url=http://localhost:4566 iam create-policy --policy-name Day13SafePolicy --policy-document file://safe-policy.json
$ aws --endpoint-url=http://localhost:4566 iam list-policies --scope Local --query 'Policies[].PolicyName' --output table
+----------------------------+
|        ListPolicies        |
+----------------------------+
|  Day13OverlyPermissivePolicy |
|  Day13SafePolicy             |
+----------------------------+
```
Both policies now exist, side by side.

![Safe policy added alongside the dangerous one](Screenshots/03-safe-policy-added.png)

### 🔍 Part C — Check 2's first real test, and the footer bug confirmed again
```
$ bash cloudaudit.sh | sed -n '/Check 2/,/Check 3\|Audit complete/p'
===== Check 2: IAM policies with wildcard Action/Resource =====
[WARN] Policy 'arn:...Day13OverlyPermissivePolicy' contains a wildcard Action or Resource!
[OK]   Policy 'arn:...Day13SafePolicy' looks reasonably scoped.

===== Audit complete =====
```
**Check 2 worked correctly for the first time ever** — a genuine WARN on the dangerous policy, a genuine OK on the safe one. Also notice: the `sed` range stopped at **"Audit complete"**, never reaching "Check 3" — because, exactly as Day 12 found, **Check 3's code sits physically after the footer in the file**. Today's command independently re-confirms that same ordering quirk, from a completely different angle (a `sed` extraction that assumed "Check 3" would come before "Audit complete," and was wrong).

![Check 2 correctly distinguishes dangerous vs safe; footer-ordering bug reconfirmed](Screenshots/04-check2-results.png)

### 🔍 Part D — Deleted outright, re-confirmed cleared
```
$ aws --endpoint-url=http://localhost:4566 iam detach-user-policy --user-name day13-test-user --policy-arn "$POLICY_ARN"
$ aws --endpoint-url=http://localhost:4566 iam delete-policy --policy-arn "$POLICY_ARN"

$ bash cloudaudit.sh | sed -n '/Check 2/,/Check 3\|Audit complete/p'
===== Check 2: IAM policies with wildcard Action/Resource =====
[OK]   Policy 'arn:...Day13SafePolicy' looks reasonably scoped.

===== Audit complete =====

$ POLICY_ARN=$(aws --endpoint-url=http://localhost:4566 iam list-policies --scope Local \
  --query "Policies[?PolicyName=='Day13OverlyPermissivePolicy'].Arn | [0]" --output text)
$ echo "$POLICY_ARN"
None
```
This time the fix was a full **delete**, not an in-place update (unlike Day 12's role fix) — and the dangerous policy **disappeared entirely** from Check 2's output, leaving only the safe policy. `echo "$POLICY_ARN"` returning `None` independently confirms it's genuinely gone.

![Dangerous policy fully deleted; Check 2 re-run shows only the safe one](Screenshots/05-check2-fixed.png)

---

## 🧪 What I Actually Found

- [x] Two copies of `cloudaudit.sh` existed (Day 07's and Day 12's) — Day 12's (with Check 3) was correctly selected
- [x] IAM policies confirmed empty again at the start — the Day 07 persistence gap still holds
- [x] **Check 2 correctly WARNed on `Day13OverlyPermissivePolicy` and OK'd `Day13SafePolicy`** — its first genuine test since being written
- [x] **The Day 12 footer-ordering bug reconfirmed independently** — a `sed` range assuming "Check 3" precedes "Audit complete" found nothing, proving the ordering issue is real and reproducible, not a one-off misreading
- [x] The dangerous policy was detached and fully deleted (not just fixed in place); re-running the script showed it gone entirely, and an independent ARN lookup returned `None`
- [x] All three of `cloudaudit.sh`'s checks (S3 policies — Day 07, IAM policy wildcards — today, role trust policies — Day 12) have now been properly tested against both dangerous and safe real examples

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Does Reconfirming the Footer Bug via `sed` Matter More Than Just Reading Day 12's README?**
> The ordering issue was already documented yesterday. Why does today's accidental re-discovery add anything?

<details>
<summary>My answer</summary>

Because it happened via a completely independent method — a `sed` extraction built on the assumption that "Check 3" would appear before "Audit complete" in the file, which silently failed to capture anything from Check 3 as a result. Getting the same underlying fact (the ordering is wrong) from two unrelated angles (visually scrolling through output on Day 12, and a range-based text extraction failing silently today) is much stronger confirmation than one observation alone, and also shows a concrete, practical consequence: anyone scripting against this file's structure would get silently incomplete results.

</details>

> **🥊 Challenge 2: Why Delete the Policy Outright Today Instead of Updating It In Place, Like Day 12's Role Fix?**
> Day 12 used `update-assume-role-policy` to fix a role without deleting it. Why delete the policy here instead?

<details>
<summary>My answer</summary>

A role usually needs to keep existing (other things may reference its ARN, like a Lambda function's `--role` parameter), so updating its trust policy in place makes sense. A standalone IAM policy that was purpose-built as a test case, with nothing else depending on it, doesn't have that constraint — deleting it outright is simpler and leaves no leftover artifact. The right fix depends on what else might depend on the resource, not a fixed rule either way.

</details>

> **🥊 Challenge 3: Now That All Three Checks Are Properly Tested, Is `cloudaudit.sh` "Finished"?**
> S3, IAM policies, and role trust policies have all been proven both ways. What's left?

<details>
<summary>My answer</summary>

The three checks that exist are now genuinely trustworthy, but "finished" would overstate it — Day 10 already found a real blind spot (a `Principal: "*"` that's actually safe because of a `Condition`, which none of the current checks account for), and there are other misconfiguration categories entirely untouched (SNS/SQS access policies, Lambda's own `add-permission` grants, public Lambda function URLs). Proven-so-far is not the same as comprehensive.

</details>

> **🥊 Challenge 4: Why Does the IAM Policy List Being Empty "Again" Stop Being Surprising by Day 13?**
> This is now at least the third time IAM policies have been found empty at the start of a session. Is this still worth noting as a finding?

<details>
<summary>My answer</summary>

Yes, but differently than the first time — on Day 07 it was a surprising discovery; by today it's an expected, well-established characteristic of this environment, so the right response has shifted from "investigate why" to "always recreate test data fresh rather than assuming anything survived." It's graduated from an open question to a known operating constraint to plan around.

</details>

---

## 🧩 Quick Brain Check

1. What two outcomes (together) proved Check 2 actually works, beyond just "it ran"?
2. Why does finding the same bug through two different methods carry more weight than finding it once?
3. What factor should decide whether to fix a misconfigured resource in place versus deleting it outright?
4. Why is "all current checks are proven" different from "this audit script is comprehensive"?
5. Why does a repeatedly-observed environment quirk (empty IAM state) eventually stop being a "finding" and become a known constraint?

---

## 🐛 Errors / Gotchas I Hit

- **IAM policies were empty again at the start** — the same persistence gap from Day 07, now a well-established, expected characteristic of this environment rather than a surprise.
- **The Day 12 footer-ordering bug reappeared**, this time causing a `sed` range extraction to silently miss Check 3 entirely — independent confirmation the issue is real and has practical consequences for anything parsing the script's output.
- Everything else — recreating the dangerous/safe policies, Check 2's detection logic, and the delete-and-reconfirm cleanup — worked correctly on the first attempt.

---

## 🔐 Security Relevance

With all three checks now properly proven against real dangerous and safe examples, `cloudaudit.sh` has crossed from "a script that runs without errors" to "a script with demonstrated detection accuracy" — the actual bar that matters before trusting any security tool's "all clear" result. The footer-ordering bug is also a good reminder that a tool's *output format* is part of its reliability: a check that works perfectly but gets silently cut off by anything parsing the output (a `sed` command, a log aggregator, a human skimming to the end) might as well not have run, from the consumer's perspective.

---

## 🧠 Today's Takeaway

The last untested piece of `cloudaudit.sh` got its real test: Check 2 correctly caught a genuine `s3:*`/`Resource:*` policy and correctly left a properly-scoped one alone, then correctly tracked the policy being deleted entirely. Along the way, Day 12's footer-ordering quirk resurfaced independently, turning a one-off observation into a confirmed, reproducible issue worth fixing. All three checks are now properly proven — a real, demonstrated milestone for a script that started, back on Day 07, with an empty policy list and an untested assumption.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 14**
