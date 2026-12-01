# 🧪 Lab Sheet — Cloud/DevOps Day 08: Terraform Basics with LocalStack

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🏗️ **New tool, same target:** everything up to today has used the AWS CLI directly to create resources, one command at a time. Terraform does the same thing differently — you describe the END STATE you want in a file, and Terraform figures out what API calls to make. Today rebuilds something close to Day 01's S3 bucket, but as code instead of commands.

---

## Step 0: Install Terraform, confirm LocalStack is healthy

```bash
which terraform || sudo apt install -y terraform
terraform -version

curl http://localhost:4566/_localstack/health
mkdir -p ~/Desktop/kali/day08-terraform && cd ~/Desktop/kali/day08-terraform
```
📸 Screenshot: `01-terraform-install.png`

**Note down:**
- What Terraform version do you have?
- Which services does LocalStack currently show as available?

---

## Part A: write a minimal Terraform config pointing at LocalStack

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
    s3  = "http://localhost:4566"
    iam = "http://localhost:4566"
  }
}

resource "aws_s3_bucket" "day08_bucket" {
  bucket = "day08-terraform-bucket"
}

resource "aws_iam_user" "day08_user" {
  name = "day08-terraform-user"
}
TFEOF
cat main.tf
```
📸 Screenshot: `02-terraform-config.png`

**Note down:**
- What do the `endpoints {}` block and the dummy `access_key`/`secret_key` do here — why does Terraform need to be told to point at LocalStack specifically?
- In your own words: what's the difference between this `main.tf` file and running `awslocal s3 mb ...` directly?

---

## Part B: initialize and plan

```bash
terraform init
terraform plan
```
📸 Screenshot: `03-terraform-plan.png`

**Note down:**
- What did `terraform init` actually download/set up?
- `terraform plan` shows what WOULD happen without doing it yet — how many resources did it say it would add?

---

## Part C: apply, and verify the resources actually exist

```bash
terraform apply -auto-approve

# verify independently, with the AWS CLI (not just trusting Terraform's own output)
awslocal s3 ls
awslocal iam list-users
```
📸 Screenshot: `04-terraform-apply.png`

**Note down:**
- Did the bucket and user that Terraform created actually show up when checked independently with `awslocal`?
- What does `terraform.tfstate` do, and why shouldn't you edit it by hand?

---

## Part D: change the config, re-apply, then destroy

```bash
# add a tag to the bucket resource in main.tf (edit the aws_s3_bucket block to add:)
#   tags = { Environment = "day08-lab" }

terraform plan     # shows the CHANGE, not a full recreation
terraform apply -auto-approve

terraform destroy -auto-approve
awslocal s3 ls
awslocal iam list-users
```
📸 Screenshot: `05-terraform-destroy.png`

**Note down:**
- Did `terraform plan` show the bucket being modified in place, or destroyed and recreated? Why does that distinction matter on real AWS (think: what if the bucket had real data in it)?
- After `terraform destroy`, did the bucket and user actually disappear when checked with `awslocal`?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
