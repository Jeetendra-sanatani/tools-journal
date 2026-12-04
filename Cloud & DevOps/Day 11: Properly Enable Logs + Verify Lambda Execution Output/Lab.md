# 🧪 Lab Sheet — Cloud/DevOps Day 11: Properly Enable Logs + Verify Lambda Execution Output

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🔁 **Closing a loop from Day 04 and Day 06:** both days hit the same wall — `Service 'logs' is not enabled` — and worked around it instead of fixing it (Day 06 used `docker logs localstack` directly as proof the trigger fired, which was good enough at the time, but never showed the function's actual `print()` output). Today fixes it properly: restart the container with `logs` included, and finally read a function's real execution output.

---

## Step 0: Restart LocalStack with every service used so far, INCLUDING logs

```bash
docker rm -f localstack
docker run -d --name localstack \
  -p 4566:4566 -p 4510-4559:4510-4559 \
  -e SERVICES=s3,iam,dynamodb,lambda,sns,sqs,logs \
  localstack/localstack:3.4
sleep 10
curl http://localhost:4566/_localstack/health
mkdir -p ~/Desktop/kali/day11-cloudwatch-logs && cd ~/Desktop/kali/day11-cloudwatch-logs
```
📸 Screenshot: `01-logs-enabled.png`

**Note down:**
- Does the health check now show `"logs": "available"` (or `"running"`)?
- A full container restart wipes LocalStack's in-memory state. What from Days 01-10 do you expect to be GONE now (buckets, functions, roles, topics) that you'll need to recreate if you want it back?

---

## Part A: rebuild the minimum needed — Day 03's role, a fresh function

```bash
cat > trust-policy.json << 'POLICYEOF'
{
  "Version": "2012-10-17",
  "Statement": [
    {"Effect": "Allow", "Principal": {"Service": "lambda.amazonaws.com"}, "Action": "sts:AssumeRole"}
  ]
}
POLICYEOF
awslocal iam create-role --role-name Day11ExecutionRole --assume-role-policy-document file://trust-policy.json

cat > handler.py << 'PYEOF'
def lambda_handler(event, context):
    name = event.get("name", "world")
    print(f"LOG TEST: received name = {name}")
    return {"statusCode": 200, "body": f"Hello, {name}!"}
PYEOF
zip function.zip handler.py

awslocal lambda create-function \
  --function-name Day11LogTestFunction --runtime python3.12 \
  --handler handler.lambda_handler --zip-file fileb://function.zip \
  --role arn:aws:iam::000000000000:role/Day11ExecutionRole
```
📸 Screenshot: `02-rebuild-role-function.png`

**Note down:**
- Did you need to recreate the role from scratch, confirming your prediction from Step 0?

---

## Part B: invoke it, then actually read the log output via CloudWatch Logs

```bash
awslocal lambda invoke \
  --function-name Day11LogTestFunction \
  --payload '{"name": "Day 11"}' \
  --cli-binary-format raw-in-base64-out \
  response.json
cat response.json

sleep 2
awslocal logs describe-log-groups
```
📸 Screenshot: `03-log-group-exists.png`

**Note down:**
- Did `describe-log-groups` succeed this time (no "Service 'logs' is not enabled" error)? What log group name was created automatically?

---

## Part C: find the actual log stream, and read the print() line

```bash
LOG_GROUP="/aws/lambda/Day11LogTestFunction"
awslocal logs describe-log-streams --log-group-name "$LOG_GROUP"

STREAM_NAME=$(awslocal logs describe-log-streams --log-group-name "$LOG_GROUP" \
  --query 'logStreams[0].logStreamName' --output text)
echo "$STREAM_NAME"

awslocal logs get-log-events --log-group-name "$LOG_GROUP" --log-stream-name "$STREAM_NAME"
```
📸 Screenshot: `04-log-events-read.png`

**Note down:**
- Did you finally see your own `print("LOG TEST: received name = Day 11")` line in the actual log output?
- Compare this to Day 06's workaround (`docker logs localstack` showing only that an invocation happened). What extra information does reading the real CloudWatch log give you that the container-log workaround couldn't?

---

## Part D: retroactively verify Day 06's trigger the proper way

```bash
# rebuild Day 06's bucket + trigger function + wiring (same commands as Day 06, with the new role)
awslocal s3 mb s3://day11-retest-bucket
# ... recreate the trigger function and notification wiring using Day06's trigger_handler.py pattern,
#     this time with logs enabled from the start

echo "retesting with real logs this time" > retest.txt
awslocal s3 cp retest.txt s3://day11-retest-bucket/
sleep 3
awslocal logs describe-log-groups | grep -i trigger
```
📸 Screenshot: `05-day06-retest-with-logs.png`

**Note down:**
- This time, could you read the trigger function's actual `print()` output showing which bucket/key it processed — the exact piece of evidence Day 06 was missing?
- In one sentence: why was it worth coming back to fix this properly instead of leaving Day 06's workaround as the final answer?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
