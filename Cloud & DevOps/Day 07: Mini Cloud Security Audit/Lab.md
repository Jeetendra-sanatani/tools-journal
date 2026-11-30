# 🧪 Lab Sheet — Cloud/DevOps Day 07: Mini Cloud Security Audit

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🔍 **One week in — time to audit your own work.** Days 03 and 05 each built a known misconfiguration on purpose (an overly-permissive IAM policy, a public S3 bucket). Today you write a small script that finds patterns like those automatically — the same instinct behind `sysaudit.sh` and `reconchain.sh` from earlier phases, applied to a cloud environment this time.

---

## Step 0: Confirm what's actually in your LocalStack environment right now

```bash
mkdir -p ~/Desktop/kali/day07-cloud-audit && cd ~/Desktop/kali/day07-cloud-audit

awslocal s3 ls
awslocal iam list-users
awslocal iam list-policies --scope Local
awslocal lambda list-functions --query 'Functions[].FunctionName'
```
📸 Screenshot: `01-audit-inventory.png`

**Note down:**
- Which buckets, users, custom policies, and functions still exist from Days 01-06? Anything you expected to see that's missing (maybe cleaned up already)?

---

## Part A: write `cloudaudit.sh` — Check 1: S3 buckets with public policies

```bash
cat > cloudaudit.sh << 'SCRIPTEOF'
#!/usr/bin/env bash
# cloudaudit.sh - a small, read-only LocalStack security audit
# Mirrors the sysaudit.sh / reconchain.sh pattern from earlier phases.

ENDPOINT="http://localhost:4566"
alias_cmd() { aws --endpoint-url=$ENDPOINT "$@"; }

echo "===== Check 1: S3 buckets with public (Principal: *) policies ====="
BUCKETS=$(aws --endpoint-url=$ENDPOINT s3api list-buckets --query 'Buckets[].Name' --output text)
for bucket in $BUCKETS; do
  POLICY=$(aws --endpoint-url=$ENDPOINT s3api get-bucket-policy --bucket "$bucket" 2>/dev/null)
  if echo "$POLICY" | grep -q '"Principal": "\*"' || echo "$POLICY" | grep -q '"Principal":"\*"'; then
    echo "[WARN] Bucket '$bucket' has a public (Principal: *) policy attached!"
  else
    echo "[OK]   Bucket '$bucket' has no public policy."
  fi
done
SCRIPTEOF
chmod +x cloudaudit.sh
cat cloudaudit.sh
```
📸 Screenshot: `02-audit-script-check1.png`

**Note down:**
- Why check for the literal string `"Principal": "*"` rather than trying to fully parse the policy JSON with something like `jq`? What's the trade-off of this simpler approach?

---

## Part B: add Check 2 — IAM policies with overly-broad permissions

```bash
cat >> cloudaudit.sh << 'SCRIPTEOF'

echo ""
echo "===== Check 2: IAM policies with wildcard Action/Resource ====="
POLICY_ARNS=$(aws --endpoint-url=$ENDPOINT iam list-policies --scope Local --query 'Policies[].Arn' --output text)
for arn in $POLICY_ARNS; do
  VERSION=$(aws --endpoint-url=$ENDPOINT iam get-policy --policy-arn "$arn" --query 'Policy.DefaultVersionId' --output text)
  DOC=$(aws --endpoint-url=$ENDPOINT iam get-policy-version --policy-arn "$arn" --version-id "$VERSION" --query 'PolicyVersion.Document' --output json)
  if echo "$DOC" | grep -q '"Action": "\*"\|"Action":\[".*\*"\]\|"Resource": "\*"'; then
    echo "[WARN] Policy '$arn' contains a wildcard Action or Resource!"
  else
    echo "[OK]   Policy '$arn' looks reasonably scoped."
  fi
done
SCRIPTEOF
bash cloudaudit.sh
```
📸 Screenshot: `03-audit-script-check2.png`

**Note down:**
- Did the script correctly flag Day 03's `Day03OverlyPermissivePolicy` as WARN, and `Day03LeastPrivilegePolicy` as OK?
- This grep-based check is simple on purpose — what's one type of overly-broad policy it would MISS (think: a wildcard buried differently in the JSON)?

---

## Part C: add a scorecard summary at the end

```bash
cat >> cloudaudit.sh << 'SCRIPTEOF'

echo ""
echo "===== Audit complete ====="
echo "This is a simple, read-only check - not a substitute for a full security review."
SCRIPTEOF

bash cloudaudit.sh | tee audit-report.txt
```
📸 Screenshot: `04-audit-full-run.png`

**Note down:**
- Running the whole script start to finish, how many WARN lines did you get, and for which specific resources?
- Is this script something you'd trust to run against a REAL AWS account unattended? Why or why not (think about AWS credentials, rate limits, and the narrowness of these two checks)?

---

## Part D: fix one finding, re-run, confirm it clears

```bash
# pick ONE warning from Part C and actually fix it, e.g.:
awslocal s3api delete-bucket-policy --bucket day05-sensitive-bucket 2>/dev/null
# or: awslocal iam detach-user-policy --user-name day03-overly-permissive-user --policy-arn <arn>

bash cloudaudit.sh
```
📸 Screenshot: `05-audit-after-fix.png`

**Note down:**
- Which finding did you fix, and did re-running the script confirm it's now OK?
- In one sentence: why is "wrote a script that finds the problem" not the same as "fixed the problem" (same lesson as Pentesting Day 19's report)?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
