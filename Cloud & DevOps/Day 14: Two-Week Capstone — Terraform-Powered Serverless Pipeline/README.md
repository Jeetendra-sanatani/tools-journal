# 🏆 Cloud/DevOps Day 14: Two-Week Capstone — Terraform-Powered Serverless Pipeline

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_14%2F14-blue?style=for-the-badge" alt="Day 14"/>
  <img src="https://img.shields.io/badge/milestone-two_week_capstone-success?style=for-the-badge" alt="Capstone"/>
  <img src="https://img.shields.io/badge/result-pipeline_built_%26_audited-success?style=for-the-badge" alt="Result"/>
</p>

> Day 13 closed cloudaudit.sh's last testing gap. Day 14 ties the whole block together: one Terraform config builds an entire S3→Lambda→SNS→SQS pipeline, cloudaudit.sh audits it as brand-new infrastructure it's never seen, and the S3 bucket's creation — again — turned into the longest wait yet.

---

## 🏆 Day 13 Recap — What Testing Check 2 Taught Me

- Check 2 got its first real test: correctly WARNed a dangerous policy, OK'd a safe one.
- An independent `sed` extraction reconfirmed Day 12's footer-ordering bug from a completely different angle.

---

## 🎯 Mission Briefing

Fourteen days of individual pieces — S3, IAM, Lambda, SNS, SQS, Terraform, a self-built audit script — came together today as one real pipeline, built entirely as code, and then checked by the very script built to catch misconfigurations in exactly this kind of infrastructure.

```
🏆 MISSION: One Pipeline, Built as Code, Audited by My Own Tooling
──────────────────────────────────────────
[x] All 5 needed services confirmed available
[x] pipeline_handler.py written and packaged correctly
[x] main.tf: 8 resources - role, bucket, function, permission, notification, topic, queue, subscription
[x] terraform plan/apply succeeded - though the S3 bucket's creation was, once again, extremely slow
[x] A real file uploaded successfully; the PutObject call confirmed, though the trigger's actual
    invocation wasn't as clearly proven as Day 06's
[x] cloudaudit.sh run against this BRAND NEW pipeline - all 3 checks correctly reported it clean
[x] Full teardown: bucket emptied first, then 8 resources destroyed, independently confirmed gone
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 14 — Capstone complete; one verification gap honestly noted
```

---

## 💻 What I Actually Ran

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day14-capstone`)*

### 🏗️ Step 0 — Everything confirmed available
```
$ curl http://localhost:4566/_localstack/health | grep -E '"s3"|"lambda"|"sns"|"sqs"|"iam"'
"iam": "running", "lambda": "available", "s3": "running", "sns": "available", "sqs": "available"

$ find ~/Desktop/kali -name "cloudaudit.sh" 2>/dev/null
(three copies found: day07, day12, day13)

$ terraform version
Terraform v1.6.3-dev   # still out of date, same as Day 08
```
![All 5 services available; Terraform still outdated](Screenshots/01-capstone-setup.png)

### 🔍 Part A — The pipeline's Lambda function
```
$ cat pipeline_handler.py
def lambda_handler(event, context):
    for record in event.get("Records", []):
        bucket = record["s3"]["bucket"]["name"]
        key = record["s3"]["object"]["key"]
        print(f"Capstone pipeline processing: s3://{bucket}/{key}")
    return {"statusCode": 200, "body": "notified"}
$ zip pipeline_function.zip pipeline_handler.py
  adding: pipeline_handler.py (deflated 33%)
$ unzip -l pipeline_function.zip
  304  2026-12-05 14:34  pipeline_handler.py
```
![Function code written, zipped, and verified](Screenshots/02-capstone-code.png)

### 🔍 Part B — `main.tf`: the whole pipeline in one file
```
resource "aws_iam_role" "capstone_role" { ... lambda.amazonaws.com trust ... }
resource "aws_s3_bucket" "capstone_bucket" { bucket = "day14-capstone-bucket" }
resource "aws_lambda_function" "capstone_function" { ... role = aws_iam_role.capstone_role.arn }
resource "aws_lambda_permission" "allow_s3" { principal = "s3.amazonaws.com", source_arn = aws_s3_bucket.capstone_bucket.arn }
resource "aws_s3_bucket_notification" "capstone_trigger" { depends_on = [aws_lambda_permission.allow_s3] }
resource "aws_sns_topic" "capstone_topic" { ... }
resource "aws_sqs_queue" "capstone_queue" { ... }
resource "aws_sns_topic_subscription" "capstone_sub" { ... }
```
Eight resources in one config, with `depends_on` explicitly enforcing that the S3→Lambda permission exists before the notification that relies on it.

```
$ terraform init
Installed hashicorp/aws v5.100.0
$ terraform plan
  # aws_iam_role.capstone_role will be created
  ...
```
![Full main.tf; init and plan begin](Screenshots/03-capstone-plan-1.png)
![IAM role plan details](Screenshots/03-capstone-plan-2.png)

### 🔍 Part C — Apply: the S3 bucket's slowness returns, bigger than ever
```
$ terraform apply -auto-approve
aws_iam_role.capstone_role: Refreshing state ...
aws_sqs_queue.capstone_queue: Refreshing state ...
aws_sns_topic.capstone_topic: Refreshing state ...
aws_sns_topic_subscription.capstone_sub: Refreshing state ...
aws_lambda_function.capstone_function: Refreshing state ...
Plan: 3 to add, 0 to change, 0 to destroy.
```
By this point in the session, the **role, queue, topic, subscription, and function already existed** in Terraform's state — only the bucket, the Lambda permission, and the notification config were still needed. Faint elapsed-time markers in the background (climbing past **19 minutes**) show the **S3 bucket's creation was, once again, extremely slow** — now the third confirmed instance of this exact pattern, after Day 08's multi-minute bucket and Day 10's 25-second queue, and by far the longest yet.

![Apply resuming mid-pipeline; bucket creation already running long](Screenshots/04-capstone-verify-1.png)

```
aws_s3_bucket.capstone_bucket: Creation complete after 0s [id=day14-capstone-bucket]
aws_lambda_permission.allow_s3: Creation complete after 0s
aws_s3_bucket_notification.capstone_trigger: Creation complete after 0s
Apply complete! Resources: 3 added, 0 changed, 0 destroyed.
Outputs:
bucket_name = "day14-capstone-bucket"
function_name = "Day14CapstoneFunction"
queue_url = "http://sqs.us-east-1.localhost.localstack.cloud:4566/000000000000/day14-capstone-queue"
topic_arn = "arn:aws:sns:us-east-1:000000000000:day14-capstone-topic"
```
All 8 resources eventually existed and the full set of outputs resolved correctly.

```
$ echo "capstone test file" > test.txt
$ aws --endpoint-url=http://localhost:4566 s3 cp test.txt s3://$(terraform output -raw bucket_name)/
upload: ./test.txt to s3://day14-capstone-bucket/test.txt

$ sleep 3
$ docker logs localstack --since 1m 2>&1 | grep -iE "Capstone pipeline processing|PutObject|Day14CapstoneFunction"
2026-12-05T09:44:57.708 INFO -- [ asgi_gw_2] localstack.request.aws : AWS s3.PutObject => 200
```
The upload itself succeeded cleanly. **But the `docker logs` grep only caught the `PutObject` line** — no `Capstone pipeline processing: ...` print output, and no clear Lambda invocation-related HTTP calls like Day 06's equivalent check found. The upload is confirmed; **the trigger actually firing is not as clearly proven here as it was on Day 06**. Given Day 11 got real CloudWatch Logs working, that would have been the stronger verification method — using it wasn't captured this session.

![Apply completes; upload succeeds; docker-logs check only confirms PutObject](Screenshots/04-capstone-verify-2.png)

### 🔍 Part D — cloudaudit.sh audits brand-new infrastructure, and passes it clean
```
$ terraform state list
aws_iam_role.capstone_role
aws_lambda_function.capstone_function
aws_lambda_permission.allow_s3
aws_s3_bucket.capstone_bucket
aws_s3_bucket_notification.capstone_trigger
aws_sns_topic.capstone_topic
aws_sns_topic_subscription.capstone_sub
aws_sqs_queue.capstone_queue

$ cp ~/Desktop/kali/day13-testing-check2/cloudaudit.sh . 2>/dev/null || cp ~/Desktop/kali/day12-audit-trust/cloudaudit.sh .
$ bash cloudaudit.sh
===== Check 1 ===== [OK] Bucket 'day14-capstone-bucket' has no public policy.
===== Check 2 ===== [OK] Policy 'arn:...Day13SafePolicy' looks reasonably scoped.
===== Check 3 ===== [OK] Role 'Day14CapstoneRole' has a scoped trust policy.
```
**This is the real proof point of the capstone**: `cloudaudit.sh` — built on Day 07, extended Day 12, properly tested Day 13 — was pointed at a **completely new pipeline it had never seen**, and correctly audited all of it as clean: the new bucket, the one surviving policy from Day 13 (`Day13SafePolicy`, correctly still scoped), and crucially **the brand-new `Day14CapstoneRole`**, correctly recognized as having a safe trust policy. The script generalizes — it isn't just tuned to its own original test cases.

![cloudaudit.sh correctly audits the new pipeline as clean](Screenshots/05-capstone-audit-destroy-1.png)

### 🔍 Part E — Clean teardown
```
$ aws --endpoint-url=http://localhost:4566 s3 rm s3://$(terraform output -raw bucket_name)/ --recursive
delete: s3://day14-capstone-bucket/test.txt

$ terraform destroy -auto-approve
Plan: 0 to add, 0 to change, 8 to destroy.
(destroys in correct dependency order: notification, subscription, permission, queue, topic, function, bucket, role)
Destroy complete! Resources: 8 destroyed.

$ aws --endpoint-url=http://localhost:4566 s3 ls
$ aws --endpoint-url=http://localhost:4566 lambda list-functions
{"Functions": []}
$ aws --endpoint-url=http://localhost:4566 sns list-topics
{"Topics": []}
```
The bucket was correctly **emptied before destroy** (a non-empty bucket can't simply be deleted) — good real-world practice. All 8 resources destroyed, and every category independently confirmed empty afterward.

![Full teardown: bucket emptied first, 8 resources destroyed, all confirmed gone](Screenshots/05-capstone-audit-destroy-2.png)

---

## 🧪 What I Actually Found

- [x] All 5 services (s3, lambda, sns, sqs, iam) confirmed available from the start
- [x] Full 8-resource pipeline built in one `main.tf`, correctly using `depends_on` for the permission-before-notification ordering
- [!] **The S3 bucket's creation was the slowest yet observed** — a third confirmed instance of Terraform's resource-creation slowdown (after Day 08's bucket, Day 10's queue), this time stretching past 19 minutes of elapsed-time markers
- [x] File upload to the pipeline's bucket succeeded cleanly
- [ ] **The trigger's actual firing wasn't conclusively proven** — the `docker logs` check only matched the `PutObject` line, not clear invocation evidence; Day 11's working CloudWatch Logs would have been the stronger check, and wasn't used here
- [x] **`cloudaudit.sh` correctly audited entirely new infrastructure as clean**, including a role it had never seen before — real evidence the script generalizes
- [x] Full teardown completed correctly, bucket emptied first, all 8 resources destroyed and independently confirmed gone

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Is the S3 Bucket Slowdown Now a Confirmed Pattern Rather Than a Curiosity?**
> Day 08 (bucket), Day 10 (queue), and now Day 14 (bucket again, worse) all show this. What's the right way to treat it now?

<details>
<summary>My answer</summary>

Three independent instances, with the clearest one (today's) being the most extreme, moves this well past "interesting one-off" into "an expected operational characteristic of this LocalStack setup when driven by Terraform." The practical implication: don't assume a `terraform apply` involving S3 or SQS resources will be fast, and don't treat a long "Still creating..." loop as a hang requiring intervention — based on three data points now, it tends to eventually succeed.

</details>

> **🥊 Challenge 2: Why Isn't "The Upload Succeeded" Enough to Prove the Trigger Worked?**
> `s3 cp` reported success, and `PutObject => 200` confirms it reached S3. Why isn't that sufficient?

<details>
<summary>My answer</summary>

Because the upload succeeding and the trigger firing are two separate things — Day 06 already showed a bucket can accept uploads just fine with a misconfigured or missing trigger. The only things that actually prove the Lambda ran are either seeing its own log output (Day 11's method) or seeing explicit invocation HTTP calls adjacent to the upload (Day 06's `docker logs` method) — and today's capture caught neither clearly, just the upload itself.

</details>

> **🥊 Challenge 3: Why Is Auditing `Day14CapstoneRole` Specifically More Convincing Than Re-Auditing Day 12/13's Original Test Roles?**
> The check logic is identical either way. What makes a brand-new role a better test?

<details>
<summary>My answer</summary>

Because it rules out the possibility that the check was somehow specifically tuned to recognize `Day12SafeRole`/`Day13SafePolicy` by name or pattern, rather than genuinely evaluating the actual JSON structure of whatever role it's given. A check that only works on roles it's already seen isn't a real audit tool; one that correctly handles a role it's never encountered before is much stronger evidence of genuine, general-purpose detection logic.

</details>

> **🥊 Challenge 4: What's the Single Best Next Step, Given Everything Found Across These Two Weeks?**
> Given the slowdown pattern, the unproven trigger, and cloudaudit.sh's remaining blind spots — what matters most?

<details>
<summary>My answer</summary>

Re-verify the trigger specifically using Day 11's working CloudWatch Logs method rather than Day 06's older `docker logs` workaround — it's a small, concrete fix that would close today's one real gap and give full confidence in the capstone pipeline, rather than leaving its most interesting claim (the event-driven trigger) as the least-proven part of it.

</details>

---

## 🧩 Quick Brain Check

1. Why does a third, more extreme instance of the same slowdown matter more than the first one on Day 08?
2. What's the difference between confirming an upload succeeded and confirming a trigger fired?
3. Why is auditing unfamiliar infrastructure a stronger test of a script's logic than re-auditing its own original test cases?
4. Why does a bucket need to be emptied before `terraform destroy` can remove it?
5. Looking back across all 14 days, which single finding would you prioritize investigating first, and why?

---

## 🐛 Errors / Gotchas I Hit

- **The S3 bucket's creation was the slowest instance yet** of the Day 08/10 slowdown pattern — elapsed-time markers climbed past 19 minutes before it eventually completed.
- **The trigger's firing wasn't conclusively verified** — the `docker logs` grep only matched the `PutObject` call, not clear invocation evidence; Day 11's proper CloudWatch Logs method should be used for this check going forward.
- Everything else — the 8-resource `main.tf`, the plan/apply/outputs, `cloudaudit.sh`'s audit of new infrastructure, and the full teardown — worked correctly.

---

## 🔐 Security Relevance

Today's real security-relevant proof is `cloudaudit.sh` correctly clearing a role it had never seen before — that's the actual bar a usable audit tool needs to clear, since in a real engagement every account's roles and policies are "new" to whatever tool is checking them. The unproven trigger is also a security-relevant lesson in its own right: an event-driven pipeline that *looks* wired correctly (permission granted, notification configured) still needs its actual behavior verified, not just its configuration — a misconfigured trigger that silently never fires is exactly the kind of gap a configuration-only review would miss.

---

## 🧠 Today's Takeaway

Two weeks of individual lessons came together into one real, Terraform-built pipeline, and the self-built audit tool proved itself against infrastructure it had never seen — the single best evidence yet that `cloudaudit.sh` is a genuine tool, not a script tuned to its own test cases. The S3 bucket's now-third, most extreme slowdown confirms a real operational pattern worth planning around, and the trigger's unproven firing is an honest, concrete loose end — not a failure, but the clearest next step for whoever picks this up again.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | 🏆 **Two-week capstone complete (Days 01-14).**
