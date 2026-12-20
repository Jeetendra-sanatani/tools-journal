# 🛡️ securityaudit.sh — Combined AWS/LocalStack + Kubernetes Security Audit

<p align="center">
  <img src="https://img.shields.io/badge/project-capstone-blue?style=for-the-badge" alt="Capstone"/>
  <img src="https://img.shields.io/badge/phase-Cloud%2FDevOps_Days_01--25-orange?style=for-the-badge" alt="Phase"/>
  <img src="https://img.shields.io/badge/type-read--only_audit-success?style=for-the-badge" alt="Read-only"/>
</p>

A small, read-only Bash script that checks an AWS/LocalStack environment and a Kubernetes cluster for a handful of well-known, high-impact misconfiguration patterns — the same patterns responsible for a large share of real-world cloud security incidents. Built incrementally across the Cloud/DevOps phase of [tools-journal](https://github.com/Jeetendra-sanatani/tools-journal): `cloudaudit.sh` (Days 07, 12, 13), `k8saudit.sh` (Day 22), and the combined wrapper (Day 23), now packaged as one standalone, documented project.

## What it checks

**AWS / LocalStack:**
1. S3 buckets with a public (`Principal: "*"`) bucket policy
2. IAM policies with a wildcard `Action` or `Resource`
3. IAM roles with a wildcard (`Principal: "*"`) trust policy

**Kubernetes:**
4. ClusterRoles granting full wildcard permissions (`apiGroups`/`resources`/`verbs` all `"*"`), excluding Kubernetes' own known built-in roles (`cluster-admin`, `admin`, `edit`, `view`, `system:*`, `kubeadm:*`)
5. Pods combining a `hostPath` volume mount with `runAsUser: 0` (root)

Each check reports `[WARN]` for something genuinely risky, `[OK]` for something reasonably scoped, or `[SKIP]` when a section can't run at all (the tool/environment isn't reachable) or a specific resource is a known built-in that shouldn't be flagged.

## Why these five checks specifically

Each one maps to a real, hands-on finding from building this project:

| Check | Where it came from |
|---|---|
| Public S3 bucket policy | Day 05 — built one on purpose, confirmed it was genuinely exploitable with zero credentials |
| IAM policy wildcards | Day 03/13 — built a dangerous and a safe policy, confirmed the check catches exactly the dangerous one |
| IAM role trust policy wildcards | Day 12 — same test, applied to *who can assume a role* rather than *what a policy allows* |
| K8s ClusterRole wildcards | Day 21/22 — the RBAC equivalent of the IAM policy check, with a real false-positive (built-in roles) found and fixed |
| K8s root + hostPath pods | Day 21/22 — confirmed via `kubectl exec` that a pod like this can genuinely read the real host filesystem |

## Usage

```bash
chmod +x securityaudit.sh

./securityaudit.sh                     # audits whatever's currently reachable
./securityaudit.sh --aws-only           # only the AWS/LocalStack section
./securityaudit.sh --k8s-only           # only the Kubernetes section
./securityaudit.sh --report out.txt     # also saves the full output to a file
```

The script never modifies anything — every check is a read-only `list`/`get`/`describe` call. It's safe to run against a live environment at any time.

## Example output

```
############################################
# securityaudit.sh - Tue Dec 15 06:33:10 UTC 2026
############################################

===== SECTION 1: AWS / LocalStack =====

--- Check 1: S3 buckets with public (Principal: "*") policies ---
[OK]   Bucket 'my-app-bucket' has no public policy.

--- Check 2: IAM policies with a wildcard Action or Resource ---
[WARN] Policy 'arn:aws:iam::000000000000:policy/LegacyAdminPolicy' contains a wildcard Action or Resource!

--- Check 3: IAM roles with a wildcard (Principal: "*") trust policy ---
[OK]   Role 'LambdaExecutionRole' has a scoped trust policy.

===== SECTION 2: Kubernetes =====

--- Check 4: ClusterRoles granting full wildcard permissions ---
[SKIP] ClusterRole 'cluster-admin' is a known Kubernetes built-in - not evaluated.
[WARN] ClusterRole 'ci-deploy-role' grants full wildcard access (*/*/*)!

--- Check 5: Pods running as root with a hostPath volume mounted ---
[OK]   Pod 'default/web-app-7d9f' has no hostPath+root combination.

############################################
# SCORECARD: 2 warning(s), 2 clean, 1 skipped
# This is a simple, read-only check - not a substitute for a full security review.
############################################
```

## Requirements

- `bash`
- `aws` CLI — only needed for the AWS/LocalStack section; by default points at `http://localhost:4566` (a LocalStack endpoint). Set `LOCALSTACK_ENDPOINT` to point elsewhere, including real AWS with real credentials configured.
- `kubectl` — only needed for the Kubernetes section, pointed at whatever cluster your current context uses.

Neither tool being installed, or neither environment being reachable, is handled gracefully — that section is skipped with a clear message, not a wall of connection errors.

## What this does NOT do

Documenting these limits honestly is part of the point — a tool's "all clear" result is only meaningful if its actual boundaries are understood:

- **It is not a comprehensive security scanner.** Five specific, well-known patterns — not an exhaustive audit. Real tools like Prowler (AWS) or kube-bench/kube-hunter (Kubernetes) check hundreds of controls; this checks five, deliberately, because they were the ones actually built and tested hands-on.
- **It does not evaluate `Condition` blocks.** A `Principal: "*"` policy paired with a `Condition` restricting it to the same AWS account (AWS's own default SNS topic policy does exactly this — a real finding from Day 10) will be flagged the same as a genuinely open one. A real audit needs to read conditions, not just the bare `Principal` field.
- **It only checks what's explicitly listed.** New resource types, new services, or permission models not covered by these five checks (API Gateway, Secrets Manager, Kubernetes NetworkPolicies, pod security admission, etc.) are invisible to this tool entirely.
- **A clean report is not a certificate of security.** It only means these five specific patterns weren't found — nothing more.

## Project history

Built incrementally, not written all at once — each piece has its own real, documented test:

- **Day 07**: `cloudaudit.sh` created (Checks 1-2), run against a mostly-empty environment — Check 2 never actually had real data to prove itself against.
- **Day 12**: Check 3 added, properly tested against a real dangerous role and a real safe one in the same session.
- **Day 13**: Check 2 finally given its first real test, closing Day 07's original gap.
- **Day 14**: The script (as it existed then) correctly audited a brand-new, never-before-seen pipeline as clean — real evidence it generalizes beyond its own test cases.
- **Day 22**: `k8saudit.sh` created for Kubernetes (Checks 4-5), with a real false-positive found (Kubernetes' own built-in roles) and fixed before this capstone version.
- **Day 23**: Combined into one wrapper, with graceful skipping when either environment isn't reachable.

Full day-by-day write-ups, including the mistakes and false positives found along the way, are in the [Cloud/DevOps folder](../Cloud%20%26%20DevOps/) of this repo.
