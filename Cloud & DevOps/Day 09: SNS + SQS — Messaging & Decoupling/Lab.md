# 🧪 Lab Sheet — Cloud/DevOps Day 09: SNS + SQS — Messaging & Decoupling

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 📬 **A new pattern, not just a new service:** everything so far has been direct (upload a file, invoke a function). Today introduces decoupling — one service publishes a message without knowing or caring who's listening, and one or more queues receive it independently. This is the backbone of most real-world distributed AWS architectures.
> 📝 **Carried over from Day 05:** verify everything independently, don't trust a single confirmation. Today especially — confirm a message was actually delivered by reading it back, not just by a "success" response from publish.

---

## Step 0: Confirm LocalStack is healthy, add SNS/SQS if needed

```bash
curl http://localhost:4566/_localstack/health | grep -E '"sns"|"sqs"'
mkdir -p ~/Desktop/kali/day09-sns-sqs && cd ~/Desktop/kali/day09-sns-sqs
```
If `sns`/`sqs` aren't `running`/`available`, restart the container with them added (keep every service used in earlier days too):
```bash
docker rm -f localstack
docker run -d --name localstack \
  -p 4566:4566 -p 4510-4559:4510-4559 \
  -e SERVICES=s3,iam,dynamodb,lambda,sns,sqs \
  localstack/localstack:3.4
sleep 10
curl http://localhost:4566/_localstack/health | grep -E '"sns"|"sqs"'
```
📸 Screenshot: `01-sns-sqs-setup.png`

**Note down:**
- Did restarting the container wipe out resources from earlier days (buckets, functions, roles)? Check with `awslocal s3 ls` / `awslocal lambda list-functions` / `awslocal iam list-roles`.

---

## Part A: create an SNS topic and an SQS queue

```bash
TOPIC_ARN=$(awslocal sns create-topic --name day09-topic --query 'TopicArn' --output text)
echo "$TOPIC_ARN"

QUEUE_URL=$(awslocal sqs create-queue --queue-name day09-queue --query 'QueueUrl' --output text)
echo "$QUEUE_URL"

QUEUE_ARN=$(awslocal sqs get-queue-attributes --queue-url "$QUEUE_URL" \
  --attribute-names QueueArn --query 'Attributes.QueueArn' --output text)
echo "$QUEUE_ARN"
```
📸 Screenshot: `02-topic-queue-created.png`

**Note down:**
- What's the actual difference between an SNS topic and an SQS queue — which one is "publish to many," and which one is "a durable inbox"?

---

## Part B: subscribe the queue to the topic (the actual decoupling)

```bash
awslocal sns subscribe \
  --topic-arn "$TOPIC_ARN" \
  --protocol sqs \
  --notification-endpoint "$QUEUE_ARN"

awslocal sns list-subscriptions-by-topic --topic-arn "$TOPIC_ARN"
```
📸 Screenshot: `03-subscription-created.png`

**Note down:**
- At this point, has any message actually been sent? What has `subscribe` actually set up versus what still needs to happen?

---

## Part C: publish a message, then read it from the queue

```bash
awslocal sns publish \
  --topic-arn "$TOPIC_ARN" \
  --message '{"event": "day09_test", "detail": "hello from SNS"}'

sleep 2
awslocal sqs receive-message --queue-url "$QUEUE_URL" --max-number-of-messages 1
```
📸 Screenshot: `04-message-received.png`

**Note down:**
- Did the message you published to SNS actually show up in the SQS queue? Is the JSON you see in `receive-message` identical to what you published, or is it wrapped in something extra (check for an "SNS envelope" around your message)?
- `publish` returning success — does that alone prove the message was delivered? Why does actually reading it back from the queue matter more (same lesson as Day 05)?

---

## Part D: clean up, confirm the queue is empty after deleting the message

```bash
RECEIPT=$(awslocal sqs receive-message --queue-url "$QUEUE_URL" --max-number-of-messages 1 \
  --query 'Messages[0].ReceiptHandle' --output text)
awslocal sqs delete-message --queue-url "$QUEUE_URL" --receipt-handle "$RECEIPT"

awslocal sqs receive-message --queue-url "$QUEUE_URL" --max-number-of-messages 1

awslocal sns delete-topic --topic-arn "$TOPIC_ARN"
awslocal sqs delete-queue --queue-url "$QUEUE_URL"
```
📸 Screenshot: `05-cleanup-confirmed.png`

**Note down:**
- After deleting the message, what did the next `receive-message` call return (empty, or an error)?
- Why does a message need to be explicitly deleted after reading it, rather than disappearing automatically once `receive-message` returns it? (Hint: what would happen if your consumer crashed right after receiving it but before finishing processing?)

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
