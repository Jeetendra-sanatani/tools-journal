# 🪣 Cloud/DevOps Day 05: S3 Security Misconfigurations — Bucket Policies & Public Access

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_05-blue?style=for-the-badge" alt="Day 05"/>
  <img src="https://img.shields.io/badge/tool-LocalStack_Community_3.4-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/finding-fix_did_not_hold-critical?style=for-the-badge" alt="Finding"/>
</p>

> Day 04 found that LocalStack lazy-loads some services despite a health check saying "disabled." Day 05 found something more important: the misconfiguration was created and exploited exactly as planned — but removing it **did not actually block access**, a real and significant divergence from how real AWS behaves.

---

## 🏆 Day 04 Recap — What Lambda Taught Me

- Lambda worked despite the health check showing `"disabled"` — LocalStack lazy-loads some services on first real use.
- Lesson: a status summary isn't the final word; the actual behavior has to be tested directly.

---

## 🎯 Mission Briefing

Today deliberately built the single most common real-world AWS finding — a public S3 bucket policy — confirmed it was genuinely exploitable with zero credentials, then tried to fix it. The misconfiguration and exploitation worked exactly as expected. **The fix did not.**

```
🪣 MISSION: Create, Exploit, and Fix a Public S3 Bucket Misconfiguration
──────────────────────────────────────────
[x] Bucket created, "sensitive" file uploaded (private by default)
[x] Public-read policy (Principal: *) applied and confirmed via get-bucket-policy
[x] Unauthenticated curl request confirmed the file WAS readable with zero credentials
[x] Policy removed; get-bucket-policy confirms it's gone (NoSuchBucketPolicy)
[!] Unauthenticated curl request STILL returned the file content after the "fix" — access was
    never actually revoked in this LocalStack environment
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 05 — Misconfiguration + exploitation fully confirmed; the fix did not hold
```

---

## 💻 What I Actually Ran

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day05-s3-misconfig`)*

### 🏗️ Step 0 — Confirm environment
```
$ curl http://localhost:4566/_localstack/health
{"services": {"s3": "running", "lambda": "running", "iam": "running", "sts": "running", ...}}
```
S3 confirmed running (continuing the lazy-loading pattern noticed on Day 04 — more services now show `"running"` than the earlier `"available"`/`"disabled"` labels did).

![Environment confirmed](Screenshots/01-s3-setup.png)

### 🔍 Part A — Bucket created, file uploaded (private by default)
```
$ aws --endpoint-url=http://localhost:4566 s3 mb s3://day05-sensitive-bucket
make_bucket: day05-sensitive-bucket

$ echo "Customer SSNs: 123-45-6789, 987-65-4321 (fake test data)" > sensitive-data.txt
$ aws --endpoint-url=http://localhost:4566 s3 cp sensitive-data.txt s3://day05-sensitive-bucket/
upload: ./sensitive-data.txt to s3://day05-sensitive-bucket/sensitive-data.txt

$ aws --endpoint-url=http://localhost:4566 s3 ls s3://day05-sensitive-bucket/
2026-11-27 16:31:50         57 sensitive-data.txt
```
Bucket and file created cleanly.

![Bucket created, file uploaded](Screenshots/02-s3-bucket-created.png)

### 🔍 Part B — The misconfiguration: a public-read policy applied
```
$ cat public-read-policy.json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "PublicReadGetObject",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::day05-sensitive-bucket/*"
    }
  ]
}

$ aws --endpoint-url=http://localhost:4566 s3api put-bucket-policy \
  --bucket day05-sensitive-bucket --policy file://public-read-policy.json

$ aws --endpoint-url=http://localhost:4566 s3api get-bucket-policy --bucket day05-sensitive-bucket
{"Policy": "{...\"Principal\": \"*\",...\"Resource\": \"arn:aws:s3:::day05-sensitive-bucket/*\"}"}
```
The exact dangerous pattern applied and confirmed: `Principal: "*"`, `s3:GetObject`, on every object in the bucket.

![Public-read policy applied and confirmed](Screenshots/03-s3-public-policy-applied.png)

### 🔍 Part C — Confirmed exploitable with zero credentials
```
$ curl http://localhost:4566/day05-sensitive-bucket/sensitive-data.txt
Customer SSNs: 123-45-6789, 987-65-4321 (fake test data)
```
A plain, unauthenticated HTTP request — no AWS credentials anywhere in the command — returned the full file contents. Exactly the real-world exploit this misconfiguration enables.

![Unauthenticated access confirmed working](Screenshots/04-s3-public-access-confirmed.png)

### 🔍 Part D — The fix: removed the policy... and it didn't help
```
$ aws --endpoint-url=http://localhost:4566 s3api delete-bucket-policy --bucket day05-sensitive-bucket

$ aws --endpoint-url=http://localhost:4566 s3api get-bucket-policy --bucket day05-sensitive-bucket
aws: [ERROR]: An error occurred (NoSuchBucketPolicy) when calling the GetBucketPolicy operation:
The bucket policy does not exist

$ curl -i http://localhost:4566/day05-sensitive-bucket/sensitive-data.txt
HTTP/1.1 200
Content-Type: text/plain
Content-Length: 57
...
Customer SSNs: 123-45-6789, 987-65-4321 (fake test data)
```
`get-bucket-policy` correctly confirms the policy is gone (`NoSuchBucketPolicy`). **But the same unauthenticated `curl` request still returned `HTTP 200` and the full file contents — the fix did not actually revoke access.** This is a genuine, important divergence from real AWS, where removing a public-read bucket policy (with no other public-granting mechanism in play) would correctly restore private access.

![The fix: policy confirmed removed, but access remained open](Screenshots/05-s3-fixed-and-verified.png)

---

## 🧪 What I Actually Found

- [x] Bucket and sensitive file created, private by default
- [x] Public-read bucket policy (`Principal: "*"`) applied and confirmed via `get-bucket-policy`
- [x] **Exploit confirmed**: unauthenticated `curl`, zero AWS credentials, returned the full file
- [x] Policy removal confirmed via the API (`NoSuchBucketPolicy` error on a follow-up check)
- [ ] **Access was NOT actually revoked** — the identical unauthenticated request still returned `HTTP 200` and the file content after the policy was deleted
- [!] This is a real, documented gap between LocalStack Community's S3 behavior and real AWS — not something to treat as "the lab failed," but as a genuine finding about the tool's limits

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Does This Mean S3 Bucket Policies "Don't Work" in LocalStack?**
> The policy was created and confirmed via the API, but access stayed open even after deletion. What's the right conclusion?

<details>
<summary>My answer</summary>

Not that policies "don't work" generally — `put-bucket-policy` and `get-bucket-policy` both behaved correctly as API calls (the policy was stored, retrievable, and later confirmed deleted). The gap is specifically in **enforcement**: LocalStack Community's S3 implementation appears not to actually gate anonymous `GET` requests against the bucket policy the way real AWS S3 does. The API-level bookkeeping is accurate; the access-control enforcement behind it is not equivalent to real AWS.

</details>

> **🥊 Challenge 2: Why Is This Finding More Important Than It Might Seem?**
> The core lesson (public policy = exploitable) was still proven in Part C. Why dwell on Part D's result at all?

<details>
<summary>My answer</summary>

Because if I'd trusted `get-bucket-policy`'s "policy deleted" confirmation alone as proof the bucket was secured — without independently re-testing the actual access — I would have reported a false fix. This is the exact same lesson as Day 04 (don't trust a status/API response as the final word) and as several Pentesting-phase days (verify the actual state, not just a tool's claim about it) — just showing up again in a brand new context.

</details>

> **🥊 Challenge 3: What Would You Actually Need to Do to Properly Secure This Bucket in LocalStack, Given This Finding?**
> If `delete-bucket-policy` alone doesn't close the gap here, what's the real next step?

<details>
<summary>My answer</summary>

Investigate further before assuming the bucket is still exploitable in every case: check LocalStack's own documentation/changelog for known S3 authorization enforcement limitations in Community edition, try the same test against a real AWS S3 bucket (where this exact before/after sequence is well-documented to work correctly) to confirm the lesson is sound even if the LocalStack demo isn't, and consider whether this specific check needs a different verification method in LocalStack (e.g., checking IAM-level deny rules instead of relying on bucket-policy removal alone).

</details>

> **🥊 Challenge 4: Does This Change How You'd Trust Day 07's Audit Script Results?**
> `cloudaudit.sh` (Day 07) checks bucket policies via `get-bucket-policy`, the same API used here. Does today's finding affect that?

<details>
<summary>My answer</summary>

It doesn't invalidate the audit script's DETECTION logic — `get-bucket-policy` correctly reported the policy's presence and later its absence, exactly as the script relies on. What it does highlight is that in LocalStack specifically, a bucket the script marks "OK" (no public policy) might still behave identically to one marked "WARN," because enforcement isn't fully modeled here. On real AWS this gap wouldn't exist, but it's a useful reminder that a script's correctness depends on the enforcement behavior underneath the API it's checking, not just the API's own responses.

</details>

---

## 🧩 Quick Brain Check

1. What's the difference between an API confirming a policy was deleted and that deletion actually having an effect?
2. Why is "the exploit worked, the fix didn't" a more valuable finding to document than just "the lab worked perfectly"?
3. What would be the right way to confirm this isn't just a one-off fluke, rather than a real LocalStack limitation?
4. How does today's finding connect to the pattern from Day 04 (lazy-loading) and from several Pentesting-phase days?
5. Why does a security audit script's reliability depend on more than just the correctness of the API calls it makes?

---

## 🐛 Errors / Gotchas I Hit

- **The core misconfiguration and exploit worked exactly as planned** — public policy applied, confirmed, and genuinely exploitable with zero credentials.
- **The fix did not hold**: after `delete-bucket-policy` succeeded and `get-bucket-policy` confirmed the policy was gone, the identical unauthenticated `curl` request still returned `HTTP 200` with the full file content. This is a real, documented-feeling gap in LocalStack Community's S3 access-control enforcement, not a mistake in the commands run.
- This is flagged as an open finding rather than resolved — worth a follow-up check (e.g., against LocalStack's own docs, or a real AWS test bucket) before treating it as fully understood.

---

## 🔐 Security Relevance

The exploit half of today is the realistic part: a `Principal: "*"` bucket policy really does expose data to anyone, with no credentials needed — exactly how real-world S3 data breaches happen. The fix-that-didn't-hold half is arguably the more valuable lesson for actual security work: **never consider a misconfiguration remediated based on a tool's confirmation message alone** — always re-run the original exploit test after a fix, because the only thing that actually matters is whether the real access is gone, not whether an API says it should be.

---

## 🧠 Today's Takeaway

Day 05 proved the dangerous pattern cleanly — `Principal: "*"` plus `s3:GetObject` really did make a "sensitive" file readable by anyone, no credentials required. But the more important result came from Part D: removing the policy was confirmed by the API, yet the exploit still worked afterward. That's not a failed lab — it's exactly the kind of gap a careful security review is supposed to catch, and a direct reminder (echoing Day 04) that a tool's own confirmation is never a substitute for re-testing the actual behavior.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 06**
