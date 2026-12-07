# 🧪 Lab Sheet — Cloud/DevOps Day 13: Properly Testing Check 2 (IAM Policy Wildcards)

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🔁 **Closing Day 07's last open gap:** Check 1 (S3) was genuinely exercised on Day 07. Check 3 (role trust policies) was properly tested on Day 12. But Check 2 (IAM policy wildcards) has NEVER actually run against a real dangerous policy — it only ever saw an empty list. Today fixes that, following Day 07's own Mini Challenge 4 recommendation.

---

## Step 0: Confirm the environment, locate cloudaudit.sh

```bash
curl http://localhost:4566/_localstack/health | grep '"iam"'
find ~/Desktop/kali -name "cloudaudit.sh" 2>/dev/null
mkdir -p ~/Desktop/kali/day13-testing-check2 && cd ~/Desktop/kali/day13-testing-check2
cp ~/Desktop/kali/day12-audit-trust/cloudaudit.sh . 2>/dev/null || \
  cp ~/Desktop/kali/day07-cloud-audit/cloudaudit.sh . 2>/dev/null

awslocal iam list-policies --scope Local
```
📸 Screenshot: `01-check2-setup.png`

**Note down:**
- Which version of `cloudaudit.sh` did you find (Day 07's original, or Day 12's with Check 3 added)? Does it still have all 3 checks if you found Day 12's?
- Is the IAM policy list empty again, confirming Day 07's finding that this state doesn't persist?

---

## Part A: recreate Day 03's exact overly-permissive policy, attached to a user

```bash
cat > overly-permissive-policy.json << 'POLICYEOF'
{
  "Version": "2012-10-17",
  "Statement": [
    {"Effect": "Allow", "Action": "s3:*", "Resource": "*"}
  ]
}
POLICYEOF

awslocal iam create-user --user-name day13-test-user
awslocal iam create-policy \
  --policy-name Day13OverlyPermissivePolicy \
  --policy-document file://overly-permissive-policy.json

POLICY_ARN=$(awslocal iam list-policies --scope Local \
  --query "Policies[?PolicyName=='Day13OverlyPermissivePolicy'].Arn | [0]" --output text)
awslocal iam attach-user-policy --user-name day13-test-user --policy-arn "$POLICY_ARN"
```
📸 Screenshot: `02-dangerous-policy-recreated.png`

**Note down:**
- This is deliberately the exact same pattern as Day 03's `Day03OverlyPermissivePolicy`. Why recreate it from scratch rather than hoping an old one still exists?

---

## Part B: also create ONE safe policy, so the check has something to correctly say "OK" to

```bash
cat > safe-policy.json << 'POLICYEOF'
{
  "Version": "2012-10-17",
  "Statement": [
    {"Effect": "Allow", "Action": ["s3:GetObject"], "Resource": "arn:aws:s3:::day13-bucket/*"}
  ]
}
POLICYEOF

awslocal iam create-policy \
  --policy-name Day13SafePolicy \
  --policy-document file://safe-policy.json

awslocal iam list-policies --scope Local --query 'Policies[].PolicyName'
```
📸 Screenshot: `03-safe-policy-added.png`

**Note down:**
- Why is testing with BOTH a dangerous and a safe policy more convincing than testing with only the dangerous one?

---

## Part C: run Check 2, confirm it correctly distinguishes the two

```bash
bash cloudaudit.sh | sed -n '/Check 2/,/Check 3\|Audit complete/p'
```
📸 Screenshot: `04-check2-results.png`

**Note down:**
- Did Check 2 correctly WARN on `Day13OverlyPermissivePolicy` and OK on `Day13SafePolicy`? This is the first time this exact check has ever had real data to prove itself against — did it pass?

---

## Part D: fix the dangerous policy, re-run, confirm it clears

```bash
awslocal iam detach-user-policy --user-name day13-test-user --policy-arn "$POLICY_ARN"
awslocal iam delete-policy --policy-arn "$POLICY_ARN"

bash cloudaudit.sh | sed -n '/Check 2/,/Check 3\|Audit complete/p'
```
📸 Screenshot: `05-check2-fixed.png`

**Note down:**
- After deleting the dangerous policy, did Check 2 now show nothing (or only `Day13SafePolicy` as OK), confirming the detection logic genuinely reacts to real changes?
- Looking back at Days 07, 12, and today: all three of `cloudaudit.sh`'s checks have now been properly exercised against both a dangerous and a safe example. What would you tell someone who asked "is this script done" at this point?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
