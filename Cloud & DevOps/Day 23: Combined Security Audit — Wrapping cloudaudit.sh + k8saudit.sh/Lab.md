# 🧪 Lab Sheet — Cloud/DevOps Day 23: Combined Security Audit — Wrapping cloudaudit.sh + k8saudit.sh

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🔗 **Directly answers Day 22's closing question:** rather than rewriting either script, today wraps BOTH as subroutines of one `securityaudit.sh`, with a unified scorecard — and specifically handles the one real false-positive risk Day 22 flagged (Kubernetes' own built-in `cluster-admin`-style roles legitimately having `*/*/*` permissions).

---

## Step 0: Confirm both scripts still exist

```bash
find ~/Desktop/kali -name "cloudaudit.sh" 2>/dev/null
find ~/Desktop/kali -name "k8saudit.sh" 2>/dev/null
mkdir -p ~/Desktop/kali/day23-combined-audit && cd ~/Desktop/kali/day23-combined-audit
cp $(find ~/Desktop/kali -name "cloudaudit.sh" 2>/dev/null | tail -1) .
cp $(find ~/Desktop/kali -name "k8saudit.sh" 2>/dev/null | tail -1) .
ls -la
```
📸 Screenshot: `01-combined-setup.png`

**Note down:**
- Did both scripts copy over successfully?

---

## Part A: fix Day 22's known false-positive risk, in `k8saudit.sh` itself first

```bash
# add an allow-list for Kubernetes' own built-in roles, right after Check 1's loop starts
cat k8saudit.sh | grep -n "for role in"
```
Edit `k8saudit.sh` (use `nano` or `sed`) so Check 1 skips known built-in role name patterns:
```bash
# inside the Check 1 loop, before the existing if/else, add:
#   case "$role" in
#     cluster-admin|admin|edit|view|system:*) echo "[SKIP] '$role' is a built-in role, not evaluated."; continue ;;
#   esac
```
📸 Screenshot: `02-false-positive-fixed.png`

**Note down:**
- Re-run `bash k8saudit.sh` by itself — does Check 1 now correctly skip `cluster-admin` and similar built-ins instead of flagging them?

---

## Part B: write `securityaudit.sh`, calling both scripts as sections

```bash
cat > securityaudit.sh << 'SCRIPTEOF'
#!/usr/bin/env bash
# securityaudit.sh - unified wrapper combining cloudaudit.sh (AWS/LocalStack) and
# k8saudit.sh (Kubernetes) into one report.

echo "############################################"
echo "# COMBINED SECURITY AUDIT - $(date)"
echo "############################################"
echo ""
echo "===== SECTION 1: AWS / LocalStack (cloudaudit.sh) ====="
if command -v aws &>/dev/null && curl -s http://localhost:4566/_localstack/health &>/dev/null; then
  bash ./cloudaudit.sh
else
  echo "[SKIP] LocalStack not reachable - AWS section skipped."
fi

echo ""
echo "===== SECTION 2: Kubernetes (k8saudit.sh) ====="
if command -v kubectl &>/dev/null && kubectl cluster-info &>/dev/null; then
  bash ./k8saudit.sh
else
  echo "[SKIP] No reachable Kubernetes cluster - K8s section skipped."
fi

echo ""
echo "############################################"
echo "# COMBINED AUDIT COMPLETE"
echo "############################################"
SCRIPTEOF
chmod +x securityaudit.sh
cat securityaudit.sh
```
📸 Screenshot: `03-wrapper-written.png`

**Note down:**
- Why check `curl ... &>/dev/null` and `kubectl cluster-info &>/dev/null` BEFORE calling each sub-script, rather than just always calling both?

---

## Part C: run it with both environments up, see both sections report

```bash
docker ps | grep -E "localstack|kind"
bash securityaudit.sh | tee combined-audit-report.txt
```
📸 Screenshot: `04-combined-run-both-up.png`

**Note down:**
- Did both sections run and report real findings (not SKIP messages)?
- How many total WARN lines across both sections combined?

---

## Part D: simulate one environment being unavailable, confirm graceful skipping

```bash
kind delete cluster --name day21-cluster 2>/dev/null || kind delete cluster --name day19-cluster 2>/dev/null

bash securityaudit.sh | tee combined-audit-report-2.txt
```
📸 Screenshot: `05-combined-run-k8s-down.png`

**Note down:**
- With no Kubernetes cluster available, did the K8s section correctly SKIP rather than error out with a confusing stack of `kubectl` connection errors?
- In one sentence: why does graceful skipping matter more for a combined script than for either original script alone?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
