# 🔎 Cloud/DevOps Day 22: Mini Kubernetes Security Audit — k8saudit.sh

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_22-blue?style=for-the-badge" alt="Day 22"/>
  <img src="https://img.shields.io/badge/tool-k8saudit.sh_(self--built)-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/finding-check_1_likely_broken-critical?style=for-the-badge" alt="Finding"/>
</p>

> Day 21 confirmed two real Kubernetes exploits and two real fixes, cleanly. Day 22 built `k8saudit.sh` to automate that kind of detection — and found something far more important than the false-positive risk it set out to test for: Check 1 appears to incorrectly clear `cluster-admin` itself, a role that unquestionably has exactly the wildcard permissions the check is supposed to catch.

---

## 🏆 Day 21 Recap — What Kubernetes Security Basics Taught Me

- Both the RBAC exploit (`kubectl auth can-i '*' '*'` → `yes`) and the pod exploit (`ls /host-root` showing the real host filesystem) were genuinely confirmed, then genuinely fixed and re-verified.
- Using `sleep 3600` for test pods correctly avoided Day 19/20's crash-loop problem.

---

## 🎯 Mission Briefing

Today mirrored `cloudaudit.sh`'s pattern for Kubernetes: Check 1 for ClusterRoles with full wildcard permissions, Check 2 for root pods with a hostPath mount. Day 21's test role and pod had already been cleaned up at the end of that session, and today's evidence doesn't show them being recreated — so the audit ran only against real, pre-existing cluster resources, including Kubernetes' own built-in ClusterRoles.

```
🔎 MISSION: Build a Kubernetes Security Audit Script, Mirroring cloudaudit.sh
──────────────────────────────────────────
[x] Confirmed Day 21's dangerous-role and risky-pod no longer existed; neither was recreated today
[x] Check 1 written and run against every real ClusterRole in the cluster, built-in and custom
[!] cluster-admin - KNOWN to genuinely have apiGroups/resources/verbs all "*" - was reported [OK],
    not WARN - strong evidence Check 1's detection logic isn't actually matching correctly
[x] Check 2 written and run against every real pod - all correctly reported OK (no custom
    dangerous pod existed today to test the WARN path against)
[x] Full script assembled, run, and saved to a report
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 22 — Script built; Check 1 has a real, likely detection bug to fix
```

---

## 💻 What I Actually Found

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day22-k8s-audit`)*

### 🏗️ Step 0 — Day 21's test cases confirmed gone, not recreated
```
$ kubectl get nodes
day21-cluster-control-plane   Ready   control-plane   23h   v1.31.0

$ kubectl get clusterrole day21-dangerous-role 2>/dev/null || echo "not found - will recreate"
not found - will recreate
$ kubectl get pod day21-risky-pod 2>/dev/null || echo "not found - will recreate"
not found - will recreate
```
Both confirmed gone, consistent with Day 21's own cleanup — but today's evidence shows no step actually recreating either one before running the audit.

### 🔍 Part A — Check 1 written, run against every real ClusterRole
```
$ cat > k8saudit.sh <<'SCRIPTEOF'
echo "===== Check 1: ClusterRoles with full wildcard permissions (*/*/*) ====="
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
$ bash k8saudit.sh
[OK]   ClusterRole 'admin' does not grant full wildcard access.
[OK]   ClusterRole 'cluster-admin' does not grant full wildcard access.
[OK]   ClusterRole 'edit' does not grant full wildcard access.
... (every single ClusterRole in the cluster, including every system:* built-in)
```
**This is the real finding.** `cluster-admin` is one of Kubernetes' own best-known, officially documented built-in roles — it genuinely grants `apiGroups: ["*"]`, `resources: ["*"]`, `verbs: ["*"]` by design, exactly the pattern Check 1 is supposed to catch. **It was reported `[OK]` instead of `[WARN]`.** Since this is true by Kubernetes' own design regardless of anything custom in this cluster, this is strong, independent evidence that Check 1's detection logic isn't actually matching correctly — not a judgment call about whether `cluster-admin` "should" be flagged, but a hard fact about what it genuinely contains.

### 🔍 Part B — Check 2 added, run against every real pod
```
$ cat >> k8saudit.sh <<'SCRIPTEOF'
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
$ bash k8saudit.sh
[OK]   Pod 'default/day21-safe-pod' has no hostPath+root combination.
[OK]   Pod 'kube-system/coredns-...' has no hostPath+root combination.
[OK]   Pod 'kube-system/etcd-day21-cluster-control-plane' has no hostPath+root combination.
[OK]   Pod 'kube-system/kube-apiserver-day21-cluster-control-plane' has no hostPath+root combination.
... (every real pod in the cluster, all OK)
```
All reported `OK` — plausibly correct, since no custom dangerous pod existed today to test the `WARN` path against, and Check 2's simpler single-token patterns (`"hostPath"`, `"runAsUser": 0`) are less structurally vulnerable to the issue found in Check 1 (see Mini Challenge 2).

### 🔍 Part C — Full script, saved to a report
```
$ cat >> k8saudit.sh <<'SCRIPTEOF'
echo "===== Audit complete ====="
echo "This is a simple, read-only check - not a substitute for a full security review."
SCRIPTEOF
$ bash k8saudit.sh | tee k8s-audit-report.txt
$ ls -l k8saudit.sh k8s-audit-report.txt
-rw-rw-r-- 1 ruin ruin 7451 k8s-audit-report.txt
-rwxrwxr-x 1 ruin ruin 1454 k8saudit.sh
```
Full script runs cleanly start to finish and saves an identical report.

---

## 🧪 What I Actually Found

- [x] Day 21's test role and pod confirmed gone; not recreated before today's audit runs
- [!] **`cluster-admin` — a role genuinely known to grant `*/*/*` by Kubernetes' own design — was incorrectly reported `[OK]`** instead of `[WARN]`, strong evidence Check 1's grep-based matching isn't working as intended
- [x] Every other ClusterRole (built-in and otherwise) also reported `[OK]` — consistent with the same underlying issue, not individually re-verified one by one
- [x] Check 2 ran correctly against every real pod, all legitimately `OK` (no custom dangerous pod existed to test the `WARN` path)
- [x] Full script assembled and saved to a report correctly
- [ ] **No real dangerous test case (role or pod) was actually present during today's runs** — the true-positive test the Lab planned never happened this session

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Is `cluster-admin` Being Cleared Such Strong Evidence of a Bug, Without Needing a Custom Test Case?**
> No deliberately-dangerous role was recreated today. Why is this still a confident finding?

<details>
<summary>My answer</summary>

Because `cluster-admin`'s permissions aren't something this project set up — they're a fixed, documented fact about every standard Kubernetes installation. Unlike Day 07's original Check 2 (which was genuinely untested because no data existed either way), today's result is a direct contradiction: a role **known** to have the exact pattern being checked for was cleared as safe. That's not "untested," it's "tested against a known answer, and got it wrong."

</details>

> **🥊 Challenge 2: Why Might Check 1 Be Broken While Check 2 Seems to Work Correctly?**
> Both checks use `grep` against `kubectl ... -o json` output. Why would one fail and not the other?

<details>
<summary>My answer</summary>

Check 1's pattern needs the opening `[` of an array AND its `"*"` value to appear within reach of a single `grep` match (`"apiGroups": \[\s*"\*"`), but `kubectl -o json` typically pretty-prints arrays with each element on its own line — meaning `"apiGroups": [` and `"*"` likely sit on two separate lines, which a line-based tool like `grep` can't bridge in one match. Check 2's patterns (`"hostPath"`, `"runAsUser": 0`) are simpler, single-line key/value pairs that are much more likely to appear whole on one line in the same pretty-printed output, so they're less exposed to this specific problem. This is a plausible explanation based on how `kubectl -o json` typically formats, not something directly confirmed line-by-line today — worth verifying directly next time.

</details>

> **🥊 Challenge 3: Why Does It Matter That No Real Dangerous Test Case Existed Today, Given the Bug Was Still Found?**
> The finding stands on its own via `cluster-admin`. Does the missing custom test case matter at all?

<details>
<summary>My answer</summary>

Yes — it means today's run can't yet confirm whether the fix (once made) correctly flags a role that's dangerous for reasons OTHER than being `cluster-admin` itself (a custom role with the same pattern, like Day 21's `day21-dangerous-role`), and it means Check 1's current false-negative problem was found by coincidence (recognizing a well-known role), not by the deliberate true-positive test the Lab actually planned. Both the bug fix AND a proper recreate-test-and-confirm cycle (Day 12/13's pattern) are still needed.

</details>

> **🥊 Challenge 4: What Would the Actual Fix Look Like?**
> Given the likely cause (multi-line JSON defeating single-line grep). What's the direct fix?

<details>
<summary>My answer</summary>

Either collapse the JSON onto fewer lines before matching (e.g. `kubectl get clusterrole "$role" -o json | tr -d '\n'` before the grep checks), or — more robustly — use a tool actually built to parse JSON structurally, like `jq`, to check `.rules[] | select(.apiGroups == ["*"] and .resources == ["*"] and .verbs == ["*"])` directly, rather than pattern-matching text that was never guaranteed to be single-line in the first place.

</details>

---

## 🧩 Quick Brain Check

1. Why is `cluster-admin` being cleared a stronger finding than Day 07's original "zero data to test against" problem?
2. Why would a text-pattern check that works for simple key/value pairs fail for nested arrays in pretty-printed JSON?
3. What two separate things still need to happen before Check 1 can be trusted (think: fix + test)?
4. Why is `jq` generally a more robust choice than `grep` for checking structured JSON content?
5. Why does finding a real bug by coincidence (recognizing a known role) differ from finding one through deliberate testing?

---

## 🐛 Errors / Gotchas I Hit

- **Check 1 appears to incorrectly clear every ClusterRole as safe, including `cluster-admin`** — a role definitively known to have the exact `*/*/*` pattern the check is supposed to catch. The likely cause is `kubectl -o json`'s multi-line array formatting defeating a single-line `grep` pattern, though this specific mechanism wasn't directly confirmed line-by-line today.
- **Day 21's dangerous-role and risky-pod were not recreated** before today's audit runs, so the deliberate true-positive test the Lab planned never actually happened this session.
- Check 2's simpler patterns likely work correctly, by virtue of matching simpler single-line JSON fields, though this also wasn't tested against a real dangerous pod today.

---

## 🔐 Security Relevance

This is exactly the kind of finding a careful security review is supposed to produce: a detection tool that silently clears the single most dangerous, best-known misconfiguration in its entire domain is worse than having no tool at all, because it creates false confidence. The fix for `cloudaudit.sh`'s equivalent checks never hit this specific issue because IAM policy JSON tends to be smaller and its key patterns (`"Action": "*"`) are more likely to land on one line — a reminder that a detection approach proven on one kind of structured data doesn't automatically transfer safely to another.

---

## 🧠 Today's Takeaway

`k8saudit.sh` came together structurally in the same spirit as `cloudaudit.sh`, but testing it against real cluster data — not a custom scenario, just the roles that already exist — surfaced a genuine, significant bug: Check 1 cleared `cluster-admin` itself, a role everyone building Kubernetes tooling is expected to know grants unrestricted access. That's a far more valuable result than a clean pass would have been, and the next session's real priority is clear: fix the matching logic (likely with `jq` instead of multi-line-vulnerable `grep`), then properly recreate a custom dangerous role and pod to confirm the fix the way Day 12/13 did for the AWS side.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 23**
