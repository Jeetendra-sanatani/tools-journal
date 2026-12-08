# 🏗️📬 Cloud/DevOps Day 10: Terraform for SNS + SQS — Messaging as Code

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_10-blue?style=for-the-badge" alt="Day 10"/>
  <img src="https://img.shields.io/badge/tool-Terraform_%2B_LocalStack_3.4-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-confirmed_pattern-success?style=for-the-badge" alt="Result"/>
</p>

> Day 08 found an S3 bucket took minutes to create through Terraform. Day 09 built the same SNS→SQS pipeline manually, instantly. Today rebuilt that exact pipeline as Terraform code — and the SQS queue took 25 seconds to create, confirming Day 08's slowdown wasn't a one-off.

---

## 🏆 Day 09 Recap — What Manual SNS + SQS Taught Me

- The health check showed `sns`/`sqs` as "disabled," yet both worked perfectly — Day 04's lazy-loading finding confirmed a second time.
- A received-but-undeleted message needed a 30-second wait (the visibility timeout) before a reliable second attempt.
- The actual queue message arrives wrapped in a full SNS notification envelope, not the raw published content directly.

---

## 🎯 Mission Briefing

Today rebuilt Day 09's exact topic→queue→subscription pipeline, this time in one `main.tf`, using Terraform's automatic resource references (`aws_sns_topic.day10_topic.arn`) instead of Day 09's manual ARN look-ups. The build succeeded cleanly — and produced a second, clear data point for Day 08's "Terraform-created resources are sometimes much slower" finding.

```
🏗️📬 MISSION: Rebuild the SNS->SQS Pipeline as Terraform Code
──────────────────────────────────────────
[x] Health check: everything stable and available this session (unlike Day 08/09's fluctuations)
[x] main.tf written with automatic .arn references - no manual ARN lookups needed
[x] terraform plan correctly showed 3 resources to add
[!] SNS topic + subscription created instantly; the SQS queue took 25 seconds - a SECOND
    confirmed case of this exact slowdown pattern (Day 08's bucket was the first)
[x] Pipeline verified independently: a real message published and received, full SNS envelope
    present, matching Day 09's manually-built pipeline exactly
[x] destroy revealed SNS's own auto-generated topic policy - a Principal:"*" that's actually
    SAFE because it's conditioned on the account's own SourceOwner
[x] All 3 resources destroyed; list-topics confirmed empty independently
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 10 — Pipeline rebuilt as code, verified identical to Day 09's manual build
```

---

## 💻 What I Actually Ran

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day10-terraform-sns-sqs`)*

### 🏗️ Step 0 — A stable health check, for once
```
$ curl http://localhost:4566/_localstack/health | grep -E '"sns"|"sqs"'
"sns": "available", "sqs": "available"
```
Unlike Day 08/09's fluctuating service lists, this session showed `sns`, `sqs`, `lambda`, `iam`, `s3`, and `sts` **all available** from the start.

![Stable health check this session](Screenshots/01-day10-setup.png)

### 🔍 Part A — `main.tf`, using automatic resource references
```
$ cat main.tf
resource "aws_sns_topic" "day10_topic" {
  name = "day10-tf-topic"
}
resource "aws_sqs_queue" "day10_queue" {
  name = "day10-tf-queue"
}
resource "aws_sns_topic_subscription" "day10_sub" {
  topic_arn = aws_sns_topic.day10_topic.arn
  protocol  = "sqs"
  endpoint  = aws_sqs_queue.day10_queue.arn
}
output "topic_arn" { value = aws_sns_topic.day10_topic.arn }
output "queue_url"  { value = aws_sqs_queue.day10_queue.id }
```
`topic_arn = aws_sns_topic.day10_topic.arn` resolves automatically — no `get-queue-attributes`/`list-policies --query` lookups needed, unlike Day 09's manual sequence.

![main.tf with automatic .arn references](Screenshots/02-day10-config.png)

### 🔍 Part B — Plan: 3 resources
```
$ terraform init
Installed hashicorp/aws v5.100.0 (signed by HashiCorp)
$ terraform plan
  # aws_sns_topic.day10_topic will be created
  # aws_sns_topic_subscription.day10_sub will be created
  # aws_sqs_queue.day10_queue will be created
Plan: 3 to add, 0 to change, 0 to destroy.
```
Exactly the three resources expected: topic, queue, subscription.

![Plan: 3 resources](Screenshots/03-day10-apply-1.png)
![Full plan continued](Screenshots/03-day10-apply-2.png)

### 🔍 Part C — Apply: a second confirmed case of Terraform's slowdown
```
$ terraform apply -auto-approve
aws_sns_topic.day10_topic: Creating...
aws_sqs_queue.day10_queue: Creating...
aws_sns_topic.day10_topic: Creation complete after 0s [id=arn:aws:sns:us-east-1:000000000000:day10-tf-topic]
aws_sqs_queue.day10_queue: Still creating... [10s elapsed]
aws_sqs_queue.day10_queue: Still creating... [20s elapsed]
aws_sqs_queue.day10_queue: Creation complete after 25s [id=http://sqs.us-east-1.localhost.localstack.cloud:4566/000000000000/day10-tf-queue]
aws_sns_topic_subscription.day10_sub: Creating...
aws_sns_topic_subscription.day10_sub: Creation complete after 0s
Apply complete! Resources: 3 added, 0 changed, 0 destroyed.
Outputs:
queue_url = "http://sqs.us-east-1.localhost.localstack.cloud:4566/000000000000/day10-tf-queue"
topic_arn = "arn:aws:sns:us-east-1:000000000000:day10-tf-topic"
```
**The topic and subscription were created instantly (`0s` each)** — but **the SQS queue took 25 seconds**, the exact same kind of delay Day 08 found with an S3 bucket (which took even longer, over 2m40s). The same manual `sqs create-queue` via the AWS CLI on Day 09 was instant. This is now a **second, independent confirmation** that specific resource types are noticeably slower to create through Terraform's AWS provider than through the plain AWS CLI, in this LocalStack setup.

![Apply: topic+subscription instant, queue takes 25s](Screenshots/03-day10-apply-3.png)

### 🔍 Part D — Verified independently: identical pipeline behavior to Day 09
```
$ TOPIC_ARN=$(terraform output -raw topic_arn)
$ QUEUE_URL=$(terraform output -raw queue_url)
$ aws --endpoint-url=http://localhost:4566 sns publish --topic-arn "$TOPIC_ARN" --message '{"event": "day10_terraform_test"}'
{"MessageId": "d1add6c9-e38d-45cf-879a-4bfd98fb438f"}

$ sleep 2
$ aws --endpoint-url=http://localhost:4566 sqs receive-message --queue-url "$QUEUE_URL" --max-number-of-messages 1
{"Messages": [{
  "Body": "{\"Type\": \"Notification\", \"MessageId\": \"d1add6c9-e38d-45cf-879a-4bfd98fb438f\",
   \"TopicArn\": \"arn:...day10-tf-topic\", \"Message\": \"{\\\"event\\\": \\\"day10_terraform_test\\\"}\",
   \"Timestamp\": \"2026-12-03T11:47:12.969Z\", ..., \"Signature\": \"...\", \"SigningCertURL\": \"...\"}"
}]}
```
The Terraform-built pipeline behaves **exactly like Day 09's manually-built one**: the `MessageId` matches between `publish` and `receive-message`, and the same full SNS notification envelope wraps the original content.

![Message published and received through the Terraform-built pipeline](Screenshots/04-day10-verify.png)

### 🔍 Part E — Destroy, with a real finding in the topic's own default policy
```
$ terraform destroy -auto-approve
# aws_sns_topic.day10_topic will be destroyed
  policy = jsonencode({
    Statement = [{
      Action = ["SNS:GetTopicAttributes", ..., "SNS:Publish", "SNS:Receive"]
      Condition = { StringEquals = { "AWS:SourceOwner" = "000000000000" } }
      Effect = "Allow"
      Principal = { AWS = "*" }
      Resource = "arn:aws:sns:us-east-1:000000000000:day10-tf-topic"
    }]
  })
```
Interesting detail surfaced by the destroy diff: the topic had an **auto-generated default policy** with `Principal: {"AWS": "*"}` — on its own, exactly the dangerous pattern Days 03/05/12/13 flagged. **But it's paired with a `Condition: StringEquals AWS:SourceOwner = "000000000000"`**, which restricts it to only the same AWS account, not literally anyone. This is AWS's own standard default SNS topic policy — a genuinely safe pattern despite the bare `Principal: "*"`, and a useful nuance: `cloudaudit.sh`'s current Check logic (a plain `grep` for `"Principal": "*"`) would likely flag this as a false positive if pointed at a default SNS topic policy, since it doesn't account for a mitigating `Condition`.

```
Destroy complete! Resources: 3 destroyed.
$ aws --endpoint-url=http://localhost:4566 sns list-topics
{"Topics": []}
$ aws --endpoint-url=http://localhost:4566 sqs list-queues
```
All three resources destroyed; `sns list-topics` independently confirmed empty. **`sqs list-queues`' own output wasn't captured** in this session's evidence — the same honest gap as Day 09.

![Destroy: topic's default policy revealed, all 3 resources removed](Screenshots/05-day10-destroy-1.png)
![Destroy complete, topics confirmed empty](Screenshots/05-day10-destroy-2.png)

---

## 🧪 What I Actually Found

- [x] Health check stable this session — all needed services available from the start
- [x] `main.tf` correctly used automatic `.arn` references, avoiding Day 09's manual ARN lookups
- [x] `terraform plan` correctly predicted 3 resources
- [!] **SQS queue creation took 25 seconds through Terraform** — a second confirmed case of the slowdown pattern Day 08 found with an S3 bucket; the same resource type was instant via the plain AWS CLI on Day 09
- [x] Topic and subscription created instantly (`0s` each)
- [x] Pipeline independently verified: real message published, received, SNS envelope confirmed identical to Day 09's manually-built version
- [x] **Found a genuinely safe `Principal: "*"` pattern** — SNS's own default topic policy, conditioned on `AWS:SourceOwner`, distinct from the dangerous unconditioned versions from Days 03/05/12/13
- [x] All 3 resources destroyed; `sns list-topics` confirmed empty independently
- [ ] `sqs list-queues`' output wasn't captured — same gap as Day 09, flagged rather than assumed

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Is This Now Enough Evidence to Call the Terraform Slowdown a Real Pattern?**
> Day 08's S3 bucket was slow; today's SQS queue was slow too. Is two data points enough to be confident?

<details>
<summary>My answer</summary>

Two independent cases, on two different resource types, across two different days, is meaningfully stronger evidence than one — it rules out "that one time was a fluke" as the simplest explanation. It's still not proof of an exact mechanism (I don't know precisely why Terraform's provider is slower here than the plain CLI for these specific resource types), but it's now solid enough to treat as an expected behavior of this setup rather than a mystery to explain away.

</details>

> **🥊 Challenge 2: Why Doesn't the SNS Default Policy's `Principal: "*"` Count as the Same Danger as Day 03/05's Examples?**
> All of these have `"Principal": "*"` literally in the JSON. What actually makes the difference?

<details>
<summary>My answer</summary>

The `Condition` block. Day 03's overly-permissive IAM policy and Day 05's public S3 bucket policy had `Principal: "*"` with **no condition at all** — genuinely anyone, unconditionally. This SNS default policy's `Principal: "*"` is paired with `Condition: StringEquals AWS:SourceOwner = "000000000000"`, which means AWS only honors this grant for principals belonging to the SAME account — effectively "any entity in my own account," not "literally anyone on the internet." The bare string is identical; the actual effective permission is completely different.

</details>

> **🥊 Challenge 3: Does This Mean cloudaudit.sh's Check 1/2 Logic Has a Real Flaw?**
> The script would likely flag this SNS policy as dangerous. Is that a bug worth fixing?

<details>
<summary>My answer</summary>

Yes, a real limitation worth noting for a future improvement — the current `grep`-based checks only look for the string `"Principal": "*"` without checking whether a mitigating `Condition` is also present. A more accurate check would need to also look for (and exempt) policies where a `Condition` block restricts the `Principal` to the same account. This is a good concrete next step for `cloudaudit.sh`, not a reason to distrust it entirely — most real misconfigurations (like Day 03/05/12/13's examples) genuinely have no condition at all.

</details>

> **🥊 Challenge 4: Why Verify the Pipeline's Behavior Again Today Instead of Just Trusting Day 09's Manual Test Proved It Works?**
> The pipeline pattern (SNS -> SQS, envelope and all) was already confirmed on Day 09. Why re-test it?

<details>
<summary>My answer</summary>

Because today's pipeline is a **different set of actual resources**, built through a different mechanism (Terraform vs manual CLI calls) — proving the pattern works once doesn't guarantee an IaC-built version of the same pattern behaves identically, especially given today's own finding that Terraform-created resources can behave differently (timing-wise) than CLI-created ones. Re-testing confirmed the IaC version produces the same real, working pipeline, not just a config that looks equivalent on paper.

</details>

---

## 🧩 Quick Brain Check

1. Why does having two independent instances of a slowdown matter more than one?
2. What specific JSON field turns a wildcard `Principal` from dangerous into safe?
3. Why would a simple `grep`-based audit check potentially misflag AWS's own default SNS topic policy?
4. Why re-verify a pattern on new infrastructure even after proving it once on different infrastructure?
5. Why is "the destroy plan" itself a useful place to discover a resource's configuration details you might not otherwise see?

---

## 🐛 Errors / Gotchas I Hit

- **SQS queue creation took 25 seconds through Terraform** — a second confirmed case of the Day 08 slowdown pattern, this time with a different resource type (SQS instead of S3).
- **SNS's auto-generated default topic policy has `Principal: "*"`**, which looks dangerous out of context but is actually safely scoped by a `Condition: AWS:SourceOwner` restriction — a nuance `cloudaudit.sh`'s current checks don't account for.
- **`sqs list-queues`' output wasn't captured** in the final destroy verification — same honest gap as Day 09, noted rather than assumed to match the empty topic list.
- Everything else — the `main.tf` config, `plan`, `apply`, independent message verification, and `destroy` — worked exactly as expected.

---

## 🔐 Security Relevance

Today's biggest security-relevant finding is the `Principal: "*"` nuance: a plain string match for "Principal: *" is a reasonable first-pass heuristic (as Day 03/05/12/13 demonstrated), but it isn't the whole picture — a `Condition` block can turn an apparently-wildcard grant into something properly scoped. A more mature audit tool needs to actually parse and evaluate conditions, not just pattern-match the `Principal` field in isolation, or it risks either missing real findings (if conditions are ignored differently) or raising false alarms on AWS's own safe defaults (as would likely happen here).

---

## 🧠 Today's Takeaway

Rebuilding Day 09's pipeline as Terraform code worked cleanly and produced an identical, verified result — but also delivered two genuinely valuable findings: a second confirmed instance of Terraform's resource-creation slowdown (now a real pattern, not a one-off), and a concrete example of a `Principal: "*"` policy that's actually safe because of its `Condition`, directly exposing a real limitation in `cloudaudit.sh`'s current detection logic. Both are exactly the kind of nuanced, evidence-based findings this whole project has been built to surface rather than gloss over.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 11**
