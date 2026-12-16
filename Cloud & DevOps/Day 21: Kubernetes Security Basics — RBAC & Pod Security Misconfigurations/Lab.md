# 🧪 Lab Sheet — Cloud/DevOps Day 21: Kubernetes Security Basics — RBAC & Pod Security Misconfigurations

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> 🔐 **Same pattern as the AWS side (Days 05/07/12/13):** build a known misconfiguration on purpose, confirm it's actually exploitable, then fix it and confirm the fix. Today's misconfigurations are specific to Kubernetes — an overly-permissive RBAC role, and a pod running as root with a mounted host path.

---

## Step 0: Confirm the cluster is up

```bash
kind get clusters
kubectl cluster-info --context kind-day19-cluster 2>/dev/null || kind create cluster --name day21-cluster
kubectl get nodes
```
📸 Screenshot: `01-k8s-security-setup.png`

**Note down:**
- Which cluster did you end up using — an existing one from Day 19, or a fresh one?

---

## Part A: the misconfiguration — an overly-permissive RBAC Role

```bash
cat > dangerous-role.yaml << 'YAMLEOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: day21-dangerous-role
rules:
- apiGroups: ["*"]
  resources: ["*"]
  verbs: ["*"]
YAMLEOF

cat > safe-role.yaml << 'YAMLEOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: day21-safe-role
  namespace: default
rules:
- apiGroups: [""]
  resources: ["pods"]
  verbs: ["get", "list"]
YAMLEOF

kubectl apply -f dangerous-role.yaml
kubectl apply -f safe-role.yaml
kubectl get clusterrole day21-dangerous-role -o yaml
```
📸 Screenshot: `02-rbac-roles-created.png`

**Note down:**
- In plain words, what can anyone bound to `day21-dangerous-role` do, across the ENTIRE cluster? (Hint: `apiGroups: ["*"], resources: ["*"], verbs: ["*"]` — read it like a sentence.)
- Why is this exact pattern (`*`/`*`/`*`) the RBAC equivalent of Day 03's `"Action": "s3:*", "Resource": "*"` IAM policy?

---

## Part B: confirm it's actually dangerous with `kubectl auth can-i`

```bash
kubectl create serviceaccount day21-test-account
kubectl create clusterrolebinding day21-dangerous-binding \
  --clusterrole=day21-dangerous-role --serviceaccount=default:day21-test-account

kubectl auth can-i delete pods --as=system:serviceaccount:default:day21-test-account --all-namespaces
kubectl auth can-i delete secrets --as=system:serviceaccount:default:day21-test-account --all-namespaces
kubectl auth can-i '*' '*' --as=system:serviceaccount:default:day21-test-account --all-namespaces
```
📸 Screenshot: `03-rbac-exploit-confirmed.png`

**Note down:**
- What did `kubectl auth can-i '*' '*'` actually confirm — is this service account's access genuinely unrestricted across the whole cluster?
- A real attacker who compromised a single pod running with this service account — what could they do, concretely?

---

## Part C: a second misconfiguration — a pod running as root with a host path mounted

```bash
cat > risky-pod.yaml << 'YAMLEOF'
apiVersion: v1
kind: Pod
metadata:
  name: day21-risky-pod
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
    hostPath:
      path: /
YAMLEOF
kubectl apply -f risky-pod.yaml
kubectl get pod day21-risky-pod

kubectl exec day21-risky-pod -- ls /host-root
```
📸 Screenshot: `04-risky-pod-exploit.png`

**Note down:**
- Did `ls /host-root` actually show the real host machine's root filesystem from inside the container?
- Combine this with `runAsUser: 0` (root) — what could this pod do to the underlying node if it were actually compromised?

---

## Part D: fix both, confirm the fixes

```bash
kubectl delete clusterrolebinding day21-dangerous-binding
kubectl delete clusterrole day21-dangerous-role
kubectl auth can-i '*' '*' --as=system:serviceaccount:default:day21-test-account --all-namespaces

kubectl delete pod day21-risky-pod

cat > safe-pod.yaml << 'YAMLEOF'
apiVersion: v1
kind: Pod
metadata:
  name: day21-safe-pod
spec:
  containers:
  - name: safe-container
    image: busybox
    command: ["sleep", "3600"]
    securityContext:
      runAsUser: 1000
      allowPrivilegeEscalation: false
YAMLEOF
kubectl apply -f safe-pod.yaml
kubectl get pod day21-safe-pod
```
📸 Screenshot: `05-k8s-fixes-confirmed.png`

**Note down:**
- After removing the binding/role, what did `kubectl auth can-i` show this time?
- What's actually different about `safe-pod.yaml` compared to `risky-pod.yaml` — list every change?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
