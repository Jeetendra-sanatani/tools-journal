# 📜 Cloud/DevOps Day 11: Properly Enabling Logs + Verifying Lambda Execution Output

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_11-blue?style=for-the-badge" alt="Day 11"/>
  <img src="https://img.shields.io/badge/tool-CloudWatch_Logs_(LocalStack)-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-gap_closed-success?style=for-the-badge" alt="Result"/>
</p>

> Day 04 and Day 06 both hit the same wall: `Service 'logs' is not enabled`. Today that wall is finally gone — and for the first time in this whole project, a Lambda function's own `print()` output was read directly from CloudWatch Logs.

---

## 🏆 Day 10 Recap — What Terraform for SNS/SQS Taught Me

- A second confirmed case of Terraform-created resources (an SQS queue, 25s) being slower than the plain CLI equivalent (instant) — the same pattern Day 08 found with an S3 bucket.
- SNS's own default topic policy has `Principal: "*"`, but it's safely scoped by a `Condition: AWS:SourceOwner` — a real nuance `cloudaudit.sh`'s current checks don't account for.

---

## 🎯 Mission Briefing

Today's goal was simple to state and had been blocked twice before: get CloudWatch Logs actually working, and read a function's real `print()` output instead of inferring that an invocation happened. **This time, `logs` showed as `"available"` in the health check with no explicit container restart performed in this session** — worth flagging as its own small mystery.

```
📜 MISSION: Finally Read a Lambda Function's Real Log Output
──────────────────────────────────────────
[x] Health check: logs now shows "available" - no restart command visible this session
[x] Day03/04-style role and function rebuilt from scratch (Day11ExecutionRole, Day11LogTestFunction)
[x] Function invoked successfully: {"statusCode": 200, "body": "Hello, Day 11!"}
[x] describe-log-groups SUCCEEDED this time - no "Service not enabled" error
[x] describe-log-streams + get-log-events SUCCEEDED - the actual print() line read directly
[~] Part D (retesting Day 06's S3->Lambda trigger with real logs) was started (bucket + handler +
    zip correctly prepared) but the full retest wasn't completed in this session's evidence
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 11 — Core goal achieved: real log output read for the first time;
         the Day 06 retrospective retest remains unfinished
```

---

## 💻 What I Actually Ran

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day11-cloudwatch-logs`)*

### 🏗️ Step 0 — `logs` already available, no restart performed
```
$ docker inspect localstack --format '{{range .Mounts}}{{.Name}} -> {{.Destination}}{{println}}{{end}}'
a0694c67aa7ca2fe4ec08420d3412ec57a3033c683e1d7acb26805deea5c7c61 -> /var/lib/localstack
 -> /var/run/docker.sock

$ curl http://localhost:4566/_localstack/health
{"services": {"logs": "available", "lambda": "available", "iam": "available", "s3": "available",
  "sns": "running", "sqs": "running", "dynamodb": "available", ...}, "edition": "community"}
```
**No `docker rm`/`docker run` restart command appears in this session's history** — `logs` simply showed `"available"` already. Given Days 04/09/10's repeated lazy-loading findings (Lambda, then SNS/SQS all worked despite "disabled" health checks), this could be the same pattern extending to `logs` — or a restart happened in an untracked earlier moment. Both are plausible; today's evidence doesn't settle it definitively.

![logs available, no restart command visible](Screenshots/01-logs-enabled.png)

### 🔍 Part A — Role and function rebuilt
```
$ cat trust-policy.json
{"Version": "2012-10-17", "Statement": [{"Effect": "Allow",
  "Principal": {"Service": "lambda.amazonaws.com"}, "Action": "sts:AssumeRole"}]}

$ aws --endpoint-url=http://localhost:4566 iam create-role \
  --role-name Day11ExecutionRole --assume-role-policy-document file://trust-policy.json
"Arn": "arn:aws:iam::000000000000:role/Day11ExecutionRole"

$ cat handler.py
def lambda_handler(event, context):
    name = event.get("name", "world")
    print(f"LOG TEST: received name = {name}")
    return {"statusCode": 200, "body": f"Hello, {name}!"}
```
Role and function code rebuilt exactly following the Day 03/04 pattern.

![Trust policy, role, and handler.py rebuilt](Screenshots/02-rebuild-role-function-1.png)

```
$ aws --endpoint-url=http://localhost:4566 lambda create-function \
  --function-name Day11LogTestFunction --runtime python3.12 \
  --handler handler.lambda_handler --zip-file fileb://function.zip \
  --role arn:aws:iam::000000000000:role/Day11ExecutionRole
"State": "Pending", "StateReason": "The function is being created."
```
Function created successfully with the new role.

![Function created with Day11ExecutionRole](Screenshots/02-rebuild-role-function-2.png)

### 🔍 Part B — Invoke, then `describe-log-groups` actually works
```
$ aws --endpoint-url=http://localhost:4566 lambda invoke \
  --function-name Day11LogTestFunction --payload '{"name": "Day 11"}' \
  --cli-binary-format raw-in-base64-out response.json
$ cat response.json
{"statusCode": 200, "body": "Hello, Day 11!"}

$ sleep 2
$ aws --endpoint-url=http://localhost:4566 logs describe-log-groups
{"logGroups": [{
  "logGroupName": "/aws/lambda/Day11LogTestFunction",
  "creationTime": 1796301123948, "storedBytes": 584, ...
}]}
```
**No "Service not enabled" error this time.** `describe-log-groups` worked cleanly and found the automatically-created log group for the new function.

![describe-log-groups succeeds, no error](Screenshots/03-log-group-exists.png)

### 🔍 Part C — The actual print() output, finally read
```
$ LOG_GROUP="/aws/lambda/Day11LogTestFunction"
$ aws --endpoint-url=http://localhost:4566 logs describe-log-streams --log-group-name "$LOG_GROUP"
(one log stream found, storedBytes: 584)

$ STREAM_NAME=$(aws --endpoint-url=http://localhost:4566 logs describe-log-streams \
  --log-group-name "$LOG_GROUP" --query 'logStreams[0].logStreamName' --output text)
$ echo "$STREAM_NAME"
2026/12/03/[$LATEST]2db43644b166b2ef60baa4d1371f9468

$ aws --endpoint-url=http://localhost:4566 logs get-log-events \
  --log-group-name "$LOG_GROUP" --log-stream-name "$STREAM_NAME"
{"events": [
  {"message": "START RequestId: 5d7bd7be-8ca1-46a7-87b1-cdf16daf9c84 Version: $LATEST"},
  {"message": "LOG TEST: received name = Day 11"},
  {"message": "END RequestId: 5d7bd7be-8ca1-46a7-87b1-cdf16daf9c84"},
  {"message": "REPORT RequestId: ...\tDuration: 1.72 ms\tBilled Duration: 2 ms\tMemory Size: 128 MB\tMax Memory Used: 128 MB\t"},
  {"message": "START RequestId: 0678e7a0-25cf-4cd7-8cf5-a667dc4a789f Version: $LATEST"},
  {"message": "LOG TEST: received name = Day 11"},
  {"message": "END RequestId: 0678e7a0-25cf-4cd7-8cf5-a667dc4a789f"},
  ...
]}
```
**This is the real proof, for the first time in this project**: the actual `print("LOG TEST: received name = Day 11")` line, read directly from CloudWatch Logs — not inferred from `docker logs` like Day 06's workaround. The log stream shows a full, standard Lambda execution lifecycle (`START` → the real log line → `END` → a `REPORT` with duration/memory stats), and **two separate invocation cycles** appear in the same stream, meaning the function was invoked more than once this session.

![The real print() output, finally read from CloudWatch Logs](Screenshots/04-log-events-read.png)

### 🔍 Part D — Retesting Day 06's trigger: started, not completed
```
$ aws --endpoint-url=http://localhost:4566 s3 mb s3://day11-retest-bucket
make_bucket: day11-retest-bucket

$ cat trigger_handler.py
def lambda_handler(event, context):
    for record in event.get("Records", []):
        bucket = record["s3"]["bucket"]["name"]
        key = record["s3"]["object"]["key"]
        print(f"File uploaded: s3://{bucket}/{key}")
    return {"statusCode": 200, "body": "processed"}
$ zip trigger_function.zip trigger_handler.py
  adding: trigger_handler.py (deflated 32%)
```
The bucket and the Day 06-style trigger handler were both prepared correctly — but **today's session evidence stops here**. The function creation, `add-permission`, notification wiring, the actual upload, and (most importantly) reading the trigger function's real log output were not captured this session.

![Part D setup started: bucket and trigger handler prepared](Screenshots/05-day06-retest-with-logs.png)

---

## 🧪 What I Actually Found

- [x] `logs` confirmed `"available"` — though no restart command appears in this session, leaving its cause (lazy-loading vs. an untracked earlier restart) genuinely open
- [x] `Day11ExecutionRole` and `Day11LogTestFunction` rebuilt cleanly, following the established Day 03/04 pattern
- [x] Invocation succeeded: `{"statusCode": 200, "body": "Hello, Day 11!"}`
- [x] **`describe-log-groups` worked with no error** — the exact operation that failed on Day 04 and Day 06
- [x] **The function's real `print()` output was read directly** via `get-log-events` — closing the gap both earlier days left open
- [x] The log stream shows a complete, standard Lambda execution record (`START`/`END`/`REPORT` with timing and memory stats) across two separate invocations
- [ ] **Part D's full retest of Day 06's S3→Lambda trigger wasn't completed** — only the bucket and handler code were prepared; the wiring, upload, and log read weren't captured

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Does It Matter Whether `logs` Became Available Through Lazy-Loading or an Untracked Restart?**
> Either way, logs worked today. Why dwell on which explanation is correct?

<details>
<summary>My answer</summary>

It matters for predicting future behavior: if it's lazy-loading (the same pattern confirmed with Lambda and SNS/SQS), then `logs` should reliably "just work" in future sessions too, without needing to remember to add it to `SERVICES`. If it was actually an untracked restart, that reliability doesn't necessarily hold — a fresh container without that specific restart might go back to failing. Not being able to tell the difference from today's evidence alone is itself worth noting honestly, rather than picking the more convenient explanation.

</details>

> **🥊 Challenge 2: Why Does Seeing a `REPORT` Line With Duration/Memory Stats Matter, Beyond Just Seeing the `print()` Line?**
> The `print()` output alone would have been enough to prove the function ran. Why is the full lifecycle significant?

<details>
<summary>My answer</summary>

Because it confirms CloudWatch Logs integration is genuinely complete, not just partially working — `START`/`END`/`REPORT` are standard AWS Lambda log markers that real production monitoring and cost/performance analysis depend on (duration and memory usage specifically feed into billing and right-sizing decisions on real AWS). Seeing the full, correctly-formatted record means this isn't a stripped-down approximation of logging, it's the real thing.

</details>

> **🥊 Challenge 3: Why Were There Two Invocation Cycles in the Same Log Stream?**
> Only one `lambda invoke` command is shown in today's evidence. Why does the log show two?

<details>
<summary>My answer</summary>

This isn't fully explained by today's captured commands alone — either the function was invoked a second time outside the screenshots shown, or something triggered a second execution automatically. Rather than guessing, this is worth flagging as an open detail: the log evidence shows more activity than the visible command history accounts for.

</details>

> **🥊 Challenge 4: Is It a Problem That Part D Wasn't Finished Today?**
> The core mission (reading real log output) succeeded. Does the incomplete Day 06 retest matter?

<details>
<summary>My answer</summary>

It's an honest open item, not a failure of today's work — the main goal (closing the Day 04/06 logging gap) was fully achieved and demonstrated. Part D was always the "bonus, closes an even older loop" piece; starting it correctly (right bucket, right handler code, matching Day 06's pattern exactly) and clearly flagging where it stopped is more useful than either skipping it entirely or overclaiming it finished when it didn't.

</details>

---

## 🧩 Quick Brain Check

1. Why is reading a function's real `print()` output stronger evidence than `docker logs` showing an invocation happened?
2. What do `START`, `END`, and `REPORT` lines in a Lambda log stream each represent?
3. Why does it matter whether `logs` became available through lazy-loading versus a restart, for predicting future sessions?
4. Why note an unexplained detail (two invocation cycles) honestly instead of only reporting what's fully understood?
5. Why is a correctly-started but unfinished task (Part D) worth documenting clearly rather than either omitting it or claiming completion?

---

## 🐛 Errors / Gotchas I Hit

- **No restart command was performed this session**, yet `logs` showed `"available"` — left as an open question (lazy-loading vs. an untracked earlier restart) rather than assumed either way.
- **Two invocation cycles appeared in one log stream**, though only one `invoke` command is shown in today's captured history — noted as unexplained rather than guessed at.
- **Part D (retesting Day 06's trigger) was started but not finished** — the bucket and trigger handler were correctly prepared, matching Day 06's exact code, but the function creation, wiring, and final log read weren't captured this session.
- Everything else — role/function rebuild, invocation, and reading real log output — worked cleanly on the first attempt.

---

## 🔐 Security Relevance

Working CloudWatch Logs access is a real operational security requirement, not just a convenience: without it, a Lambda function's actual behavior (what inputs it received, what it printed, whether it errored) is invisible after the fact — exactly the kind of blind spot that makes incident investigation and anomaly detection much harder on a real AWS account. Today's fix closes that blind spot for this environment, the same way enabling and correctly routing real CloudTrail/CloudWatch logging is a baseline expectation in any real security review of serverless infrastructure.

---

## 🧠 Today's Takeaway

The core mission succeeded cleanly: `logs` worked without error, and a Lambda function's actual `print()` output was read directly from CloudWatch Logs for the first time in this entire project — closing a gap that both Day 04 and Day 06 had to work around instead of solve. Two loose threads remain, both honestly flagged rather than glossed over: whether `logs` becoming available was lazy-loading or an untracked restart, and Part D's unfinished retest of Day 06's trigger. Both are good, concrete starting points for a future session, not reasons to doubt today's real, demonstrated success.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 12**
