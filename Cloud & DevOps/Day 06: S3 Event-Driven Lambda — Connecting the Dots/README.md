# 🔔 Cloud/DevOps Day 06: S3 Event-Driven Lambda — Connecting the Dots

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_06-blue?style=for-the-badge" alt="Day 06"/>
  <img src="https://img.shields.io/badge/tool-LocalStack_Community_3.4-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-trigger_confirmed-success?style=for-the-badge" alt="Result"/>
</p>

> Day 05 found that LocalStack's S3 enforcement didn't match real AWS. Day 06 hit a different, more familiar limit — the `logs` service wasn't enabled — but instead of stopping there, a direct `docker logs localstack` check proved the real thing still happened: the trigger fired, automatically, with zero manual invoke.

---

## 🏆 Day 05 Recap — What S3 Misconfigurations Taught Me

- A public-read bucket policy was exploited successfully with zero credentials.
- Removing the policy was confirmed by the API, but the exploit still worked afterward — a real gap between LocalStack's bookkeeping and its actual enforcement.
- Lesson: never trust a tool's confirmation message as proof of the real state; re-test directly.

---

## 🎯 Mission Briefing

Today wired an S3 bucket to automatically invoke a Lambda function on upload — no `lambda invoke` needed. The official way to prove it ran (reading the function's own log output) hit a wall, so today's real skill was finding an alternative way to verify the trigger actually fired.

```
🔔 MISSION: Wire S3 to Automatically Trigger Lambda, Then Prove It Fired
──────────────────────────────────────────
[x] Day 03's role reused for a THIRD time (Day 04, and now Day 06)
[x] Day 05's bucket confirmed still present - data persists across sessions in this container
[x] trigger_handler.py written, function created
[x] add-permission + bucket notification configuration both applied and confirmed
[x] File uploaded; the standard log-read method failed (logs service not enabled)
[x] Switched to `docker logs localstack` directly - found clear proof the trigger fired automatically
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 06 — Trigger confirmed working, via an alternative verification method
```

---

## 💻 What I Actually Ran

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day06-s3-lambda`)*

### 🏗️ Step 0 — Confirm environment
```
$ pwd
/home/ruin/Desktop/kali/day06-s3-lambda
```
Health check (carried over from the Day 05 session) showed `s3`, `lambda`, `iam`, `sts` all `"running"` — everything today needs.

![Environment confirmed](Screenshots/01-trigger-setup.png)

### 🔍 Part A — The trigger-aware function
```
$ cat trigger_handler.py
import json

def lambda_handler(event, context):
    for record in event.get("Records", []):
        bucket = record["s3"]["bucket"]["name"]
        key = record["s3"]["object"]["key"]
        print(f"File uploaded: s3://{bucket}/{key}")
    return {"statusCode": 200, "body": "processed"}

$ zip trigger_function.zip trigger_handler.py
  adding: trigger_handler.py (deflated 33%)
```
Loops over `event["Records"]` rather than assuming exactly one — the correct, defensive way to read an S3-generated event.

![trigger_handler.py written and zipped](Screenshots/02-trigger-code.png)

### 🔍 Part B — Function created, reusing Day 03's role again
```
$ aws --endpoint-url=http://localhost:4566 lambda create-function \
  --function-name Day06TriggerFunction --runtime python3.12 \
  --handler trigger_handler.lambda_handler --zip-file fileb://trigger_function.zip \
  --role arn:aws:iam::000000000000:role/Day03LambdaExecutionRole
"State": "Pending", "StateReason": "The function is being created."

$ aws --endpoint-url=http://localhost:4566 s3 mb s3://day06-trigger-bucket
make_bucket: day06-trigger-bucket

$ aws --endpoint-url=http://localhost:4566 lambda list-functions
(confirms Day06TriggerFunction, Role: Day03LambdaExecutionRole)

$ aws --endpoint-url=http://localhost:4566 s3 ls
2026-11-27 16:31:34 day05-sensitive-bucket
2026-11-27 16:41:55 day06-trigger-bucket
```
**Day 03's role worked for a third function in a row** (Day 04, Day 06). And notably — **Day 05's bucket is still there**, confirming resources persist across sessions in this long-running container unless explicitly deleted.

![Function created with Day 03's role](Screenshots/03-trigger-function-bucket-1.png)
![Bucket created; Day 05's bucket confirmed still present](Screenshots/03-trigger-function-bucket-2.png)

### 🔍 Part C — Wiring the trigger: permission + notification config
```
$ FUNC_ARN=$(aws --endpoint-url=http://localhost:4566 lambda get-function \
  --function-name Day06TriggerFunction --query 'Configuration.FunctionArn' --output text)
$ echo "$FUNC_ARN"
arn:aws:lambda:us-east-1:000000000000:function:Day06TriggerFunction

$ aws --endpoint-url=http://localhost:4566 lambda add-permission \
  --function-name Day06TriggerFunction --statement-id s3invoke \
  --action lambda:InvokeFunction --principal s3.amazonaws.com \
  --source-arn arn:aws:s3:::day06-trigger-bucket

$ cat notification.json   # after sed substituting the real FUNC_ARN in
{
  "LambdaFunctionConfigurations": [
    {"LambdaFunctionArn": "arn:aws:lambda:us-east-1:000000000000:function:Day06TriggerFunction",
     "Events": ["s3:ObjectCreated:*"]}
  ]
}

$ aws --endpoint-url=http://localhost:4566 s3api put-bucket-notification-configuration \
  --bucket day06-trigger-bucket --notification-configuration file://notification.json

$ aws --endpoint-url=http://localhost:4566 s3api get-bucket-notification-configuration --bucket day06-trigger-bucket
"LambdaFunctionConfigurations": [{"Id": "7e40807c", "LambdaFunctionArn": "...Day06TriggerFunction", "Events": ["s3:ObjectCreated:*"]}]
```
Both pieces confirmed: S3 has explicit permission to invoke the function, and the bucket's notification configuration correctly points at it for `ObjectCreated` events.

![Permission granted and notification configuration confirmed](Screenshots/04-trigger-wired.png)

### 🔍 Part D — Upload, hit a logs wall, and verify a different way
```
$ echo "this upload should trigger the function" > trigger-test.txt
$ aws --endpoint-url=http://localhost:4566 s3 cp trigger-test.txt s3://day06-trigger-bucket/
upload: ./trigger-test.txt to s3://day06-trigger-bucket/trigger-test.txt

$ aws --endpoint-url=http://localhost:4566 s3 ls s3://day06-trigger-bucket/
2026-11-27 16:45:42         40 trigger-test.txt

$ aws --endpoint-url=http://localhost:4566 logs describe-log-groups | grep Day06TriggerFunction
aws: [ERROR]: Service 'logs' is not enabled. Please check your 'SERVICES' configuration variable.
```
The standard way to read the function's `print()` output — via the `logs` service — hit the same wall as Day 04 (`logs` not enabled in this container).

**Instead of stopping there, checking the container's own internal log told the real story:**
```
$ docker logs localstack --since 2m
... localstack.request.aws  : AWS s3.PutObject => 200
... localstack.request.http : POST .../invocations/8757d9bc-c527-4213-80cb-6189ecafd40e/logs => 202
... localstack.request.http : POST .../invocations/8757d9bc-c527-4213-80cb-6189ecafd40e/response => 202
... localstack.request.aws  : AWS s3.ListObjectsV2 => 200
... ERROR ... exception during call chain: Service 'logs' is not enabled...
... localstack.request.aws  : AWS logs.DescribeLogGroups => 501 (InternalFailure)
```
**This is the real proof**: right after `s3.PutObject` (the upload), LocalStack's own internal log shows two `invocations/.../logs` and `invocations/.../response` calls — the Lambda function was invoked **automatically**, with no `lambda invoke` ever run manually. The only thing that failed was reading the function's *own* print() output afterward via the disabled `logs` service — a separate, already-understood limitation, not a sign the trigger didn't work.

![logs CLI failed, but docker logs proves the trigger fired automatically](Screenshots/05-trigger-confirmed.png)

---

## 🧪 What I Actually Found

- [x] Day 03's IAM role reused successfully for a **third** Lambda function in a row
- [x] Day 05's bucket confirmed still present — resources persist across sessions in this container
- [x] `add-permission` and the bucket's notification configuration both applied and confirmed correctly
- [x] `logs describe-log-groups` failed exactly as Day 04 predicted (`logs` service not enabled)
- [x] **`docker logs localstack` independently confirmed the trigger fired**: `s3.PutObject` immediately followed by two Lambda invocation calls, with zero manual `lambda invoke`
- [ ] The function's own `print()` output (the actual bucket/key it processed) was never directly read — inferred from the invocation calls, not seen in text form

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Does `docker logs` Prove the SAME Thing `awslocal logs` Would Have?**
> The CLI's log-reading failed; the container's own log showed invocation calls instead. Is that equally good proof?

<details>
<summary>My answer</summary>

Not quite the same, but close enough to be convincing: `docker logs` proves the invocation **happened** (two real calls to the function's `/invocations/.../logs` and `/invocations/.../response` endpoints, right after the upload) — but it doesn't show the function's actual `print()` output text, which `awslocal logs` would have. So the trigger's *existence* is proven; the *exact content it processed* (which bucket/key) is inferred from the wiring (Part C), not directly observed in this session's evidence.

</details>

> **🥊 Challenge 2: Why Did S3's Call and the Invocation Calls Appear Right Next to Each Other in the Log?**
> `s3.PutObject` and the invocation calls are adjacent lines. What does that timing tell you?

<details>
<summary>My answer</summary>

It shows the trigger is near-instant and directly chained: S3 processed the upload, then immediately (same few milliseconds, same log stream) triggered the Lambda invocation — exactly the automatic behavior the whole lab was trying to set up. If the invocation calls had appeared much later, or not matched up with a specific upload, that timing correlation wouldn't be nearly as convincing.

</details>

> **🥊 Challenge 3: Why Did Reusing Day 03's Role Work a Third Time Without Any Extra Setup?**
> No new IAM work was done today. Why did the same role just work again?

<details>
<summary>My answer</summary>

Because the role's trust policy only restricts WHO can assume it (`lambda.amazonaws.com`) — it says nothing about how many functions can use it. Any Lambda function can reference the same execution role, the same way multiple EC2 instances could share one instance profile on real AWS. One correctly-scoped role can serve many functions, which is exactly the reusability IAM roles are designed for.

</details>

> **🥊 Challenge 4: Why Does Day 05's Bucket Still Existing Matter for How I Think About This Environment?**
> The bucket from two days ago is still there. Why note that specifically?

<details>
<summary>My answer</summary>

Because it means this LocalStack container isn't reset between sessions — anything not explicitly deleted persists, exactly like a real long-running environment would. That's useful (no need to rebuild everything each day) but also something to be careful about: Day 05's "sensitive" file and its (no longer effective, per Day 05's finding) policy history are technically still sitting there unless cleaned up.

</details>

---

## 🧩 Quick Brain Check

1. What's the difference between proving a Lambda invocation happened and reading what the function actually printed?
2. Why does the timing/adjacency of log lines matter for trusting a cause-and-effect claim?
3. Why can one IAM role be safely reused across multiple Lambda functions?
4. What does it mean that LocalStack's container state persists across days unless explicitly cleaned up?
5. Why is "the standard verification method failed" different from "the thing I was verifying didn't happen"?

---

## 🐛 Errors / Gotchas I Hit

- **`logs describe-log-groups` failed** with the same "Service 'logs' is not enabled" error as Day 04 — a known, expected limitation now, not a new mistake.
- **Worked around it with `docker logs localstack` directly**, finding clear invocation evidence instead of giving up at the CLI wall — a good example of verifying a claim through a different channel when the "official" one is blocked.
- Everything else — role reuse, function creation, permission grant, notification wiring, upload — worked cleanly on the first attempt.

---

## 🔐 Security Relevance

Event-driven triggers like this are common in real AWS architectures (auto-scanning uploads, auto-resizing images, auto-processing data) — and today's `add-permission` step is itself a security-relevant piece: it's the exact mechanism that decides which external services are allowed to invoke a given Lambda function. An overly broad `--source-arn` (e.g. `*` instead of a specific bucket ARN) would let *any* S3 bucket in the account trigger this function — the same "too broad" red flag pattern from Day 03's IAM policies, just showing up in a different part of the permission model.

---

## 🧠 Today's Takeaway

The trigger worked exactly as designed — S3 upload to automatic Lambda invocation, zero manual `invoke` calls — and today's real skill wasn't the wiring itself (which went smoothly) but recognizing that a failed verification method doesn't mean a failed result. When `awslocal logs` hit the same known wall as Day 04, switching to `docker logs localstack` directly found the real proof sitting right there in the container's own request log. That's a genuinely useful debugging instinct to carry forward: when the "intended" way to check something is blocked, there's often another angle available.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 07**
