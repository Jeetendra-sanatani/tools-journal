# 🧪 Lab Sheet — Cloud/DevOps Day 12: Extending cloudaudit.sh — Check 3: Dangerous Trust Policies

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🔗 **Direct continuation of Day 07 and Day 03:** `cloudaudit.sh` already checks S3 bucket policies and IAM user/policy wildcards. Today adds a third check specifically for IAM **role trust policies** — the `Principal` field, which decides WHO can assume a role, not what it's allowed to do once assumed.
> 📝 **Also closes a loop from Day 11:** the full container restart wiped every resource from Days 01-10. Today rebuilds a couple of test cases (a safe role, a dangerously-trusted one) specifically to have something real for the new check to find.

---

## Step 0: Confirm the environment, locate your Day 07 script

```bash
curl http://localhost:4566/_localstack/health | grep -E '"iam"|"s3"'
find ~/Desktop/kali -name "cloudaudit.sh" 2>/dev/null
mkdir -p ~/Desktop/kali/day12-audit-trust && cd ~/Desktop/kali/day12-audit-trust
cp ~/Desktop/kali/day07-cloud-audit/cloudaudit.sh . 2>/dev/null || echo "starting fresh if Day 07's script wasn't found"
```
📸 Screenshot: `01-day12-setup.png`

**Note down:**
- Did Day 07's `cloudaudit.sh` survive the Day 11 container restart (the script FILE should still exist on disk — only LocalStack's in-memory AWS resources were wiped)?

---

## Part A: build two test roles — one safe, one dangerously trusted

```bash
cat > safe-trust-policy.json << 'POLICYEOF'
{
  "Version": "2012-10-17",
  "Statement": [
    {"Effect": "Allow", "Principal": {"Service": "lambda.amazonaws.com"}, "Action": "sts:AssumeRole"}
  ]
}
POLICYEOF
awslocal iam create-role --role-name Day12SafeRole --assume-role-policy-document file://safe-trust-policy.json

cat > dangerous-trust-policy.json << 'POLICYEOF'
{
  "Version": "2012-10-17",
  "Statement": [
    {"Effect": "Allow", "Principal": "*", "Action": "sts:AssumeRole"}
  ]
}
POLICYEOF
awslocal iam create-role --role-name Day12DangerousRole --assume-role-policy-document file://dangerous-trust-policy.json
```
📸 Screenshot: `02-test-roles-created.png`

**Note down:**
- In plain words, who can assume `Day12DangerousRole` as written? Is that ever a legitimate configuration on a real AWS account, or always a mistake?

---

## Part B: add Check 3 to cloudaudit.sh

```bash
cat >> cloudaudit.sh << 'SCRIPTEOF'

echo ""
echo "===== Check 3: IAM roles with dangerous trust policies (Principal: *) ====="
ROLE_NAMES=$(aws --endpoint-url=$ENDPOINT iam list-roles --query 'Roles[].RoleName' --output text)
for role in $ROLE_NAMES; do
  TRUST=$(aws --endpoint-url=$ENDPOINT iam get-role --role-name "$role" --query 'Role.AssumeRolePolicyDocument' --output json)
  if echo "$TRUST" | grep -q '"Principal": "\*"' || echo "$TRUST" | grep -q '"Principal":"\*"'; then
    echo "[WARN] Role '$role' can be assumed by ANYONE (Principal: *)!"
  else
    echo "[OK]   Role '$role' has a scoped trust policy."
  fi
done
SCRIPTEOF
cat cloudaudit.sh
```
📸 Screenshot: `03-check3-added.png`

**Note down:**
- This check is structurally almost identical to Check 1 (S3) and Check 2 (IAM policies) from Day 07 — same grep-for-a-dangerous-string pattern, just applied to a different API. Why does that consistency make the script easier to extend further later?

---

## Part C: run the full script, confirm it correctly flags the dangerous role

```bash
bash cloudaudit.sh | tee day12-audit-report.txt
```
📸 Screenshot: `04-full-audit-run.png`

**Note down:**
- Did the script correctly WARN on `Day12DangerousRole` and OK on `Day12SafeRole`?
- Did Checks 1 and 2 (from Day 07) run cleanly too, even though the environment was rebuilt from scratch after Day 11's restart?

---

## Part D: fix the dangerous role, re-run, confirm it clears

```bash
awslocal iam update-assume-role-policy \
  --role-name Day12DangerousRole \
  --policy-document file://safe-trust-policy.json

bash cloudaudit.sh | grep -A 5 "Check 3"
```
📸 Screenshot: `05-day12-fixed.png`

**Note down:**
- After the fix, did re-running the script show `Day12DangerousRole` as OK?
- In one sentence: now that `cloudaudit.sh` checks S3 policies, IAM user policies, AND role trust policies, what's one more category of misconfiguration it still doesn't check for (think about what Day 09's SNS/SQS or Day 06's Lambda permissions could get wrong)?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
