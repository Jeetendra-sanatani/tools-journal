#!/usr/bin/env bash
# securityaudit.sh - a small, read-only security audit for AWS/LocalStack and Kubernetes.
# Built across Cloud/DevOps Days 07, 12, 13, 22, and 23. This is the polished, standalone
# capstone version - same checks, same honest limitations, now packaged as one project.
#
# USAGE:
#   ./securityaudit.sh                 - run against whatever's reachable right now
#   ./securityaudit.sh --aws-only       - skip the Kubernetes section entirely
#   ./securityaudit.sh --k8s-only       - skip the AWS/LocalStack section entirely
#   ./securityaudit.sh --report out.txt - also save the full output to a file
#
# WHAT THIS CHECKS (and nothing more - see README.md "What this does NOT do"):
#   AWS/LocalStack:
#     1. S3 buckets with a public (Principal: "*") bucket policy
#     2. IAM policies with a wildcard Action or Resource
#     3. IAM roles with a wildcard (Principal: "*") trust policy
#   Kubernetes:
#     4. ClusterRoles granting full wildcard permissions (apiGroups/resources/verbs all "*"),
#        excluding Kubernetes' own known built-in roles
#     5. Pods combining a hostPath volume mount with runAsUser: 0 (root)

set -u

ENDPOINT="${LOCALSTACK_ENDPOINT:-http://localhost:4566}"
RUN_AWS=true
RUN_K8S=true
REPORT_FILE=""
WARN_COUNT=0
OK_COUNT=0
SKIP_COUNT=0

for arg in "$@"; do
  case "$arg" in
    --aws-only) RUN_K8S=false ;;
    --k8s-only) RUN_AWS=false ;;
    --report)   shift_next_is_report=true ;;
    *)
      if [ "${shift_next_is_report:-false}" = "true" ]; then
        REPORT_FILE="$arg"
        shift_next_is_report=false
      fi
      ;;
  esac
done

warn() { echo "[WARN] $1"; WARN_COUNT=$((WARN_COUNT + 1)); }
ok()   { echo "[OK]   $1"; OK_COUNT=$((OK_COUNT + 1)); }
skip() { echo "[SKIP] $1"; SKIP_COUNT=$((SKIP_COUNT + 1)); }

run_aws_audit() {
  echo ""
  echo "===== SECTION 1: AWS / LocalStack ====="

  if ! command -v aws &>/dev/null; then
    skip "AWS CLI not found - AWS section skipped."
    return
  fi
  if ! curl -s --max-time 3 "$ENDPOINT/_localstack/health" &>/dev/null; then
    skip "LocalStack not reachable at $ENDPOINT - AWS section skipped."
    return
  fi

  echo ""
  echo "--- Check 1: S3 buckets with public (Principal: \"*\") policies ---"
  BUCKETS=$(aws --endpoint-url="$ENDPOINT" s3api list-buckets --query 'Buckets[].Name' --output text 2>/dev/null)
  if [ -z "$BUCKETS" ]; then
    echo "(no buckets found)"
  fi
  for bucket in $BUCKETS; do
    POLICY=$(aws --endpoint-url="$ENDPOINT" s3api get-bucket-policy --bucket "$bucket" 2>/dev/null)
    if echo "$POLICY" | grep -qE '"Principal":\s*"\*"'; then
      warn "Bucket '$bucket' has a public (Principal: *) policy attached!"
    else
      ok "Bucket '$bucket' has no public policy."
    fi
  done

  echo ""
  echo "--- Check 2: IAM policies with a wildcard Action or Resource ---"
  POLICY_ARNS=$(aws --endpoint-url="$ENDPOINT" iam list-policies --scope Local --query 'Policies[].Arn' --output text 2>/dev/null)
  if [ -z "$POLICY_ARNS" ]; then
    echo "(no custom IAM policies found)"
  fi
  for arn in $POLICY_ARNS; do
    VERSION=$(aws --endpoint-url="$ENDPOINT" iam get-policy --policy-arn "$arn" --query 'Policy.DefaultVersionId' --output text 2>/dev/null)
    DOC=$(aws --endpoint-url="$ENDPOINT" iam get-policy-version --policy-arn "$arn" --version-id "$VERSION" --query 'PolicyVersion.Document' --output json 2>/dev/null)
    if echo "$DOC" | grep -qE '"Action":\s*"\*"|"Action":\s*\[.*"\*".*\]|"Resource":\s*"\*"'; then
      warn "Policy '$arn' contains a wildcard Action or Resource!"
    else
      ok "Policy '$arn' looks reasonably scoped."
    fi
  done

  echo ""
  echo "--- Check 3: IAM roles with a wildcard (Principal: \"*\") trust policy ---"
  ROLE_NAMES=$(aws --endpoint-url="$ENDPOINT" iam list-roles --query 'Roles[].RoleName' --output text 2>/dev/null)
  if [ -z "$ROLE_NAMES" ]; then
    echo "(no IAM roles found)"
  fi
  for role in $ROLE_NAMES; do
    TRUST=$(aws --endpoint-url="$ENDPOINT" iam get-role --role-name "$role" --query 'Role.AssumeRolePolicyDocument' --output json 2>/dev/null)
    if echo "$TRUST" | grep -qE '"Principal":\s*"\*"'; then
      warn "Role '$role' can be assumed by ANYONE (Principal: *)!"
    else
      ok "Role '$role' has a scoped trust policy."
    fi
  done
}

run_k8s_audit() {
  echo ""
  echo "===== SECTION 2: Kubernetes ====="

  if ! command -v kubectl &>/dev/null; then
    skip "kubectl not found - Kubernetes section skipped."
    return
  fi
  if ! kubectl cluster-info &>/dev/null; then
    skip "No reachable Kubernetes cluster - Kubernetes section skipped."
    return
  fi

  echo ""
  echo "--- Check 4: ClusterRoles granting full wildcard permissions ---"
  ROLES=$(kubectl get clusterroles -o jsonpath='{.items[*].metadata.name}' 2>/dev/null)
  for role in $ROLES; do
    case "$role" in
      cluster-admin|admin|edit|view|system:*|kubeadm:*)
        skip "ClusterRole '$role' is a known Kubernetes built-in - not evaluated."
        continue
        ;;
    esac
    RULES=$(kubectl get clusterrole "$role" -o json 2>/dev/null)
    if echo "$RULES" | grep -q '"apiGroups": \[\s*"\*"' && \
       echo "$RULES" | grep -q '"resources": \[\s*"\*"' && \
       echo "$RULES" | grep -q '"verbs": \[\s*"\*"'; then
      warn "ClusterRole '$role' grants full wildcard access (*/*/*)!"
    else
      ok "ClusterRole '$role' does not grant full wildcard access."
    fi
  done

  echo ""
  echo "--- Check 5: Pods running as root with a hostPath volume mounted ---"
  PODS=$(kubectl get pods -A -o jsonpath='{range .items[*]}{.metadata.namespace}{" "}{.metadata.name}{"\n"}{end}' 2>/dev/null)
  if [ -z "$PODS" ]; then
    echo "(no pods found)"
  fi
  while read -r ns pod; do
    [ -z "$pod" ] && continue
    SPEC=$(kubectl get pod "$pod" -n "$ns" -o json 2>/dev/null)
    HAS_HOSTPATH=$(echo "$SPEC" | grep -c '"hostPath"')
    RUNS_AS_ROOT=$(echo "$SPEC" | grep -c '"runAsUser": 0')
    if [ "$HAS_HOSTPATH" -gt 0 ] && [ "$RUNS_AS_ROOT" -gt 0 ]; then
      warn "Pod '$ns/$pod' mounts a hostPath AND runs as root!"
    else
      ok "Pod '$ns/$pod' has no hostPath+root combination."
    fi
  done <<< "$PODS"
}

main() {
  echo "############################################"
  echo "# securityaudit.sh - $(date)"
  echo "############################################"

  [ "$RUN_AWS" = true ] && run_aws_audit
  [ "$RUN_K8S" = true ] && run_k8s_audit

  echo ""
  echo "############################################"
  echo "# SCORECARD: $WARN_COUNT warning(s), $OK_COUNT clean, $SKIP_COUNT skipped"
  echo "# This is a simple, read-only check - not a substitute for a full security review."
  echo "############################################"
}

if [ -n "$REPORT_FILE" ]; then
  main | tee "$REPORT_FILE"
else
  main
fi
