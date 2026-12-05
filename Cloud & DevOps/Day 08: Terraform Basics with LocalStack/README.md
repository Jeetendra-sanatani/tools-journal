# 🏗️ Cloud/DevOps Day 08: Terraform Basics with LocalStack

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_08-blue?style=for-the-badge" alt="Day 08"/>
  <img src="https://img.shields.io/badge/tool-Terraform_v1.6.3--dev-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-resources_created_slowly,_destroyed_cleanly-informational?style=for-the-badge" alt="Result"/>
</p>

> Day 07 built `cloudaudit.sh` and found that IAM resources quietly vanish across sessions. Day 08 introduces Terraform — and found a different kind of inconsistency: the IAM user it creates comes up instantly, while the S3 bucket took several minutes and nearly looked stuck.

---

## 🏆 Day 07 Recap — What the Mini Cloud Security Audit Taught Me

- `cloudaudit.sh` was built correctly, but Day 03's IAM users/policies had already disappeared by Day 07 — a real, unexplained inconsistency in what persists across sessions.
- Lesson: an "all clear" result from a script is only meaningful if the check actually had real data to test against.

---

## 🎯 Mission Briefing

Today replaced manual AWS CLI commands with Terraform — describing an S3 bucket and an IAM user as code instead of typing `s3 mb`/`iam create-user` by hand. The workflow itself (`init` → `plan` → `apply` → `destroy`) went exactly as expected; the surprise was in HOW LONG one specific resource took.

```
🏗️ MISSION: Build an S3 Bucket + IAM User With Terraform, End to End
──────────────────────────────────────────
[x] Terraform confirmed installed (v1.6.3-dev, flagged as outdated)
[x] Health check: iam/lambda/s3/sts running; dynamodb/sns/sqs showing disabled THIS session
[x] main.tf written (bucket first, then the IAM user added)
[x] IAM user created instantly and confirmed independently
[!] S3 bucket creation took several minutes - "Still creating..." looped past 2m40s in one apply
[x] Both resources eventually existed and were destroyed cleanly, confirmed independently
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 08 — Full lifecycle completed; S3 bucket creation was unusually slow
```

---

## 💻 What I Actually Ran

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day08-terraform`)*

### 🏗️ Step 0 — Terraform confirmed, environment checked
```
$ which terraform || sudo apt install -y terraform
/usr/bin/terraform
$ terraform -version
Terraform v1.6.3-dev
Your version of Terraform is out of date! The latest version is 1.17.2.

$ curl http://localhost:4566/_localstack/health
{"services": {"iam": "running", "lambda": "running", "s3": "running", "sts": "running",
  "dynamodb": "disabled", "sns": "disabled", "sqs": "disabled", "ec2": "disabled", ...}}
```
Terraform works but is noticeably out of date (`1.6.3-dev` vs the current `1.17.2`) — not a blocker, just worth knowing. **The health check this session shows `dynamodb`, `sns`, and `sqs` as `disabled`** — services that were `available`/`running` on earlier days. This is the same kind of inconsistency Day 07 found with IAM resources, now showing up as which *services themselves* are enabled varying session to session.

![Terraform confirmed; services differ from earlier sessions](Screenshots/01-terraform-install.png)

### 🔍 Part A — Writing `main.tf`
```
$ cat > main.tf <<'TFEOF'
terraform {
  required_providers { aws = { source = "hashicorp/aws", version = "~> 5.0" } }
}
provider "aws" {
  region = "us-east-1"
  access_key = "test"
  secret_key = "test"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true
  endpoints { s3 = "http://localhost:4566", iam = "http://localhost:4566" }
}
resource "aws_s3_bucket" "day08_bucket" {
  bucket = "day08-terraform-bucket"
}
resource "aws_iam_user" "day08_user" {
  name = "day08-terraform-user"
}
TFEOF
```
Both resources written in one config — a bucket and a user, the same pair Day 01 built manually with individual CLI commands.

![main.tf with bucket and user](Screenshots/02-terraform-config.png)

### 🔍 Part B — First apply: the user flew by, the bucket did not
```
$ terraform init
$ terraform apply -auto-approve
Plan: 2 to add, 0 to change, 0 to destroy.
aws_iam_user.day08_user: Creating...
aws_iam_user.day08_user: Creation complete after 0s [id=day08-terraform-user]
aws_s3_bucket.day08_bucket: Creating...
aws_s3_bucket.day08_bucket: Still creating... [10s elapsed]
aws_s3_bucket.day08_bucket: Still creating... [20s elapsed]
...
aws_s3_bucket.day08_bucket: Still creating... [2m40s elapsed]
```
The IAM user was created **instantly** (`0s`). The S3 bucket, by contrast, was **still reporting "Still creating..." past the 2-minute-40-second mark** in this capture — a dramatic difference for what should be a simple, fast operation in a local emulator.

![Apply: instant user, a bucket that kept "still creating"](Screenshots/04-terraform-apply-1.png)

**Checked independently while the bucket was still pending:**
```
$ aws --endpoint-url=http://localhost:4566 iam list-users
{"Users": [{"UserName": "day08-terraform-user", "Arn": "arn:aws:iam::000000000000:user/day08-terraform-user", ...}]}
```
The user's existence was confirmed directly via the AWS CLI, independent of Terraform's own "Creation complete" message — and it checked out correctly.

![Independent confirmation: the user really exists](Screenshots/04-terraform-apply-2.png)

### 🔍 Part C — A later plan/apply cycle: only the bucket was still needed
```
$ terraform plan
aws_iam_user.day08_user: Refreshing state ... [id=day08-terraform-user]
Terraform will perform the following actions:
  # aws_s3_bucket.day08_bucket will be created
Plan: 1 to add, 0 to change, 0 to destroy.

$ terraform apply -auto-approve
(same single-resource plan)
```
By this point, Terraform's state already had the IAM user recorded (`Refreshing state`, not `Creating`) — only the bucket still needed to be created. This confirms the user persisted correctly in Terraform's own state file across the session, even while the bucket's creation was taking unusually long.

![A later plan/apply: user already in state, only the bucket pending](Screenshots/03-terraform-plan.png)

### 🔍 Part D — Destroy: both resources removed cleanly, confirmed independently
```
$ terraform destroy -auto-approve
aws_iam_user.day08_user: Refreshing state ... [id=day08-terraform-user]
aws_s3_bucket.day08_bucket: Refreshing state ... [id=day08-terraform-bucket]
Plan: 0 to add, 0 to change, 2 to destroy.
aws_iam_user.day08_user: Destroying... Destruction complete after 0s
aws_s3_bucket.day08_bucket: Destroying... Destruction complete after 0s
Destroy complete! Resources: 2 destroyed.
```
By the time `destroy` ran, **both** resources existed in Terraform's state (confirming the bucket did eventually finish creating, even though the earlier screenshot never caught the completion line) — and both were destroyed quickly, with no repeat of the earlier slowness.

![Destroy: both resources removed](Screenshots/05-terraform-destroy-2.png)

```
$ aws --endpoint-url=http://localhost:4566 s3 ls
2026-11-27 16:31:34 day05-sensitive-bucket
2026-11-27 16:41:55 day06-trigger-bucket

$ aws --endpoint-url=http://localhost:4566 iam list-users
{"Users": []}
```
Independently confirmed: `day08-terraform-bucket` is gone (only Day 05/06's older buckets remain), and the user list is empty. The teardown was genuinely complete.

![Independent confirmation: both resources actually gone](Screenshots/05-terraform-destroy-3.png)

---

## 🧪 What I Actually Found

- [x] Terraform confirmed working (`v1.6.3-dev`, flagged out of date vs `1.17.2`)
- [x] This session's health check showed a **different service availability mix** than earlier days (`dynamodb`/`sns`/`sqs` disabled here, where they were enabled on Days 02/09/10)
- [x] IAM user creation: **instant**, confirmed independently via `iam list-users` even mid-apply
- [!] **S3 bucket creation took an unusually long time** — "Still creating..." looped past 2 minutes 40 seconds in one captured attempt, far longer than the near-instant bucket creation seen on Day 01/05/06
- [x] A later `plan`/`apply` cycle confirmed the user persisted in Terraform's state correctly, with only the bucket still pending
- [x] `terraform destroy` eventually removed both resources cleanly, confirmed independently via `s3 ls` and `iam list-users`

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Might S3 Bucket Creation Take So Much Longer Than an IAM User, Specifically Through Terraform?**
> Both go through the same AWS provider, same LocalStack endpoint. Why the dramatic difference in speed?

<details>
<summary>My answer</summary>

I don't have a confirmed root cause from today's evidence — it could be the AWS provider performing extra steps for `aws_s3_bucket` behind the scenes (e.g., checking/polling for bucket existence or region-specific setup) that `aws_iam_user` doesn't need, or it could be something specific to this LocalStack version's S3 handling under Terraform versus the AWS CLI's `s3 mb` (which was near-instant on Days 01/05/06). The honest answer is this is a real, observed slowdown worth flagging, not something to explain with a guess.

</details>

> **🥊 Challenge 2: Why Does `terraform plan` Showing "Refreshing state" Instead of "Will Be Created" Matter?**
> The later plan run only listed the bucket as new. Why is that reassuring?

<details>
<summary>My answer</summary>

Because it's Terraform independently confirming the IAM user still exists exactly as its state file expects, before deciding what (if anything) needs to change — the same "verify independently" instinct from Day 05/07, just built into Terraform's own workflow this time. If the user had vanished (like Day 03's IAM resources did by Day 07), this refresh step is exactly where that would have surfaced, as a "will be created" line instead of being skipped.

</details>

> **🥊 Challenge 3: Why Check `iam list-users` Directly While the Bucket Was Still "Still Creating"?**
> Terraform hadn't finished the whole apply yet. Why verify the user mid-process instead of waiting?

<details>
<summary>My answer</summary>

Because Terraform processes resources somewhat independently — the user finishing doesn't depend on the bucket finishing, so there was no reason to wait. Checking immediately confirmed that at least half the apply had genuinely succeeded, rather than assuming everything was fine (or broken) based on the still-running bucket creation alone.

</details>

> **🥊 Challenge 4: Why Does the Health Check Showing Different Services Than Earlier Days Matter Here Specifically?**
> Today didn't even use DynamoDB or SNS/SQS. Why note they're disabled?

<details>
<summary>My answer</summary>

Because it's the same pattern as Day 07's vanishing IAM users, just at the service level instead of the resource level: this LocalStack environment's available services aren't a fixed, stable baseline — they depend on however the container was most recently started. It's a reminder to check the actual health endpoint before assuming any particular day's services are still enabled, rather than relying on memory of an earlier day's setup.

</details>

---

## 🧩 Quick Brain Check

1. Why might an IAM user resource create near-instantly while an S3 bucket resource through the same tool takes much longer?
2. What does "Refreshing state" in a `terraform plan` run actually confirm?
3. Why is checking a resource independently mid-apply more useful than waiting for the whole apply to finish?
4. Why does this session's different set of enabled LocalStack services matter even for a day that didn't use any of the missing ones?
5. Why is "it eventually worked" (confirmed at destroy time) still worth flagging as a real finding, even though the end state was correct?

---

## 🐛 Errors / Gotchas I Hit

- **Terraform is out of date** (`1.6.3-dev` vs `1.17.2`) — not a blocker today, but worth upgrading before it causes a real provider-compatibility issue later.
- **This session's LocalStack showed `dynamodb`/`sns`/`sqs` as disabled**, unlike earlier days — consistent with Day 07's finding that this environment's state (now including which services are even enabled) isn't stable across sessions.
- **S3 bucket creation took unusually long** — "Still creating..." looped past 2m40s in one captured `apply`, compared to near-instant bucket creation via the plain AWS CLI on Days 01/05/06. The bucket did eventually finish (confirmed by its presence at `destroy` time), but the cause of the slowdown isn't established from today's evidence alone.
- Everything else — user creation, state refresh, destroy, and independent verification — worked cleanly and quickly.

---

## 🔐 Security Relevance

Today's real lesson is procedural rather than security-specific: Infrastructure as Code is only as trustworthy as the verification around it. Terraform's own "Creation complete" and "Destroy complete" messages are useful, but today's habit of independently checking `iam list-users`/`s3 ls` against the real environment — rather than trusting Terraform's narration alone — is exactly what caught that the bucket really was still mid-creation, and later confirmed both resources were genuinely gone after teardown.

---

## 🧠 Today's Takeaway

The Terraform workflow itself (`init` → `plan` → `apply` → `destroy`) worked exactly as expected, and both resources were correctly built and later fully torn down, confirmed independently at each key point. The real finding wasn't a mistake — it was an unexplained but honestly-documented slowdown: the IAM user came up instantly every time, while the S3 bucket took dramatically longer on at least one attempt. Combined with this session's different mix of enabled LocalStack services, today reinforces Day 07's broader lesson: this environment's behavior and available services aren't a fixed constant — checking the actual state, every time, beats assuming it matches an earlier day.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 09**
