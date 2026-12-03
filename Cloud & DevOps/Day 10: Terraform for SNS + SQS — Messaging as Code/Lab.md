# 🧪 Lab Sheet — Cloud/DevOps Day 10: Terraform for SNS + SQS — Messaging as Code

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🔗 **Direct continuation of Days 08 and 09:** Day 08 used Terraform for S3 + IAM; Day 09 built an SNS topic → SQS queue pipeline by hand with the AWS CLI. Today rebuilds that exact pipeline as Terraform code — same end result, described declaratively instead of as a sequence of commands.
> 📝 **Carried over from Day 05/09:** don't trust `terraform apply`'s own success message alone — verify the actual pipeline works by publishing a real message and reading it back with `awslocal`, independent of Terraform.

---

## Step 0: Confirm environment, start a fresh Terraform working directory

```bash
curl http://localhost:4566/_localstack/health | grep -E '"sns"|"sqs"'
mkdir -p ~/Desktop/kali/day10-terraform-sns-sqs && cd ~/Desktop/kali/day10-terraform-sns-sqs
```
📸 Screenshot: `01-day10-setup.png`

**Note down:**
- Are `sns` and `sqs` still available from Day 09's container?

---

## Part A: write the Terraform config for the topic, queue, and subscription

```bash
cat > main.tf << 'TFEOF'
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region                      = "us-east-1"
  access_key                  = "test"
  secret_key                  = "test"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true

  endpoints {
    sns = "http://localhost:4566"
    sqs = "http://localhost:4566"
  }
}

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

output "topic_arn" {
  value = aws_sns_topic.day10_topic.arn
}
output "queue_url" {
  value = aws_sqs_queue.day10_queue.id
}
TFEOF
cat main.tf
```
📸 Screenshot: `02-day10-config.png`

**Note down:**
- Compare this `main.tf` to Day 09's manual sequence: `create-topic` → `create-queue` → `get-queue-attributes` (for the ARN) → `subscribe`. How does Terraform's `aws_sns_topic_subscription` resource referencing `aws_sns_topic.day10_topic.arn` and `aws_sqs_queue.day10_queue.arn` directly avoid the manual ARN-lookup step Day 09 needed?

---

## Part B: init, plan, apply

```bash
terraform init
terraform plan
terraform apply -auto-approve
```
📸 Screenshot: `03-day10-apply.png`

**Note down:**
- How many resources did `apply` report creating? Does that match what you expected (topic + queue + subscription = 3)?
- What did the `topic_arn` and `queue_url` outputs show?

---

## Part C: verify independently — publish a message, read it back with `awslocal`

```bash
TOPIC_ARN=$(terraform output -raw topic_arn)
QUEUE_URL=$(terraform output -raw queue_url)

awslocal sns publish --topic-arn "$TOPIC_ARN" --message '{"event": "day10_terraform_test"}'
sleep 2
awslocal sqs receive-message --queue-url "$QUEUE_URL" --max-number-of-messages 1
```
📸 Screenshot: `04-day10-verify.png`

**Note down:**
- Did the message actually arrive in the queue, confirming the Terraform-built pipeline works exactly like Day 09's manually-built one?
- Why use `terraform output` to get the ARN/URL instead of hardcoding them or re-typing from the apply output?

---

## Part D: destroy, confirm everything is actually gone

```bash
terraform destroy -auto-approve

awslocal sns list-topics
awslocal sqs list-queues
```
📸 Screenshot: `05-day10-destroy.png`

**Note down:**
- After `destroy`, did the topic and queue actually disappear when checked independently with `awslocal` (not just trusting Terraform's own "Destroy complete" message)?
- In one sentence: what's the real advantage of today's approach (one `main.tf`, `apply`/`destroy`) over Day 09's approach (a sequence of individual CLI commands) when you need to tear down and rebuild the same pipeline repeatedly?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
