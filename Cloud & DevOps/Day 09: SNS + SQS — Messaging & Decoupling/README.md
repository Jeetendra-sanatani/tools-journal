# 📬 Cloud/DevOps Day 09: SNS + SQS — Messaging & Decoupling

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_09-blue?style=for-the-badge" alt="Day 09"/>
  <img src="https://img.shields.io/badge/tool-LocalStack_Community_3.4-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-full_pipeline_verified-success?style=for-the-badge" alt="Result"/>
</p>

> Day 08 found that Terraform's health check showed `sns`/`sqs` as disabled, and a bucket took unusually long to create. Day 09 hit the exact same "disabled" status at the start — then built and verified a complete SNS→SQS pipeline anyway, confirming Day 04's lazy-loading finding for a second service pair.

---

## 🏆 Day 08 Recap — What Terraform Taught Me

- This session's LocalStack health check showed `dynamodb`/`sns`/`sqs` as disabled, different from earlier days' service mix.
- An IAM user created instantly while an S3 bucket took several minutes — an unexplained but honestly-documented slowdown.

---

## 🎯 Mission Briefing

Today built the classic publish/subscribe pattern: an SNS topic, an SQS queue, a subscription linking them, then a real published message read back from the queue — end to end, with independent verification at every step, and a properly-handled SQS visibility timeout along the way.

```
📬 MISSION: Build and Verify a Complete SNS -> SQS Pipeline
──────────────────────────────────────────
[x] Health check showed sns/sqs "disabled" - exactly like Day 04's lambda finding
[x] Topic and queue created anyway, ARNs/URL captured correctly despite the "disabled" status
[x] Subscription created and confirmed via list-subscriptions-by-topic
[x] Message published and received - the SNS "envelope" wrapping clearly visible
[x] First receive left undeleted; a 30s wait respected the visibility timeout before retrying
[x] Message properly deleted on the second receive; topic + queue destroyed and confirmed gone
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 09 — Full pipeline built, verified, and cleaned up correctly
```

---

## 💻 What I Actually Ran

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day09-sns-sqs`)*

### 🏗️ Step 0 — Health check shows "disabled" again
```
$ curl http://localhost:4566/_localstack/health | grep -E '"sns"|"sqs"'
"sns": "disabled", "sqs": "disabled"
```
Same status Day 08 already flagged. Given Day 04's Lambda finding, this was treated as a signal to test directly rather than a hard stop.

![Health check: sns/sqs disabled](Screenshots/01-sns-sqs-setup.png)

### 🔍 Part A — Topic and queue created anyway
```
$ TOPIC_ARN=$(aws --endpoint-url=http://localhost:4566 sns create-topic --name day09-topic --query 'TopicArn' --output text)
$ echo "$TOPIC_ARN"
arn:aws:sns:us-east-1:000000000000:day09-topic

$ QUEUE_URL=$(aws --endpoint-url=http://localhost:4566 sqs create-queue --queue-name day09-queue --query 'QueueUrl' --output text)
$ echo "$QUEUE_URL"
http://sqs.us-east-1.localhost.localstack.cloud:4566/000000000000/day09-queue

$ QUEUE_ARN=$(aws --endpoint-url=http://localhost:4566 sqs get-queue-attributes --queue-url "$QUEUE_URL" --attribute-names QueueArn --query 'Attributes.QueueArn' --output text)
$ echo "$QUEUE_ARN"
arn:aws:sqs:us-east-1:000000000000:day09-queue
```
**Confirmed: both services worked perfectly despite the "disabled" health check** — the exact same lazy-loading behavior Day 04 found with Lambda, now holding true for a second pair of services.

![Topic and queue both created successfully](Screenshots/02-topic-queue-created.png)

### 🔍 Part B — Subscription wired up
```
$ aws --endpoint-url=http://localhost:4566 sns subscribe \
  --topic-arn "$TOPIC_ARN" --protocol sqs --notification-endpoint "$QUEUE_ARN"
{"SubscriptionArn": "arn:aws:sns:us-east-1:000000000000:day09-topic:082d1968-df60-49f6-8837-8422ce632b23"}

$ aws --endpoint-url=http://localhost:4566 sns list-subscriptions-by-topic --topic-arn "$TOPIC_ARN"
{"Subscriptions": [{"Protocol": "sqs", "Endpoint": "arn:...day09-queue", "TopicArn": "arn:...day09-topic", ...}]}
```
Subscription created and independently confirmed via a separate list call.

![Subscription created and confirmed](Screenshots/03-subscription-created.png)

### 🔍 Part C — Published, received, and the SNS envelope clearly visible
```
$ aws --endpoint-url=http://localhost:4566 sns publish \
  --topic-arn "$TOPIC_ARN" --message '{"event": "day09_test", "detail": "hello from SNS"}'
{"MessageId": "e86ae35a-44ad-4244-9d9b-ae1937f115b2"}

$ sleep 2
$ aws --endpoint-url=http://localhost:4566 sqs receive-message --queue-url "$QUEUE_URL" --max-number-of-messages 1
{"Messages": [{
  "Body": "{\"Type\": \"Notification\", \"MessageId\": \"e86ae35a-44ad-4244-9d9b-ae1937f115b2\",
   \"TopicArn\": \"arn:...day09-topic\",
   \"Message\": \"{\\\"event\\\": \\\"day09_test\\\", \\\"detail\\\": \\\"hello from SNS\\\"}\",
   \"Timestamp\": \"2026-12-02T13:18:06.366Z\", \"UnsubscribeURL\": \"...\",
   \"SignatureVersion\": \"1\", \"Signature\": \"...\", \"SigningCertURL\": \"...\"}"
}]}
```
The message genuinely arrived — and its `MessageId` matches the `publish` response exactly. **The `Body` is not the raw published JSON directly** — it's wrapped in a full **SNS notification envelope**: `Type`, the real `MessageId`, `TopicArn`, a `Timestamp`, an `UnsubscribeURL`, and a cryptographic `Signature`/`SigningCertURL`. The original published content (`{"event": "day09_test", ...}`) sits escaped inside the envelope's own `Message` field.

![Message published and received, full SNS envelope visible](Screenshots/04-message-received.png)

### 🔍 Part D — Respecting the visibility timeout, then a proper delete and full cleanup
```
$ sleep 30
$ RECEIPT=$(aws --endpoint-url=http://localhost:4566 sqs receive-message \
  --queue-url "$QUEUE_URL" --max-number-of-messages 1 --query 'Messages[0].ReceiptHandle' --output text)
$ echo "$RECEIPT"
ZmU0NDUzMzEtNzc5MC00OTYtLWEtZTg4YzTdmIGFybjphd3M6c3FzOnVzLWVhc3QtMTowMDAwMDAwMDAwMDA6ZGF5MDl0cXVldWUyWVWmYWVjc4YTMtZjhiYS1OMDY5LWISO0MDY5LWI...

$ if [ "$RECEIPT" != "None" ] && [ -n "$RECEIPT" ]; then
    aws --endpoint-url=http://localhost:4566 sqs delete-message --queue-url "$QUEUE_URL" --receipt-handle "$RECEIPT"
  else
    echo "No visible message found."
  fi

$ aws --endpoint-url=http://localhost:4566 sqs receive-message --queue-url "$QUEUE_URL" --max-number-of-messages 1
(no messages returned)

$ aws --endpoint-url=http://localhost:4566 sns delete-topic --topic-arn "$TOPIC_ARN"
$ aws --endpoint-url=http://localhost:4566 sqs delete-queue --queue-url "$QUEUE_URL"

$ aws --endpoint-url=http://localhost:4566 sns list-topics
{"Topics": []}
```
**A deliberate 30-second wait before the final receive/delete cycle** — since Part C's `receive-message` never deleted the message, it would have stayed invisible for SQS's default visibility timeout window before potentially reappearing. Waiting it out before trying again, rather than assuming the message was gone, is exactly the right instinct. The receipt was captured, the message properly deleted this time, and a follow-up `receive-message` returned empty — confirming it. Topic and queue were then deleted, and `sns list-topics` independently confirmed the topic is gone (`{"Topics": []}`).

![30s wait for the visibility timeout, proper delete, full cleanup confirmed](Screenshots/05-cleanup-confirmed.png)

---

## 🧪 What I Actually Found

- [x] `sns`/`sqs` showed `"disabled"` in the health check, but **both worked correctly anyway** — Day 04's lazy-loading finding confirmed again, for a second service pair
- [x] Topic and queue created, ARNs captured correctly via `--query`
- [x] Subscription created and independently confirmed
- [x] A real published message arrived in the queue, **wrapped in a full SNS notification envelope** (not the raw content directly) — `MessageId` verified matching between `publish` and `receive-message`
- [x] The first `receive-message` left the message un-deleted; a 30-second wait correctly respected SQS's visibility timeout before the final delete attempt
- [x] Message deleted, confirmed via an empty follow-up `receive-message`
- [x] Topic and queue both deleted; `sns list-topics` independently confirmed empty
- [ ] `sqs list-queues`' own output wasn't captured in this session's final screenshot — the command was run, but its result isn't visible in the evidence

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Does `receive-message`'s `Body` Contain Another Layer of JSON Instead of the Raw Message?**
> The actual published content (`{"event": "day09_test", ...}`) is escaped and nested inside a larger JSON object. Why?

<details>
<summary>My answer</summary>

Because SNS wraps every message it delivers to a subscriber in its own "notification envelope" — metadata about the notification itself (which topic it came from, when, a signature for verifying authenticity, an unsubscribe link) alongside the original content. A consumer reading from the queue needs to parse this outer envelope first, then parse the `Message` field inside it to get back the actual payload that was published.

</details>

> **🥊 Challenge 2: Why Wait 30 Seconds Before the Final `receive-message`/`delete-message` Attempt?**
> The earlier `receive-message` in Part C already pulled the message out, just without deleting it. Why not immediately try to delete it right after?

<details>
<summary>My answer</summary>

Because a received-but-undeleted SQS message becomes temporarily **invisible** for a visibility timeout window, not permanently removed — if a new `receive-message` call happens too soon, it might get nothing (since the message is still "checked out," even if that checkout was never followed by a real delete). Waiting past the visibility timeout window guarantees the message becomes visible again, so a fresh `receive-message` can reliably find it and this time actually delete it.

</details>

> **🥊 Challenge 3: Why Does This Count as the Third Confirmation of LocalStack's Lazy-Loading Behavior?**
> Day 04 found this with Lambda. Is finding it again with SNS/SQS actually new information?

<details>
<summary>My answer</summary>

It upgrades the finding from "something I noticed once" to "a consistent, repeatable pattern across unrelated services" — which is a much stronger basis for trusting it going forward. One occurrence could have been a fluke; two (now Lambda and SNS/SQS) across different days and different services is strong enough to treat as a reliable fact about this LocalStack setup, not just a one-off surprise.

</details>

> **🥊 Challenge 4: Why Note That `sqs list-queues`' Output Is Missing, Rather Than Just Assuming It Was Empty Too?**
> `sns list-topics` confirmed empty. Isn't it safe to assume the queue list would match?

<details>
<summary>My answer</summary>

Not safely — assuming an unseen result matches a seen one is exactly the kind of shortcut that's bitten this whole project before (Day 05's "the fix should have worked" assumption, for instance). The honest thing to do is flag that specific piece of evidence as missing rather than quietly filling in the "obvious" answer, even when it's very likely correct.

</details>

---

## 🧩 Quick Brain Check

1. What's actually inside an SNS notification envelope, beyond the original published message?
2. Why can a message be "received" without being "deleted," and why does that distinction matter?
3. What would happen if `delete-message` were called with an expired or already-used `ReceiptHandle`?
4. Why does one repeated finding across different services (Lambda, then SNS/SQS) carry more weight than a single observation?
5. Why report a missing piece of evidence honestly instead of assuming the "likely" result?

---

## 🐛 Errors / Gotchas I Hit

- **`sns`/`sqs` showed "disabled"** in the health check at the start — not a real blocker, consistent with Day 04's lazy-loading finding, now confirmed for a second time with a different service pair.
- **`sqs create-queue` was run twice in a row** (visible in the terminal history) — a harmless duplicate command, same result both times, no actual issue.
- **The first `receive-message` left the message undeleted** — correctly handled by waiting out the visibility timeout (30s) before the real delete, rather than assuming it had vanished or retrying too soon.
- **`sqs list-queues`' output wasn't captured** in the final screenshot — flagged honestly as missing evidence rather than assumed to match `list-topics`' empty result.

---

## 🔐 Security Relevance

The SNS envelope's `Signature`/`SigningCertURL` fields are a real security feature worth recognizing: they let a genuine consumer cryptographically verify a notification actually came from AWS SNS and wasn't forged or tampered with in transit — the same principle behind verifying any signed message. Today's visibility-timeout handling also reflects a real operational concern: in a production queue, failing to properly delete a processed message (or deleting the wrong one with a stale receipt handle) can lead to duplicate processing or lost messages, which is why "receive, process, then explicitly delete" is the correct pattern, not an optional nicety.

---

## 🧠 Today's Takeaway

The full SNS→SQS pipeline worked end to end, verified at every step rather than assumed: topic and queue created despite a misleading "disabled" status, subscription confirmed independently, a real message delivered and its SNS envelope correctly interpreted, and a textbook-correct visibility-timeout wait before the final, confirmed delete. The lazy-loading behavior first spotted on Day 04 is now a confirmed, repeatable pattern rather than a one-off surprise — and the one honestly-missing piece of evidence (the queue list's output) was flagged rather than quietly assumed.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 10**
