# ⚡ Cloud/DevOps Day 04: Lambda Functions — Serverless Basics

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_04-blue?style=for-the-badge" alt="Day 04"/>
  <img src="https://img.shields.io/badge/tool-LocalStack_Community_3.4-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-full_lifecycle_verified-success?style=for-the-badge" alt="Result"/>
</p>

> Day 03 built an IAM role and flagged that Lambda showed `"disabled"` in the health check. Today reused that exact role — and Lambda worked anyway, which turned into today's most interesting lesson.

---

## 🏆 Day 03 Recap — What IAM Policies & Roles Taught Me

- Built a least-privilege policy and an overly-permissive one side by side, both confirmed attached correctly.
- Created `Day03LambdaExecutionRole` with a trust policy scoped to `lambda.amazonaws.com` only — flagged that Lambda itself wasn't enabled yet.

---

## 🎯 Mission Briefing

Today closed that loop: confirmed Day 03's role still exists, wrote a real Lambda function, created it using that exact role, invoked it twice with different inputs, then cleaned up fully — all without ever explicitly re-enabling Lambda in LocalStack's config, because it turns out that wasn't actually necessary.

```
⚡ MISSION: Create, Invoke, and Clean Up a Lambda Function Using Day 03's Role
──────────────────────────────────────────
[x] Confirmed Day03LambdaExecutionRole still exists
[x] Lambda showed "disabled" in the health check, but worked anyway (lazy-loading)
[x] handler.py written, zipped, function created successfully with Day 03's role
[x] Invoked twice: once with a name, once with an empty payload - both responses correct
[x] logs service genuinely unavailable - a real, expected limitation hit and documented
[x] Function deleted, confirmed gone from list-functions
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 04 — Full create-invoke-delete lifecycle verified, one real LocalStack quirk found
```

---

## 💻 What I Actually Ran

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day04-lambda`)*

### 🏗️ Step 0 — Health check shows Lambda disabled; Day 03's role confirmed present
```
$ curl http://localhost:4566/_localstack/health
{"services": {... "iam": "running", "lambda": "disabled", "logs": "disabled", "s3": "available" ...}}

$ aws --endpoint-url=http://localhost:4566 iam list-roles | grep -A 3 Day03LambdaExecutionRole
"RoleName": "Day03LambdaExecutionRole",
"Arn": "arn:aws:iam::000000000000:role/Day03LambdaExecutionRole",
```
The health check explicitly shows **`"lambda": "disabled"`** — yet Day 03's role is still there, intact, ready to be reused.

![Lambda disabled in health check; Day 03's role confirmed](Screenshots/01-lambda-setup.png)

### 🔍 Part A — Writing and packaging the function
```
$ cat handler.py
def lambda_handler(event, context):
    name = event.get("name", "world")
    return {
        "statusCode": 200,
        "body": f"Hello, {name}! This ran inside a Lambda function."
    }

$ zip function.zip handler.py
  adding: handler.py (deflated 24%)
```
Simple, matches the plan exactly — reads a `name` from the event, defaults to `"world"` if missing.

![handler.py written and zipped](Screenshots/02-lambda-code.png)

### 🔍 Part B — Creating the function with Day 03's role — and the real surprise
```
$ aws --endpoint-url=http://localhost:4566 lambda create-function \
  --function-name Day04HelloFunction --runtime python3.12 \
  --handler handler.lambda_handler --zip-file fileb://function.zip \
  --role arn:aws:iam::000000000000:role/Day03LambdaExecutionRole
{
  "FunctionName": "Day04HelloFunction",
  "Role": "arn:aws:iam::000000000000:role/Day03LambdaExecutionRole",
  "State": "Pending",
  "StateReason": "The function is being created.",
  "RevisionId": "09b2729a-12ab-46de-8823-a3de7ce343b1"
}
```
**This succeeded immediately — despite the health check saying `lambda: "disabled"` moments earlier.** Day 03's role was accepted without any issue.

![Function created successfully, using Day 03's role, despite "disabled" health check](Screenshots/03-lambda-create-1.png)

```
$ aws --endpoint-url=http://localhost:4566 lambda list-functions
"RevisionId": "09b2729a-12ab-46de-8823-a3de7ce343b1"   (matches the create-function response)
```
A follow-up `list-functions` call confirmed the function exists, with the same RevisionId as the create response. A **later** `list-functions` call (after invoking the function) showed a **different** RevisionId (`1e02030d-...`) with everything else identical — the function's internal revision changed between the two checks, for reasons not fully clear from this session's evidence (possibly an internal refresh tied to Lambda's lazy-loading, not something explicitly triggered).

![list-functions shortly after creation](Screenshots/03-lambda-create-2.png)

### 🔍 Part C — Invoking with two different payloads
```
$ aws --endpoint-url=http://localhost:4566 lambda invoke \
  --function-name Day04HelloFunction --payload '{"name": "Cloud Day 4"}' \
  --cli-binary-format raw-in-base64-out response.json
$ cat response.json
{"statusCode": 200, "body": "Hello, Cloud Day 4! This ran inside a Lambda function."}

$ aws --endpoint-url=http://localhost:4566 lambda invoke \
  --function-name Day04HelloFunction --payload '{}' \
  --cli-binary-format raw-in-base64-out response2.json
$ cat response2.json
{"statusCode": 200, "body": "Hello, world! This ran inside a Lambda function."}
```
Both invocations behaved exactly as the code predicts: the first echoes back **"Cloud Day 4"** from the payload, and the second — sent an empty `{}` — correctly fell back to the **"world"** default from `event.get("name", "world")`.

![Both invocations, both responses correct](Screenshots/04-lambda-invoke-1.png)
![Full invoke output, matching handler.py's logic exactly](Screenshots/04-lambda-invoke-2.png)

### 🔍 Part D — Logs unavailable (a real, expected limit), then cleanup
```
$ aws --endpoint-url=http://localhost:4566 logs describe-log-groups | grep Day04HelloFunction
aws: [ERROR]: An error occurred (InternalFailure) when calling the DescribeLogGroups operation:
Service 'logs' is not enabled. Please check your 'SERVICES' configuration variable.

$ aws --endpoint-url=http://localhost:4566 lambda delete-function --function-name Day04HelloFunction
{"StatusCode": 204}

$ aws --endpoint-url=http://localhost:4566 lambda list-functions
{"Functions": []}
```
The `logs` service genuinely isn't enabled in this container (consistent with the health check) — a real, clearly-explained limitation, not a mistake. Deletion worked cleanly: `204` status, and the function is confirmed **gone** from `list-functions` afterward.

![Logs unavailable as expected; function deleted and confirmed gone](Screenshots/05-lambda-logs-cleanup.png)

---

## 🧪 What I Actually Found

- [x] Day 03's `Day03LambdaExecutionRole` reused successfully, exactly as planned
- [x] **Lambda worked despite showing `"disabled"` in the health check** — LocalStack appears to lazy-load some services on first real use rather than requiring them pre-declared
- [x] `handler.py` written and zipped correctly; function created with `State: Pending` initially
- [x] Both invocations returned exactly the expected output — named input echoed back, empty input fell back to the coded default
- [x] `logs` service confirmed genuinely unavailable — a real limitation, clearly distinguishable from a mistake because of the explicit `SERVICES` configuration error message
- [x] Function fully deleted and confirmed absent from `list-functions`
- [ ] The RevisionId change between two `list-functions` calls is noted but not fully explained this session

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Did Lambda Work If the Health Check Said "Disabled"?**
> The health check explicitly showed `lambda: "disabled"`, yet `create-function` succeeded immediately. How?

<details>
<summary>My answer</summary>

LocalStack Community supports lazy-loading some services: a service can show as "disabled" simply because it hasn't been used yet since the container started, and the first real API call against it triggers LocalStack to load and start it on the spot. The health check is a snapshot of what's currently running, not a hard permission gate — calling the service's API is often what actually turns it on.

</details>

> **🥊 Challenge 2: Why Treat the `logs` Error Differently From the Lambda Surprise?**
> Both `lambda` and `logs` showed "disabled" in the health check, but one worked anyway and one genuinely failed. Why?

<details>
<summary>My answer</summary>

Not every "disabled" service lazy-loads the same way — `logs` returned an explicit, clear error naming the `SERVICES` configuration variable as the fix, which is a hard stop, not a delayed start. The lesson isn't "disabled never matters" — it's that the actual behavior (lazy-load vs genuinely unavailable) has to be confirmed by trying the real command, not assumed from the health check alone either way.

</details>

> **🥊 Challenge 3: Why Does `event.get("name", "world")` Matter More Than It Looks?**
> The code could have just done `event["name"]`. Why use `.get()` with a default instead?

<details>
<summary>My answer</summary>

`event["name"]` would throw a `KeyError` and crash the function entirely if `name` isn't present — exactly what happened in the second invocation's empty `{}` payload. `.get("name", "world")` handles the missing-key case gracefully, which matters a lot in real serverless functions where the triggering event's exact shape can vary or be incomplete.

</details>

> **🥊 Challenge 4: Why Confirm Deletion With `list-functions` Instead of Trusting the `204`?**
> The delete call already returned a success status. Why check again?

<details>
<summary>My answer</summary>

A `204` confirms the request was *accepted*, not necessarily that the end state is exactly what's expected — checking `list-functions` afterward confirms the function is actually gone, not just that the API call didn't error. Same habit as Day 02's DynamoDB cleanup gap: verifying the end state directly is more trustworthy than inferring it from a status code alone.

</details>

---

## 🧩 Quick Brain Check

1. What does LocalStack's "lazy-loading" behavior mean for trusting a health check at face value?
2. Why did `logs` fail hard while `lambda` worked despite both showing "disabled"?
3. What would have happened on the second invoke if `handler.py` used `event["name"]` instead of `.get()`?
4. Why does confirming a deleted resource is actually gone matter more than trusting a success status code?
5. Why was reusing Day 03's role, rather than creating a new one, the right move today?

---

## 🐛 Errors / Gotchas I Hit

- **Lambda worked despite `"disabled"` in the health check** — not a bug, but a real LocalStack behavior (lazy service loading) worth remembering before assuming a health check result blocks anything.
- **`logs describe-log-groups` failed with an explicit "Service 'logs' is not enabled"** error — a genuine, expected limitation, clearly different in kind from the Lambda surprise above.
- **The function's RevisionId changed between two `list-functions` checks**, with no explicit `update-function-code` run — noted honestly as unexplained, not papered over with a guess.
- Cleanup worked cleanly: `204` on delete, confirmed empty `list-functions` afterward.

---

## 🔐 Security Relevance

Today's real lesson is about **not trusting a single signal (the health check) as the final word** — the same instinct from Day 06/07/09/10 of the Pentesting phase, now showing up in cloud tooling instead of security tools. A "disabled" status can mean genuinely unavailable (`logs`) or just "not started yet" (`lambda`), and the only way to know which is actually true is to try the real operation and read its specific result, not assume from a summary field.

---

## 🧠 Today's Takeaway

The full Lambda lifecycle — create, invoke twice with different inputs, delete, confirm gone — worked cleanly and exactly as predicted by the code. The real finding wasn't a mistake, it was a genuine LocalStack behavior: `lambda` showing "disabled" didn't actually block anything, while `logs` showing the same status genuinely did. That distinction, confirmed by testing rather than assumed, is this week's version of a lesson that's come up in almost every phase so far: check what a tool actually does, not just what its status summary claims.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 05**
