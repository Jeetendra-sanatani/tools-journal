# 🧪 Lab Sheet — Cloud/DevOps Day 22: Mini Kubernetes Security Audit — k8saudit.sh

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🔗 **Same spirit as `cloudaudit.sh` (Day 07), applied to Kubernetes:** Day 21 built two known misconfigurations by hand (a dangerous ClusterRole, a risky root+hostPath pod). Today writes a script that finds patterns like those automatically — and, learning from Day 07's own mistake, gets tested against REAL dangerous and safe examples in the same session, not left untested.

---

## Step 0: Confirm the cluster, recreate Day 21's test cases if needed

```bash
kubectl get nodes
kubectl get clusterrole day21-dangerous-role 2>/dev/null || echo "not found - will recreate"
kubectl get pod day21-risky-pod 2>/dev/null || echo "not found - will recreate"

mkdir -p ~/Desktop/kali/day22-k8s-audit && cd ~/Desktop/kali/day22-k8s-audit
```
📸 Screenshot: `01-k8s-audit-setup.png`

**Note down:**
- Did Day 21's dangerous role and risky pod survive, or do they need recreating (same question Day 07/12/13 asked about AWS resources)?

---

## Part A: `k8saudit.sh` Check 1 — ClusterRoles with full wildcard permissions

```bash
cat > k8saudit.sh << 'SCRIPTEOF'
#!/usr/bin/env bash
# k8saudit.sh - a small, read-only Kubernetes security audit (mirrors cloudaudit.sh)

echo "===== Check 1: ClusterRoles with full wildcard permissions (*/*/*)  ====="
ROLES=$(kubectl get clusterroles -o jsonpath='{.items[*].metadata.name}')
for role in $ROLES; do
  RULES=$(kubectl get clusterrole "$role" -o json)
  if echo "$RULES" | grep -q '"apiGroups": \[\s*"\*"' && \
     echo "$RULES" | grep -q '"resources": \[\s*"\*"' && \
     echo "$RULES" | grep -q '"verbs": \[\s*"\*"'; then
    echo "[WARN] ClusterRole '$role' grants */*/* (full cluster access)!"
  else
    echo "[OK]   ClusterRole '$role' does not grant full wildcard access."
  fi
done
SCRIPTEOF
chmod +x k8saudit.sh
bash k8saudit.sh
```
📸 Screenshot: `02-check1-clusterroles.png`

**Note down:**
- Did Check 1 correctly flag `day21-dangerous-role` as WARN? Did it correctly leave Kubernetes' own built-in ClusterRoles (like `cluster-admin`, `view`, `edit`) alone, or did any of those get unexpectedly flagged too?

---

## Part B: add Check 2 — pods running as root with a hostPath mount

```bash
cat >> k8saudit.sh << 'SCRIPTEOF'

echo ""
echo "===== Check 2: Pods running as root with a hostPath volume mounted ====="
PODS=$(kubectl get pods -A -o jsonpath='{range .items[*]}{.metadata.namespace}{" "}{.metadata.name}{"\n"}{end}')
while read -r ns pod; do
  [ -z "$pod" ] && continue
  SPEC=$(kubectl get pod "$pod" -n "$ns" -o json)
  HAS_HOSTPATH=$(echo "$SPEC" | grep -c '"hostPath"')
  RUNS_AS_ROOT=$(echo "$SPEC" | grep -c '"runAsUser": 0')
  if [ "$HAS_HOSTPATH" -gt 0 ] && [ "$RUNS_AS_ROOT" -gt 0 ]; then
    echo "[WARN] Pod '$ns/$pod' mounts a hostPath AND runs as root!"
  else
    echo "[OK]   Pod '$ns/$pod' has no hostPath+root combination."
  fi
done <<< "$PODS"
SCRIPTEOF
bash k8saudit.sh
```
📸 Screenshot: `03-check2-pods.png`

**Note down:**
- Did Check 2 correctly flag `day21-risky-pod`? Did it correctly leave `day21-safe-pod` (and any other normal pods in the cluster) alone?

---

## Part C: full run, saved to a report, with a closing summary

```bash
cat >> k8saudit.sh << 'SCRIPTEOF'

echo ""
echo "===== Audit complete ====="
echo "This is a simple, read-only check - not a substitute for a full security review."
SCRIPTEOF

bash k8saudit.sh | tee k8s-audit-report.txt
```
📸 Screenshot: `04-full-audit-run.png`

**Note down:**
- Running the whole script start to finish: how many total WARN lines, and for which specific resources?
- Compare this script's structure to `cloudaudit.sh` — what's genuinely different about auditing Kubernetes vs. auditing AWS resources (hint: think about how deeply nested a pod's JSON spec is vs. an IAM policy document)?

---

## Part D: fix both findings, re-run, confirm they clear

```bash
kubectl delete clusterrolebinding day21-dangerous-binding 2>/dev/null
kubectl delete clusterrole day21-dangerous-role 2>/dev/null
kubectl delete pod day21-risky-pod 2>/dev/null

bash k8saudit.sh
```
📸 Screenshot: `05-k8s-audit-fixed.png`

**Note down:**
- After the fixes, did both WARN lines disappear, with only OK results remaining?
- Now that `cloudaudit.sh` (AWS) and `k8saudit.sh` (Kubernetes) both exist, what would a THIRD, combined script need to do differently to audit a real mixed environment (hint: think about what "one dangerous thing" even means when AWS and Kubernetes have completely different resource types)?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
