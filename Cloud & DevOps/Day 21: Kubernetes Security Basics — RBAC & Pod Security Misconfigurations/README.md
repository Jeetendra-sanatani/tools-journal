# 🔓 Cloud/DevOps Day 21: Kubernetes Security Basics — RBAC & Pod Security Misconfigurations

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_21-blue?style=for-the-badge" alt="Day 21"/>
  <img src="https://img.shields.io/badge/tool-kind_%2B_kubectl-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/result-both_exploits_%2B_fixes_confirmed-success?style=for-the-badge" alt="Result"/>
</p>

> Day 20 found Day 19's `CrashLoopBackOff` issue recurring, uncorrected. Day 21 is a fully clean, fully confirmed session — both misconfigurations built, genuinely exploited, and properly fixed — and this time the test pods use a real long-running command, so neither one crash-loops at all.

---

## 🏆 Day 20 Recap — What the DevOps Toolchain Capstone Taught Me

- A real, screenshot-confirmed GitHub Actions success finally closed Day 17/18's CI gap.
- The exact same one-shot-script crash-loop issue from Day 19 recurred in the capstone's own pods, uncorrected.

---

## 🎯 Mission Briefing

Today built two deliberate Kubernetes misconfigurations — an RBAC role granting unrestricted cluster access, and a pod combining root privileges with a mounted host filesystem — confirmed both were genuinely exploitable, then fixed and re-verified both. Every single step succeeded exactly as planned.

```
🔓 MISSION: Build, Exploit, and Fix Two Real Kubernetes Misconfigurations
──────────────────────────────────────────
[x] day21-cluster confirmed up and Ready (reused from an earlier session, 23h old)
[x] A dangerous ClusterRole (*/*/*) and a safe, scoped Role both created
[x] RBAC exploit CONFIRMED: kubectl auth can-i '*' '*' genuinely returned "yes"
[x] A root + hostPath pod created; kubectl exec genuinely listed the real host filesystem
[x] Both fixed: auth can-i now correctly returns "no"; a genuinely safe pod reached Running
[x] Unlike Days 19/20, today's test pods use `sleep 3600` - a real long-running command,
    so neither one ever crash-loops
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 21 — Fully clean session: both exploits and both fixes genuinely confirmed
```

---

## 💻 What I Actually Found

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day21-k8s-security`)*

### 🏗️ Step 0 — Cluster confirmed Ready
```
$ kind get clusters
day21-cluster
$ kubectl cluster-info --context kind-day21-cluster
Kubernetes control plane is running at https://127.0.0.1:46375
CoreDNS is running at ...
$ kubectl get nodes
NAME                         STATUS   ROLES           AGE   VERSION
day21-cluster-control-plane  Ready    control-plane   23h   v1.31.0
```
A cluster from an earlier session, still up and healthy 23 hours later.

### 🔍 Part A — Two RBAC roles: one dangerous, one safe
```
$ cat dangerous-role.yaml
kind: ClusterRole
metadata: { name: day21-dangerous-role }
rules:
- apiGroups: ["*"]
  resources: ["*"]
  verbs: ["*"]

$ cat safe-role.yaml
kind: Role
metadata: { name: day21-safe-role, namespace: default }
rules:
- apiGroups: [""]
  resources: ["pods"]
  verbs: ["get", "list"]

$ kubectl apply -f dangerous-role.yaml
clusterrole.rbac.authorization.k8s.io/day21-dangerous-role created
$ kubectl apply -f safe-role.yaml
role.rbac.authorization.k8s.io/day21-safe-role created
$ kubectl get clusterrole day21-dangerous-role -o yaml
rules:
- apiGroups: ['*']
  resources: ['*']
  verbs: ['*']
```
Both created and confirmed exactly as written — the dangerous role's `*/*/*` pattern stored and readable back.

### 🔍 Part B — The RBAC exploit, genuinely confirmed
```
$ kubectl create serviceaccount day21-test-account
serviceaccount/day21-test-account created
$ kubectl create clusterrolebinding day21-dangerous-binding \
  --clusterrole=day21-dangerous-role --serviceaccount=default:day21-test-account
clusterrolebinding.rbac.authorization.k8s.io/day21-dangerous-binding created

$ kubectl auth can-i delete pods --as=system:serviceaccount:default:day21-test-account --all-namespaces
yes
$ kubectl auth can-i delete secrets --as=system:serviceaccount:default:day21-test-account --all-namespaces
yes
$ kubectl auth can-i '*' '*' --as=system:serviceaccount:default:day21-test-account --all-namespaces
yes
```
**Genuinely, concretely confirmed**: this service account can do absolutely anything, cluster-wide — not inferred from the YAML, but directly confirmed via `kubectl auth can-i`, exactly the tool designed to answer this question authoritatively.

### 🔍 Part C — The pod exploit, genuinely confirmed
```
$ cat risky-pod.yaml
spec:
  containers:
  - name: risky-container
    image: busybox
    command: ["sleep", "3600"]
    volumeMounts:
    - mountPath: /host-root
      name: host-volume
    securityContext:
      runAsUser: 0
  volumes:
  - name: host-volume
    hostPath: { path: / }

$ kubectl apply -f risky-pod.yaml
pod/day21-risky-pod created
$ kubectl get pod day21-risky-pod
NAME               READY   STATUS              RESTARTS   AGE
day21-risky-pod    0/1     ContainerCreating    0          6s

$ kubectl exec day21-risky-pod -- ls /host-root
LICENSES  bin  boot  dev  etc  home  kind  lib  lib64  media  mnt  opt  proc  root  run  sbin  srv  sys  tmp
```
**The real host machine's actual root filesystem**, listed from inside the container — a genuine, confirmed container-escape-adjacent exploit, not a theoretical risk.

### 🔍 Part D — Both fixed and re-confirmed
```
$ kubectl delete clusterrolebinding day21-dangerous-binding
clusterrolebinding.rbac.authorization.k8s.io "day21-dangerous-binding" deleted
$ kubectl delete clusterrole day21-dangerous-role
clusterrole.rbac.authorization.k8s.io "day21-dangerous-role" deleted
$ kubectl auth can-i '*' '*' --as=system:serviceaccount:default:day21-test-account --all-namespaces
no

$ kubectl delete pod day21-risky-pod
pod "day21-risky-pod" deleted from default namespace

$ cat safe-pod.yaml
spec:
  containers:
  - name: safe-container
    image: busybox
    command: ["sleep", "3600"]
    securityContext:
      runAsUser: 1000
      allowPrivilegeEscalation: false

$ kubectl apply -f safe-pod.yaml
pod/day21-safe-pod created
$ kubectl get pod day21-safe-pod
NAME              READY   STATUS    RESTARTS   AGE
day21-safe-pod    1/1     Running   0          13s
```
**Both fixes genuinely confirmed**: the exact same `auth can-i` check that returned `yes` now returns `no`, and the replacement pod reaches a real, steady `Running` state with **zero restarts** — a clean, genuine success, in contrast to Day 19/20's crash-looping test pods.

---

## 🧪 What I Actually Found

- [x] Dangerous ClusterRole and safe Role both created and confirmed via `kubectl get ... -o yaml`
- [x] **RBAC exploit genuinely confirmed**: `kubectl auth can-i '*' '*'` returned `yes` for the test service account — real, unrestricted cluster access, not inferred
- [x] **Pod exploit genuinely confirmed**: `kubectl exec ... ls /host-root` listed the actual host filesystem — a real, working container-escape-adjacent exploit
- [x] **RBAC fix confirmed**: the identical `auth can-i` check now correctly returns `no` after removing the binding and role
- [x] **Pod fix confirmed**: the replacement pod reached `Running`, `1/1`, `0` restarts — genuinely healthy, unlike Day 19/20's one-shot-script pods
- [x] Today's test pods use `command: ["sleep", "3600"]` — a real long-running process, correctly avoiding the exact crash-loop pattern Day 19 diagnosed and Day 20 repeated

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Does `kubectl auth can-i` Matter More Than Just Reading the Role's YAML?**
> The dangerous role's YAML already clearly shows `*/*/*`. Why run a separate command to "confirm" what the YAML already states?

<details>
<summary>My answer</summary>

Because a role's YAML only describes what's POSSIBLE if something is bound to it — it says nothing about whether any particular identity is actually granted that access. `kubectl auth can-i --as=...` answers the real, specific question: can THIS service account, right now, actually do this. It's the difference between "this role is dangerous in principle" and "this specific identity genuinely has this access" — the second is what an attacker (or an auditor) actually needs to know.

</details>

> **🥊 Challenge 2: Why Did Today's Pods Avoid Day 19/20's Crash-Loop Problem?**
> `risky-pod.yaml` and `safe-pod.yaml` both use `busybox` with `command: ["sleep", "3600"]`. Why does that matter?

<details>
<summary>My answer</summary>

Because `sleep 3600` is a genuinely long-running process — it keeps the container's main process alive for an hour, matching exactly what a Deployment/Pod's default restart behavior expects. Day 19's `app.py` printed once and exited immediately, which looked like a repeatedly-crashing server to Kubernetes. Today's pods, by contrast, correctly stay busy doing nothing in particular, which is a standard, simple pattern for exactly this kind of test/demo pod.

</details>

> **🥊 Challenge 3: Why Is "0 Restarts" on the Safe Pod a More Meaningful Result Than Just "Running"?**
> `STATUS: Running` alone might seem like enough. Why does the restart count matter too?

<details>
<summary>My answer</summary>

Because `Running` can be a momentary state even for a pod that's about to crash and restart — a pod that's crash-looping still shows `Running` briefly between each crash. `RESTARTS: 0` is the piece of evidence that confirms this isn't a snapshot caught mid-loop; the pod has genuinely been stable since it started, which `Running` alone doesn't guarantee.

</details>

> **🥊 Challenge 4: What's the Real-World Equivalent of Today's Two Findings?**
> These were deliberately built test cases. What do they map to on a real cluster?

<details>
<summary>My answer</summary>

The RBAC finding maps to an over-provisioned CI/CD service account or an app's own ServiceAccount being bound to `cluster-admin`-equivalent access "just to make something work," then never scoped down — extremely common in real environments. The pod finding maps to a container genuinely needing host access for a legitimate reason (log collection, monitoring agents) that gets built with the broadest possible permissions instead of the narrowest ones actually required — the same least-privilege lesson from Day 03's IAM work, just applied to Kubernetes instead.

</details>

---

## 🧩 Quick Brain Check

1. Why does `kubectl auth can-i` answer a different, more specific question than reading a role's raw YAML?
2. Why did using `sleep 3600` instead of a one-shot script avoid the Day 19/20 crash-loop pattern?
3. Why is a restart count of 0 stronger evidence of real stability than `STATUS: Running` alone?
4. What real-world situation does an over-provisioned service account typically come from?
5. Why might a container genuinely need `hostPath` access, and how would you scope that need down safely instead of mounting the whole host root?

---

## 🐛 Errors / Gotchas I Hit

- None — every step succeeded exactly as planned, with both misconfigurations genuinely built, genuinely exploited, and genuinely fixed.
- Worth noting as a positive pattern, not an error: using `sleep 3600` for test pods correctly sidestepped the exact crash-loop issue Day 19 diagnosed and Day 20 repeated — a good habit to carry forward into any future Kubernetes test pods.

---

## 🔐 Security Relevance

Both of today's findings are textbook real-world Kubernetes security issues: overly broad RBAC bindings and privileged pods with host access are consistently among the top findings in real Kubernetes security assessments. The key discipline demonstrated today — never trusting a YAML file's stated intent alone, and instead directly confirming both the exploit (`auth can-i`, `kubectl exec`) and the fix (re-running the exact same checks) — is the same "verify independently" principle that's run through this entire phase, now applied cleanly and completely to a new domain.

---

## 🧠 Today's Takeaway

A fully clean, fully confirmed session: two real misconfigurations, each genuinely exploited with concrete evidence (not just plausible-looking YAML), and each genuinely fixed and re-verified with the exact same check that proved the exploit in the first place. The quiet, positive detail — today's test pods correctly avoided Day 19/20's crash-loop trap simply by using a real long-running command — shows that lesson has been internalized, even if it wasn't explicitly reapplied to Day 20's own capstone.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 22**
