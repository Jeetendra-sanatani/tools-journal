# 🧪 Lab Sheet — Cloud/DevOps Day 14: Two-Week Capstone — Terraform-Powered Serverless Pipeline

No new concept today — this ties together everything from Days 01-13 into one cohesive build, entirely as Terraform code, then validates it with your own audit script. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🏗️ **The pipeline:** upload a file to S3 → it triggers Lambda → Lambda publishes to SNS → SNS fans out to an SQS queue. Every piece of this has been built manually in an earlier day (S3: Day 01/05/06, Lambda: Day 04/06/11, SNS/SQS: Day 09/10, IAM: Day 03/12/13). Today, Terraform builds the whole thing in one `apply`, and `cloudaudit.sh` confirms none of it is misconfigured.

---

## Step 0: Confirm the environment has everything needed

```bash
curl http://localhost:4566/_localstack/health | grep -E '"s3"|"lambda"|"sns"|"sqs"|"iam"'
mkdir -p ~/Desktop/kali/day14-capstone && cd ~/Desktop/kali/day14-capstone
find ~/Desktop/kali -name "cloudaudit.sh" 2>/dev/null
```
📸 Screenshot: `01-capstone-setup.png`

**Note down:**
- Are all five services (s3, lambda, sns, sqs, iam) available?

---

## Part A: write the Lambda function the pipeline will use

```bash
cat > pipeline_handler.py << 'PYEOF'
import json

def lambda_handler(event, context):
    for record in event.get("Records", []):
        bucket = record["s3"]["bucket"]["name"]
        key = record["s3"]["object"]["key"]
        print(f"Capstone pipeline processing: s3://{bucket}/{key}")
    return {"statusCode": 200, "body": "notified"}
PYEOF
zip pipeline_function.zip pipeline_handler.py
```
📸 Screenshot: `02-capstone-code.png`

**Note down:**
- This function doesn't actually call SNS itself (today's pipeline connects S3->Lambda, and separately SNS->SQS, as two linked pieces rather than one function publishing). What would need to change in the code if you wanted THIS function to also publish to SNS directly?

---

## Part B: write the full Terraform config — IAM role, Lambda, bucket, trigger, SNS, SQS

```bash
cat > main.tf << 'TFEOF'
terraform {
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
  }
}

provider "aws" {
  region = "us-east-1"
  access_key = "test"
  secret_key = "test"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true
  endpoints {
    s3 = "http://localhost:4566"
    iam = "http://localhost:4566"
    lambda = "http://localhost:4566"
    sns = "http://localhost:4566"
    sqs = "http://localhost:4566"
  }
}

resource "aws_iam_role" "capstone_role" {
  name = "Day14CapstoneRole"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "lambda.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_s3_bucket" "capstone_bucket" {
  bucket = "day14-capstone-bucket"
}

resource "aws_lambda_function" "capstone_function" {
  function_name = "Day14CapstoneFunction"
  runtime       = "python3.12"
  handler       = "pipeline_handler.lambda_handler"
  filename      = "pipeline_function.zip"
  role          = aws_iam_role.capstone_role.arn
}

resource "aws_lambda_permission" "allow_s3" {
  statement_id  = "AllowS3Invoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.capstone_function.function_name
  principal     = "s3.amazonaws.com"
  source_arn    = aws_s3_bucket.capstone_bucket.arn
}

resource "aws_s3_bucket_notification" "capstone_trigger" {
  bucket = aws_s3_bucket.capstone_bucket.id
  lambda_function {
    lambda_function_arn = aws_lambda_function.capstone_function.arn
    events               = ["s3:ObjectCreated:*"]
  }
  depends_on = [aws_lambda_permission.allow_s3]
}

resource "aws_sns_topic" "capstone_topic" {
  name = "day14-capstone-topic"
}

resource "aws_sqs_queue" "capstone_queue" {
  name = "day14-capstone-queue"
}

resource "aws_sns_topic_subscription" "capstone_sub" {
  topic_arn = aws_sns_topic.capstone_topic.arn
  protocol  = "sqs"
  endpoint  = aws_sqs_queue.capstone_queue.arn
}

output "bucket_name" { value = aws_s3_bucket.capstone_bucket.id }
output "function_name" { value = aws_lambda_function.capstone_function.function_name }
output "topic_arn" { value = aws_sns_topic.capstone_topic.arn }
output "queue_url" { value = aws_sqs_queue.capstone_queue.id }
TFEOF
terraform init
terraform plan
```
📸 Screenshot: `03-capstone-plan.png`

**Note down:**
- How many resources did `terraform plan` say it would create? List them.
- `depends_on = [aws_lambda_permission.allow_s3]` on the notification resource — why does the order matter here (what would go wrong if the notification was created before the permission)?

---

## Part C: apply, and verify the S3→Lambda half of the pipeline works

```bash
terraform apply -auto-approve

echo "capstone test file" > test.txt
aws --endpoint-url=http://localhost:4566 s3 cp test.txt s3://$(terraform output -raw bucket_name)/

sleep 3
docker logs localstack --since 1m | grep -i "day14\|PutObject"
```
📸 Screenshot: `04-capstone-verify.png`

**Note down:**
- Did the upload trigger the function (check for invocation-related log lines, same technique as Day 06)?
- This entire S3+IAM+Lambda setup took one `terraform apply`. Roughly how many individual AWS CLI commands would it have taken to build the same thing by hand (add up Day 01 + Day 03 + Day 04/06 style commands)?

---

## Part D: run cloudaudit.sh against the new pipeline, then destroy everything

```bash
cp ~/Desktop/kali/day13-testing-check2/cloudaudit.sh . 2>/dev/null || \
  cp ~/Desktop/kali/day12-audit-trust/cloudaudit.sh . 2>/dev/null
bash cloudaudit.sh

terraform destroy -auto-approve
awslocal s3 ls
awslocal lambda list-functions
awslocal sns list-topics
```
📸 Screenshot: `05-capstone-audit-destroy.png`

**Note down:**
- Did `cloudaudit.sh` report everything in the new pipeline as clean (no public bucket, no wildcard policies, no dangerous trust policies)?
- After `terraform destroy`, did everything actually disappear when checked independently?
- Looking back at the full two weeks (Days 01-14): what's the ONE thing you'd do differently if you started this phase over?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
