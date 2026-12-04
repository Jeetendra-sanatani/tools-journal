# 🔍 Cloud/DevOps Day 07: Mini Cloud Security Audit

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_07-blue?style=for-the-badge" alt="Day 07"/>
  <img src="https://img.shields.io/badge/tool-cloudaudit.sh_(self--built)-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-script_built;_little_to_find-informational?style=for-the-badge" alt="Result"/>
</p>

> Day 06 proved an S3-to-Lambda trigger fired, even when the "official" verification method was blocked. Day 07 built a proper audit script — and the honest result is that it worked correctly, but the environment itself had almost nothing left for it to actually catch.

---

## 🏆 Day 06 Recap — What S3 Event-Driven Lambda Taught Me

- Day 03's role was reused for a third function; Day 05's bucket was still present days later.
- The official log-reading method failed, but `docker logs localstack` independently proved the trigger fired automatically.

---

## 🎯 Mission Briefing

Today's goal was `cloudaudit.sh` — a small, read-only script checking for the exact misconfigurations Days 03 and 05 built on purpose. The script itself came together cleanly, in the same spirit as `sysaudit.sh`/`reconchain.sh` from earlier phases. The surprise was in the inventory: **Day 03's IAM users and custom policies were gone**, even though Day 05's buckets and Day 06's Lambda function were still there.

```
🔍 MISSION: Build and Run a Self-Audit Script Against My Own Environment
──────────────────────────────────────────
[x] Inventory taken: S3 buckets and the Lambda function survived; IAM users/policies did NOT
[x] Check 1 (S3 public policies) written and run - correctly reports both buckets clean
[x] Check 2 (IAM policy wildcards) written and run - found ZERO policies to check against
[x] Full script assembled with a closing summary, run, and saved to a report file
[ ] A real WARN -> fixed -> OK transition demonstrated with live data -> nothing was flagged
    this session, so Part D's "fix a finding" step had nothing real to fix
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 07 — Script built and runs correctly; today's environment had little to catch
```

---

## 💻 What I Actually Ran

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day07-cloud-audit`)*

### 🏗️ Step 0 — Inventory: some things survived, some didn't
```
$ aws --endpoint-url=http://localhost:4566 s3 ls
2026-11-27 16:31:34 day05-sensitive-bucket
2026-11-27 16:41:55 day06-trigger-bucket

$ aws --endpoint-url=http://localhost:4566 iam list-users
{"Users": []}

$ aws --endpoint-url=http://localhost:4566 iam list-policies --scope Local
{"Policies": []}

$ aws --endpoint-url=http://localhost:4566 lambda list-functions --query 'Functions[].FunctionName'
["Day06TriggerFunction"]
```
A genuinely interesting, unexpected result: **Day 05's buckets and Day 06's Lambda function are still here, but Day 03's `day03-least-priv-user`, `day03-overly-permissive-user`, and both custom policies are completely gone.** Different services' state didn't survive equally across sessions in this container.

![Buckets and the function survived; IAM users and policies did not](Screenshots/01-audit-inventory.png)

### 🔍 Part A — Check 1: S3 bucket public policies
```
$ cat cloudaudit.sh
#!/usr/bin/env bash
# cloudaudit.sh - a small, read-only LocalStack security audit
ENDPOINT="http://localhost:4566"
echo "===== Check 1: S3 buckets with public (Principal: *) policies ====="
BUCKETS=$(aws --endpoint-url=$ENDPOINT s3api list-buckets --query 'Buckets[].Name' --output text)
for bucket in $BUCKETS; do
  POLICY=$(aws --endpoint-url=$ENDPOINT s3api get-bucket-policy --bucket "$bucket" 2>/dev/null)
  if echo "$POLICY" | grep -q '"Principal": "\*"' || echo "$POLICY" | grep -q '"Principal":"\*"'; then
    echo "[WARN] Bucket '$bucket' has a public (Principal: *) policy attached!"
  else
    echo "[OK]   Bucket '$bucket' has no public policy."
  fi
done
```
Written exactly to the plan — loops every bucket, checks its policy for the `Principal: "*"` pattern from Day 05.

![Check 1 script written](Screenshots/02-audit-script-check1.png)

### 🔍 Part B — Check 2 added: IAM policy wildcards
```
$ cat >> cloudaudit.sh <<'SCRIPTEOF'
echo "===== Check 2: IAM policies with wildcard Action/Resource ====="
POLICY_ARNS=$(aws --endpoint-url=$ENDPOINT iam list-policies --scope Local --query 'Policies[].Arn' --output text)
for arn in $POLICY_ARNS; do
  ...
done
SCRIPTEOF

$ bash cloudaudit.sh
===== Check 1: S3 buckets with public (Principal: *) policies =====
[OK]   Bucket 'day05-sensitive-bucket' has no public policy.
[OK]   Bucket 'day06-trigger-bucket' has no public policy.

===== Check 2: IAM policies with wildcard Action/Resource =====
```
Check 1 correctly reported **both buckets clean** — consistent with Day 05 having already deleted that bucket's public policy at the end of that session. **Check 2 printed its header and then nothing** — because `iam list-policies --scope Local` returned zero results (confirmed in Step 0), the `for` loop had nothing to iterate over. The check ran correctly; it just had no data to check against.

![Check 2 added; ran against an empty policy list](Screenshots/03-audit-script-check2.png)

### 🔍 Part C — Full script with a closing summary, saved to a report
```
$ cat >> cloudaudit.sh <<'SCRIPTEOF'
echo "===== Audit complete ====="
echo "This is a simple, read-only check - not a substitute for a full security review."
SCRIPTEOF

$ bash cloudaudit.sh | tee audit-report.txt
===== Check 1: S3 buckets with public (Principal: *) policies =====
[OK]   Bucket 'day05-sensitive-bucket' has no public policy.
[OK]   Bucket 'day06-trigger-bucket' has no public policy.

===== Check 2: IAM policies with wildcard Action/Resource =====

===== Audit complete =====
This is a simple, read-only check - not a substitute for a full security review.
```
The complete script runs cleanly start to finish and saves an identical report via `tee`.

![Full script assembled, run, and saved](Screenshots/04-audit-full-run.png)

### 🔍 Part D — Attempted a "fix," confirmed it was already a no-op
```
$ aws --endpoint-url=http://localhost:4566 s3api delete-bucket-policy --bucket day05-sensitive-bucket
$ aws --endpoint-url=http://localhost:4566 s3api get-bucket-policy --bucket day05-sensitive-bucket
aws: [ERROR]: An error occurred (NoSuchBucketPolicy) when calling the GetBucketPolicy operation:
The bucket policy does not exist

$ bash cloudaudit.sh
(identical output to Part C - both buckets OK, Check 2 empty)
```
Running `delete-bucket-policy` again and re-running the script produced the **exact same result as before** — because the policy was already removed at the end of Day 05's own session. There was no live WARN finding in today's environment to actually fix; this confirms the policy's absence rather than demonstrating a real fix.

![Re-confirmed already-clean state, not a new fix](Screenshots/05-audit-after-fix.png)

---

## 🧪 What I Actually Found

- [x] `cloudaudit.sh` written correctly, in three clean stages (Check 1, Check 2, summary)
- [x] S3 buckets and the Lambda function from Days 05-06 survived into Day 07; **IAM users and custom policies from Day 03 did not**
- [x] Check 1 ran meaningfully and correctly reported both buckets clean
- [x] Check 2 ran correctly but had **zero policies to check** — a real limitation of today's data, not the script
- [x] Full report saved via `tee audit-report.txt`, confirmed identical via `cat`
- [ ] No real WARN → fix → OK transition was demonstrated with live data — nothing was flagged this session

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Does an Empty Check 2 Mean the IAM Audit Logic Is Untested?**
> Check 2 never printed a single WARN or OK line. Does that prove it works?

<details>
<summary>My answer</summary>

No — it proves the script didn't crash and correctly handled an empty input, but it says nothing about whether the actual detection logic (the `grep` for wildcard `Action`/`Resource`) would correctly flag a real dangerous policy, because none existed to test it against. This matches Day 03's own finding pattern: a check with nothing to find isn't the same as a check proven to work. Recreating Day 03's overly-permissive policy would be the real test.

</details>

> **🥊 Challenge 2: Why Did IAM Users/Policies Disappear While S3 Buckets Didn't?**
> Both live in the same LocalStack container. Why would one type of resource vanish and not another?

<details>
<summary>My answer</summary>

I don't have a confirmed cause from today's evidence alone — it could be a container restart between Day 03/04 and Day 07 that specifically reset IAM's in-memory store, a LocalStack quirk in how different services persist state, or something else entirely. The honest answer is: this is a real, observed inconsistency worth noting and watching for, not something to explain away with a guess.

</details>

> **🥊 Challenge 3: Was Deleting the Already-Removed Bucket Policy a Wasted Step?**
> The `delete-bucket-policy` call in Part D didn't change anything. Was it pointless?

<details>
<summary>My answer</summary>

Not pointless — it's a legitimate verification step. Running the delete again and getting the same "already gone" confirmation (`NoSuchBucketPolicy`) rules out the possibility that the policy had quietly come back, or that Check 1's earlier "OK" was wrong. A no-op confirmation is still useful evidence, just not the dramatic "found it, fixed it" demonstration Part D was originally designed to show.

</details>

> **🥊 Challenge 4: Given Today's Gaps, What Should Day 12 (or Whenever This Script Gets Revisited) Prioritize?**
> Check 2 was never really tested; a WARN-to-OK fix was never demonstrated. What's the priority fix?

<details>
<summary>My answer</summary>

Recreate a deliberately dangerous resource first — an overly-permissive IAM policy (like Day 03's) or role trust policy — specifically so Check 2 (or a new Check 3) has something real to catch, then go through the full detect → fix → re-verify cycle properly. Building more checks onto a script that's never actually caught anything real yet is less valuable than first confirming the checks it has actually work.

</details>

---

## 🧩 Quick Brain Check

1. Why is an empty result from a check different from a confirmed-passing result?
2. What would need to be true for Check 2's logic to actually be considered "tested"?
3. Why might different AWS services' emulated state survive differently across the same container's lifetime?
4. Why is re-confirming an already-known state (Part D) still useful, even without a dramatic before/after?
5. What should come before adding more checks to an audit script that hasn't yet proven it catches anything real?

---

## 🐛 Errors / Gotchas I Hit

- **Day 03's IAM users and custom policies were unexpectedly gone** by today, while Day 05/06's S3 and Lambda resources persisted — a real, unexplained inconsistency worth tracking rather than assuming "everything always persists."
- **Check 2 ran against zero policies**, so its detection logic was never actually exercised this session — correctly distinguished from "Check 2 passed."
- **Part D's "fix" was a no-op** — the bucket policy was already removed at the end of Day 05, so no real WARN-to-OK transition happened with live data today.
- The script itself had no bugs — every issue today was about the environment's state, not the code.

---

## 🔐 Security Relevance

An audit script is only as good as what it's actually been proven to catch — today's honest result is a reminder that "the script ran and reported all-clear" needs the same scrutiny as any other security tool's "no findings" result. Before trusting `cloudaudit.sh` on a more complex or real environment, it needs to be run against at least one deliberately-reintroduced, known-bad resource per check, to confirm the detection logic actually fires when it should.

---

## 🧠 Today's Takeaway

`cloudaudit.sh` came together correctly and cleanly, built in the same spirit as earlier phases' self-built audit tools — but today's real lesson was about trusting an "all clear" result honestly. Check 1 was genuinely exercised and passed; Check 2 never got real data to work with; and the one "fix" attempted turned out to already be done. None of that makes the script broken — it makes today's environment state the actual story, and documenting that honestly is more useful than claiming a clean audit that wasn't fully tested.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 08**
