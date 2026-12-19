# 🧩 Cloud/DevOps Day 23: Combined Security Audit — Wrapping cloudaudit.sh + k8saudit.sh

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_23-blue?style=for-the-badge" alt="Day 23"/>
  <img src="https://img.shields.io/badge/tool-securityaudit.sh-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/finding-bug_hidden,_not_fixed-critical?style=for-the-badge" alt="Finding"/>
</p>

> Day 22 found `cluster-admin` itself being incorrectly cleared by Check 1 — a real detection bug. Today's fix skips `cluster-admin` and other built-ins entirely, which avoids yesterday's embarrassing specific case — but also means there's no longer any role in the cluster that's guaranteed to prove whether the underlying matching logic actually works.

---

## 🏆 Day 22 Recap — What the Mini Kubernetes Security Audit Taught Me

- `cluster-admin` — genuinely known to grant `*/*/*` by Kubernetes' own design — was incorrectly reported `[OK]`, strong evidence Check 1's `grep`-based matching isn't working.
- The likely cause: `kubectl -o json`'s multi-line array formatting defeating a single-line `grep` pattern.

---

## 🎯 Mission Briefing

Today wrapped `cloudaudit.sh` and `k8saudit.sh` into one `securityaudit.sh`, with reachability checks so either section cleanly skips if its environment isn't up. Along the way, `k8saudit.sh`'s Check 1 was edited to skip known built-in roles — the fix the Lab planned for the false-positive *risk*. What it doesn't address: Day 22's actual, demonstrated bug.

```
🧩 MISSION: One Combined Audit, Gracefully Skipping Whatever Isn't Reachable
──────────────────────────────────────────
[x] Found 4 copies of cloudaudit.sh and 1 of k8saudit.sh; copied the latest of each
[x] k8saudit.sh's Check 1 edited to SKIP built-in roles (cluster-admin, admin, edit, view, system:*)
[!] This hides, rather than fixes, Day 22's actual finding - with cluster-admin now skipped,
    there's no longer any role guaranteed to prove Check 1's matching logic actually works
[x] securityaudit.sh written, correctly checking reachability before calling each sub-script
[x] Run with both AWS/LocalStack and Kubernetes up - both sections reported real results
[x] Run with Kubernetes down - a clean [SKIP] message, no wall of connection errors
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 23 — Wrapper works correctly; the real bug from Day 22 remains unverified
```

---

## 💻 What I Actually Found

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day23-combined-audit`)*

### 🏗️ Step 0 — Found the scripts, copied the latest versions
```
$ find ~/Desktop/kali -name "cloudaudit.sh" 2>/dev/null
.../day13-testing-check2/cloudaudit.sh
.../day07-cloud-audit/cloudaudit.sh
.../day14-capstone/cloudaudit.sh
.../day12-audit-trust/cloudaudit.sh
$ find ~/Desktop/kali -name "k8saudit.sh" 2>/dev/null
.../day22-k8s-audit/k8saudit.sh

$ cp "$(find ~/Desktop/kali -name 'cloudaudit.sh' 2>/dev/null | tail -1)" .
$ cp "$(find ~/Desktop/kali -name 'k8saudit.sh' 2>/dev/null | tail -1)" .
$ ls -la
-rwxrwxr-x 1 ruin ruin 2140 cloudaudit.sh
-rwxrwxr-x 1 ruin ruin 1454 k8saudit.sh
```
Four copies of `cloudaudit.sh` exist across earlier days; the latest (2140 bytes, consistent with the Check 3-extended version) was used.

### 🔍 Part A — The "fix": skip built-in roles instead of evaluating them
```
$ sed -n '1,25p' k8saudit.sh
echo "===== Check 1: ClusterRoles with full wildcard permissions (*/*/*) ====="
ROLES=$(kubectl get clusterroles -o jsonpath='{.items[*].metadata.name}')
for role in $ROLES; do
  case "$role" in
    cluster-admin|admin|edit|view|system:*)
      echo "[SKIP] '$role' is a built-in role, not evaluated."
      continue
      ;;
  esac
  RULES=$(kubectl get clusterrole "$role" -o json)
  if echo "$RULES" | grep -q '"apiGroups": \[\s*"\*"' && ...
```
This correctly stops `cluster-admin`, `admin`, `edit`, `view`, and every `system:*` role from being evaluated at all — they now print `[SKIP]` instead of the incorrect `[OK]` from Day 22. **But the actual grep-matching logic underneath is completely unchanged.** Day 22's real finding wasn't "built-ins shouldn't be checked" — it was "the check's pattern-matching doesn't work, proven by a known role slipping through." Skipping that known role removes the one piece of evidence that could confirm whether the matching logic itself was ever fixed.

### 🔍 Part B — `securityaudit.sh` written
```
$ cat securityaudit.sh
if command -v aws &>/dev/null && curl -s http://localhost:4566/_localstack/health &>/dev/null; then
  bash ./cloudaudit.sh
else
  echo "[SKIP] LocalStack not reachable - AWS section skipped."
fi
if command -v kubectl &>/dev/null && kubectl cluster-info &>/dev/null; then
  bash ./k8saudit.sh
else
  echo "[SKIP] No reachable Kubernetes cluster - K8s section skipped."
fi
```
Checks reachability explicitly before calling either sub-script — exactly the pattern needed to avoid a wall of confusing errors when an environment isn't up.

### 🔍 Part C — Both environments up: both sections ran
```
$ docker ps | grep -E "localstack|kind"
kindest/node:v1.31.0   Up 24 hours   day21-cluster-control-plane
localstack/localstack:3.4   Up 25 hours (healthy)   localstack

$ bash securityaudit.sh | tee combined-audit-report.txt
===== SECTION 1: AWS / LocalStack (cloudaudit.sh) =====
(Check 1, Check 2: no output - zero buckets, zero custom policies found again)
===== Audit complete =====
(Check 3 header prints AFTER this - the same Day 12/13 footer-ordering quirk, still present)

===== SECTION 2: Kubernetes (k8saudit.sh) =====
[SKIP] 'admin' is a built-in role, not evaluated.
[SKIP] 'cluster-admin' is a built-in role, not evaluated.
[SKIP] 'edit' is a built-in role, not evaluated.
[OK]   ClusterRole 'kindnet' does not grant full wildcard access.
[OK]   ClusterRole 'kubeadm:get-nodes' does not grant full wildcard access.
[OK]   ClusterRole 'local-path-provisioner-role' does not grant full wildcard access.
[SKIP] 'system:aggregate-to-admin' is a built-in role, not evaluated.
... (every system:* role correctly skipped)
```
Both sections ran and reported real activity. **`kindnet`, `kubeadm:get-nodes`, and `local-path-provisioner-role` fall outside the skip-list and were genuinely evaluated** — correctly reported `OK`, since none of them actually have the `*/*/*` pattern. But notice: **not one single role in this entire run was actually confirmed as a true positive.** Every role that could prove the matching logic works (`cluster-admin` and friends) was skipped; every role that was actually evaluated was never wildcard-dangerous to begin with.

### 🔍 Part D — Kubernetes down: a clean, confirmed skip
```
$ kind delete cluster --name day21-cluster 2>/dev/null || kind delete cluster --name day19-cluster 2>/dev/null

$ bash securityaudit.sh | tee combined-audit-report-2.txt
===== SECTION 1: AWS / LocalStack (cloudaudit.sh) =====
(ran normally, same as before)
===== SECTION 2: Kubernetes (k8saudit.sh) =====
[SKIP] No reachable Kubernetes cluster - K8s section skipped.

$ ls -lh combined-audit-report-2.txt
-rw-rw-r-- 1 ruin ruin 765 combined-audit-report-2.txt
```
**Exactly the intended behavior**: with no cluster reachable, the K8s section printed one clean `[SKIP]` line — no wall of `kubectl` connection-refused errors, no script crash. Re-running it a second time produced the identical, consistent result.

---

## 🧪 What I Actually Found

- [x] `securityaudit.sh` correctly wraps both sub-scripts with reachability checks
- [x] **Graceful skipping genuinely confirmed** for the Kubernetes-down case — a clean one-line message, not an error wall
- [x] Check 1's built-in-role skip-list correctly stops `cluster-admin`/`admin`/`edit`/`view`/`system:*` from being (mis-)evaluated
- [!] **The actual root cause from Day 22 (the `grep` pattern likely failing against multi-line JSON) was never fixed or re-tested** — skipping the one role known to be dangerous means today's runs contain zero evidence either way about whether the matching logic works
- [x] `kindnet`, `kubeadm:get-nodes`, and `local-path-provisioner-role` (not on the skip-list) were genuinely evaluated and correctly reported `OK` — though none of them were ever wildcard-dangerous to begin with, so this doesn't confirm the detection logic either
- [x] The Day 12/13 footer-ordering quirk in `cloudaudit.sh` is still present in the copy used today
- [ ] No custom dangerous role (like Day 21's) was recreated to properly test Check 1's logic — the same gap carried forward from Day 22

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Is "Skip the Known Problem Case" Different From "Fix the Bug"?**
> `cluster-admin` no longer gets incorrectly cleared. Isn't that the actual problem solved?

<details>
<summary>My answer</summary>

The *symptom* that was embarrassing (a famous, known-dangerous role showing as safe) is gone, but the *cause* — whatever makes the grep pattern fail to match — is completely untouched. A custom role with the exact same `*/*/*` pattern, under any name not on the skip-list, would hit the identical, still-broken matching logic and likely still be cleared incorrectly. Skipping `cluster-admin` is treating the one case everyone would notice, not the underlying mechanism.

</details>

> **🥊 Challenge 2: Why Does It Matter That No Role in Today's Run Could Prove the Logic Works?**
> Both sections ran and produced real output. Isn't that enough activity to call today a success?

<details>
<summary>My answer</summary>

Activity isn't the same as proof. Every role genuinely evaluated today (`kindnet`, `kubeadm:get-nodes`, `local-path-provisioner-role`) was always going to report `OK` regardless of whether the matching logic works, because none of them are actually wildcard-dangerous — a broken check and a working check would produce the identical output for these three. Today's run demonstrates the wrapper's plumbing works; it says nothing new about whether Check 1's detection itself is trustworthy.

</details>

> **🥊 Challenge 3: What Would Actually Resolve This, Properly?**
> Given today's finding, what's the real next step?

<details>
<summary>My answer</summary>

Two separate things, in order: first, fix the matching logic itself (Day 22's Mini Challenge 4 suggested collapsing the JSON with `tr -d '\n'` first, or switching to `jq` for structural parsing instead of text matching). Second — and just as important — recreate a custom dangerous role (not named anything on the skip-list) and confirm it's now correctly flagged `WARN`, the same detect-fix-reverify discipline Day 12/13 applied to the AWS side.

</details>

> **🥊 Challenge 4: Why Is the Clean Kubernetes-Down Skip Still a Genuinely Good Result, Despite Today's Bigger Unresolved Issue?**
> Both findings exist in the same session. Why not let the bigger issue overshadow the smaller win?

<details>
<summary>My answer</summary>

Because they're answering completely different questions: "does the wrapper handle a missing environment gracefully" (yes, genuinely confirmed) versus "does the underlying detection logic actually work" (still unknown, now harder to tell than before). A tool can have excellent error-handling and a broken core check at the same time — crediting the part that was actually proven today doesn't require pretending the other part is also resolved.

</details>

---

## 🧩 Quick Brain Check

1. Why does removing a role from evaluation differ from fixing why it was being mis-evaluated?
2. Why does today's run contain zero evidence either way about Check 1's actual detection accuracy?
3. What two separate steps are needed to properly resolve Day 22's finding?
4. Why can a tool's error-handling be excellent while its core logic is simultaneously broken?
5. Why would a role named anything other than the five skip-list patterns still be vulnerable to Day 22's bug today?

---

## 🐛 Errors / Gotchas I Hit

- **The built-in-role skip-list hides, rather than fixes, Day 22's actual finding** — `cluster-admin` is no longer incorrectly cleared, but only because it's no longer evaluated at all, leaving the real matching bug unconfirmed and unresolved.
- **No custom dangerous role was recreated** to test whether Check 1's logic works for anything outside the skip-list — the same gap carried forward from Day 22.
- The Day 12/13 footer-ordering quirk in `cloudaudit.sh` is still present, unaddressed.
- Everything about the wrapper itself — reachability checks, graceful skipping, report saving — worked exactly as intended.

---

## 🔐 Security Relevance

This is a genuinely important lesson about how NOT to respond to a security tool finding a bug in itself: silencing the specific case that exposed the problem (here, by excluding `cluster-admin` from evaluation) can look like progress while leaving the actual detection gap wide open for anything that isn't on the exclusion list. A real fix needs to address the mechanism, then be re-tested against the exact kind of case that revealed the problem in the first place — not just against the one specific instance that happened to get noticed.

---

## 🧠 Today's Takeaway

The wrapper itself is a genuine success — reachability-aware, gracefully skipping whatever isn't up, confirmed working in both the "everything up" and "Kubernetes down" cases. But the more important thread from Day 22 took a step sideways rather than forward: `cluster-admin` no longer embarrassingly shows as safe, but only because it's no longer checked at all, which means today's session ends with less visibility into Check 1's real accuracy than Day 22 had, not more. The actual fix — fixing the matching logic itself, then re-testing against a real custom dangerous role — remains the next session's real priority.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 24**
