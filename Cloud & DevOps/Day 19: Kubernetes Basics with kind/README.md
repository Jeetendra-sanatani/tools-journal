# ☸️ Cloud/DevOps Day 19: Kubernetes Basics with `kind`

<p align="center">
  <img src="https://img.shields.io/badge/cloud--devops-day_19-blue?style=for-the-badge" alt="Day 19"/>
  <img src="https://img.shields.io/badge/tool-kind_v0.24_%2B_k8s_v1.31.0-orange?style=for-the-badge" alt="Tool"/>
  <img src="https://img.shields.io/badge/level-intermediate-yellow?style=for-the-badge" alt="Level"/>
  <img src="https://img.shields.io/badge/finding-crashloopbackoff-critical?style=for-the-badge" alt="Finding"/>
</p>

> Day 18 closed a real CI gap. Day 19's real lesson showed up almost by accident: reusing Day 15's one-shot script inside a Kubernetes Deployment produced `CrashLoopBackOff` on all three pods — a genuinely useful, very real Kubernetes gotcha, not a mistake to hide.

---

## 🏆 Day 18 Recap — What Verifying the CI Run Taught Me

- The real reason Day 17's workflow never ran: it wasn't sitting at the actual repository root.
- Once fixed, the pipeline correctly showed both a real failure (deliberate break) and a real recovery (revert).

---

## 🎯 Mission Briefing

Today's goal was a small `kind` cluster, a Deployment with 3 replicas, and a self-healing demo. The cluster and the deployment mechanics all worked exactly as intended — but the actual workload never reached a healthy steady state, because of a mismatch between what Day 15's app does and what a Kubernetes Deployment expects.

```
☸️ MISSION: A Real kind Cluster, a Deployment, and Proven Self-Healing
──────────────────────────────────────────
[x] Docker, kind, kubectl all confirmed; cluster created and confirmed Ready (v1.31.0)
[x] Day 15's app.py/Dockerfile reused cleanly, image built and loaded into the cluster
[x] deployment.yaml applied with 3 replicas
[!] None of the 3 pods ever reached a healthy "Running" steady state - all cycled through
    CrashLoopBackOff or Completed, because the app is a one-shot script, not a server
[x] Self-healing CONFIRMED: deleting one pod produced an immediate replacement, keeping
    the count at 3 - though the replacement crash-loops too, for the same underlying reason
[x] Logs read successfully (via a label-selector fallback); full cleanup confirmed
──────────────────────────────────────────
STATUS: Cloud/DevOps Day 19 — Cluster mechanics fully proven; workload itself was the wrong kind of app
```

---

## 💻 What I Actually Found

*(Machine: Kali Linux, user `ruin`, working in `~/Desktop/kali/day19-k8s`)*

### 🏗️ Step 0 — Cluster confirmed Ready
```
$ docker --version
Docker version 28.5.2+dfsg4
$ which kind || ...
/usr/local/bin/kind
$ which kubectl || ...
/usr/bin/kubectl
$ kubectl cluster-info --context kind-day19-cluster
Kubernetes control plane is running at https://127.0.0.1:40693
CoreDNS is running at https://127.0.0.1:40693/api/v1/namespaces/kube-system/services/kube-dns:dns/proxy
$ kubectl get nodes
NAME                         STATUS   ROLES           AGE   VERSION
day19-cluster-control-plane  Ready    control-plane   89s   v1.31.0
```
Cluster confirmed up and healthy. **Note:** the specific `docker ps | grep day19-cluster` check (to directly see how `kind` implements this node as a container) wasn't captured while the cluster was actually running — only before creation and after deletion, both showing no such container, as expected either side of its lifetime.

### 🔍 Part A — Day 15's app reused, image built and loaded
```
$ cp /home/ruin/Desktop/kali/day15-docker/app.py .
$ cp /home/ruin/Desktop/kali/day15-docker/Dockerfile .
$ ls -l app.py Dockerfile
-rw-rw-r-- 1 ruin ruin 97 app.py
-rw-rw-r-- 1 ruin ruin 74 Dockerfile

$ docker build -t day19-app:latest .
[+] Building 1.7s (8/8) FINISHED
CACHED [2/3] WORKDIR /app
CACHED [3/3] COPY app.py .
=> naming to docker.io/library/day19-app:latest

$ kind load docker-image day19-app:latest --name day19-cluster
Image: "day19-app:latest" with ID "sha256:91d50af8..." not yet present on node "day19-cluster-control-plane", loading ...
```
Clean reuse of Day 15's exact files — same cached layers, same 119MB-class image.

### 🔍 Part B — Deployment applied, but nothing stayed "Running"
```
$ cat deployment.yaml
spec:
  replicas: 3
  template:
    spec:
      containers:
      - name: day19-app
        image: day19-app:latest
        imagePullPolicy: Never

$ kubectl apply -f deployment.yaml
deployment.apps/day19-app created

$ kubectl get pods -o wide
NAME                         READY   STATUS             RESTARTS   AGE
day19-app-94779c5f5-mkcth    0/1     CrashLoopBackOff    1 (5s ago) 6s
day19-app-94779c5f5-pgtx8    0/1     Completed           1 (5s ago) 6s
day19-app-94779c5f5-t6s8d    0/1     Completed           1 (5s ago) 6s
```
**This is the real finding**: right from the first moment, none of the 3 pods show `Running`. This is expected, once understood: Day 15's `app.py` prints one line and **exits** — exactly the one-shot behavior Day 15 itself documented. But a Kubernetes Deployment's default `restartPolicy` is `Always`, meaning Kubernetes keeps trying to restart a container whose process keeps finishing — which is precisely what produces the `CrashLoopBackOff`/`Completed` cycling seen here.

```
$ kubectl get pods -o wide   # a little later
day19-app-94779c5f5-mkcth    0/1   Completed         4 (65s ago)   108s
day19-app-94779c5f5-pgtx8    0/1   CrashLoopBackOff   4 (25s ago)   108s
day19-app-94779c5f5-t6s8d    0/1   CrashLoopBackOff   4 (15s ago)   108s
```
The restart counts climbing (now at 4 each) over time confirms this isn't a one-off start-up blip — it's a genuine, ongoing crash loop for the entire time the deployment existed.

### 🔍 Part C — Self-healing confirmed — but it heals into another crash loop
```
$ POD_NAME=$(kubectl get pods -l app=day19-app -o jsonpath='{.items[0].metadata.name}')
$ kubectl delete pod "$POD_NAME"
pod "day19-app-94779c5f5-mkcth" deleted

$ sleep 3
$ kubectl get pods -o wide
day19-app-94779c5f5-8vcrh    0/1   Completed         1 (14s ago)   15s
day19-app-94779c5f5-pgtx8    0/1   CrashLoopBackOff   4 (46s ago)   2m9s
day19-app-94779c5f5-t6s8d    0/1   CrashLoopBackOff   4 (36s ago)   2m9s
```
**Self-healing genuinely worked**: deleting `mkcth` immediately produced a brand-new pod, `8vcrh`, keeping the replica count at exactly 3 — real, correct Deployment controller behavior. The honest caveat: the replacement pod crash-loops too, for the same root cause as the others — self-healing restored the *count*, not a *healthy* workload, because the underlying app was never designed to run inside this kind of container in the first place.

### 🔍 Part D — Logs read, full cleanup confirmed
```
$ kubectl logs "$POD_NAME" 2>/dev/null || kubectl logs -l app=day19-app --tail=5
Hello from inside a container! Current time: 2026-12-15 07:23:02.064240
Hello from inside a container! Current time: 2026-12-15 07:23:15.066459
Hello from inside a container! Current time: 2026-12-15 07:23:21.051605
```
The direct single-pod lookup needed the label-selector fallback, but the real log output — the same message from Day 15, now timestamped from inside the cluster — came through correctly, once per crash-loop cycle.

```
$ kubectl delete -f deployment.yaml
deployment.apps "day19-app" deleted
$ kubectl get pods
No resources found in default namespace.
$ kind delete cluster --name day19-cluster
Deleting cluster "day19-cluster" ...
Deleted nodes: ["day19-cluster-control-plane"]
$ docker ps | grep day19-cluster
(nothing)
```
Full teardown confirmed independently: pods gone, cluster deleted, and the underlying Docker container for the node confirmed gone too.

---

## 🧪 What I Actually Found

- [x] `kind` cluster created and confirmed `Ready` (Kubernetes v1.31.0)
- [x] Day 15's exact `app.py`/`Dockerfile` reused, image built and loaded into the cluster cleanly
- [x] `deployment.yaml` applied with 3 replicas as specified
- [!] **None of the 3 pods ever reached a healthy `Running` state** — all cycled through `CrashLoopBackOff`/`Completed`, because a one-shot script conflicts with a Deployment's default `restartPolicy: Always`
- [x] **Self-healing genuinely confirmed**: deleting a pod produced an immediate replacement, maintaining the replica count — a real, correct demonstration of the underlying mechanism, even though the replacement pod has the same root problem
- [x] Logs correctly read (via a label-selector fallback), showing the real app output from inside the cluster
- [x] Full teardown confirmed independently: pods, deployment, cluster, and underlying Docker container all gone
- [ ] The specific `docker ps | grep day19-cluster` check, while the cluster was actually running, wasn't captured this session

---

## 🎯 Mini Challenges

> **🥊 Challenge 1: Why Does a Deployment Fight Against a One-Shot Script Like This?**
> `app.py` printing once and exiting worked perfectly as a plain `docker run` on Day 15. Why does the exact same image misbehave here?

<details>
<summary>My answer</summary>

Because a Deployment's whole job is to keep a specified number of **continuously running** replicas alive — its default `restartPolicy: Always` assumes the container's main process is supposed to keep running indefinitely (like a web server), and treats any exit, even a clean one, as something to restart. A script that finishes on purpose looks, from Kubernetes' point of view, exactly like a crashed server that needs restarting — repeatedly, with increasing backoff delays, which is exactly what `CrashLoopBackOff` is.

</details>

> **🥊 Challenge 2: Is "Self-Healing" Still a Meaningful Result Here, Given the Replacement Pod Also Crash-Loops?**
> The replacement pod isn't actually healthy either. Does that undermine the self-healing demonstration?

<details>
<summary>My answer</summary>

No — it actually isolates the two separate things cleanly. The replica-count mechanism (notice a pod is gone, create a new one to restore the desired count) worked correctly and instantly, which is the actual thing Part C set out to demonstrate. Whether that NEW pod then runs successfully is a completely separate concern (the app itself), and conflating the two would hide a genuinely clean proof of the self-healing mechanism behind an unrelated application design issue.

</details>

> **🥊 Challenge 3: What Would Need to Change in `app.py` for This Deployment to Actually Reach a Healthy `Running` State?**
> The YAML itself is correct for what it's trying to do. What's the actual fix?

<details>
<summary>My answer</summary>

The application needs to be a long-running process — something like Day 16's Flask web server (`flask run`), which keeps listening indefinitely rather than printing one line and exiting. Nothing in `deployment.yaml` needs to change; swapping in Day 16's style of app instead of Day 15's would immediately resolve the crash-looping, since the container's main process would then genuinely keep running the way a Deployment expects.

</details>

> **🥊 Challenge 4: Why Report This as a Real Finding Instead of Just Quietly Using a Different App for the Lab?**
> It would have been easy to swap in a working app and get a clean "everything passed" result. Why keep the crash-loop in the writeup?

<details>
<summary>My answer</summary>

Because the crash-loop IS the lesson — it's a concrete, real demonstration of exactly how Kubernetes' expectations differ from a plain Docker container's, which is more educational than a clean pass would have been. This matches the whole project's established pattern (Day 05, Day 08, Day 17/18): an unexpected result, investigated and explained honestly, teaches more than a result engineered to look smooth.

</details>

---

## 🧩 Quick Brain Check

1. Why does a script that works fine with `docker run` end up in `CrashLoopBackOff` inside a Deployment?
2. Why is the self-healing mechanism still correctly proven even though the replacement pod has the same problem?
3. What's the minimal change needed to make this Deployment reach a healthy steady state?
4. Why does keeping an "unexpected" result in the writeup teach more than swapping in a working example?
5. Why does `kubectl get pods` needing `-l app=...` as a fallback for `kubectl logs` matter for understanding pod naming?

---

## 🐛 Errors / Gotchas I Hit

- **All 3 pods cycled through `CrashLoopBackOff`/`Completed`, never reaching `Running`** — because Day 15's one-shot script conflicts with a Deployment's default `restartPolicy: Always`. The real, root-cause explanation, not a bug in the YAML.
- **Self-healing worked correctly on the mechanism level** (a deleted pod was immediately replaced, keeping the count at 3), even though the replacement inherited the same underlying problem.
- **The specific `docker ps | grep day19-cluster` check while the cluster was running** wasn't captured — only before creation and after deletion, both showing no container, as expected.
- Everything else — cluster creation, image build/load, deployment apply, logs, and full teardown — worked exactly as intended.

---

## 🔐 Security Relevance

Understanding *why* a pod enters `CrashLoopBackOff` rather than just restarting it and hoping it resolves is a real operational security skill — a crash-looping pod can be a sign of something more serious than a bad image (a misconfigured secret, a failed health check masking a deeper issue, or an attacker's payload crashing on startup). Today's root-cause investigation — checking the actual restart counts and understanding `restartPolicy`'s role — is the same diagnostic discipline needed to tell "boring app bug" apart from "something worth investigating further" on a real cluster.

---

## 🧠 Today's Takeaway

The Kubernetes mechanics themselves — cluster creation, image loading, Deployment management, and self-healing — all worked exactly as designed and were genuinely proven, not just assumed. The real lesson came from an honest surprise: reusing Day 15's one-shot script produced a textbook `CrashLoopBackOff`, a direct, concrete demonstration of the mismatch between "a script that runs once" and "a Deployment that expects a server." Keeping that result in the writeup, rather than quietly fixing it away, is exactly the kind of honest documentation this whole project has been built around.

---

⬅️ [Back to Cloud/DevOps index](../README.md) | ➡️ Next up: **Cloud/DevOps Day 20**
