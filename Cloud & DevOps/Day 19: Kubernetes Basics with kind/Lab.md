# 🧪 Lab Sheet — Cloud/DevOps Day 19: Kubernetes Basics with `kind`

Run these yourself. Take a screenshot at each marked point. Once done, send me the output/screenshots and I'll build the final `README.md` from your real results.

> ☸️ **Building on Day 16:** Compose manages multiple containers on ONE machine. Kubernetes manages containers across a whole CLUSTER, with automatic restarts, scaling, and self-healing. Today uses `kind` (Kubernetes IN Docker) to run a real, small cluster entirely inside Docker containers already on this machine — no cloud account, no extra VM.

---

## Step 0: Install `kind` and `kubectl`, create a cluster

```bash
which kind || (curl -Lo ./kind https://kind.sigs.k8s.io/dl/v0.24.0/kind-linux-amd64 && chmod +x ./kind && sudo mv ./kind /usr/local/bin/kind)
which kubectl || sudo apt install -y kubectl

kind create cluster --name day19-cluster
kubectl cluster-info --context kind-day19-cluster
kubectl get nodes
```
📸 Screenshot: `01-kind-cluster-created.png`

**Note down:**
- What does `kubectl get nodes` show — how many nodes does this small cluster have, and what's its status?
- Run `docker ps | grep day19-cluster` — what does this reveal about how `kind` actually implements a "node"?

---

## Part A: deploy your Day 15 app into the cluster

```bash
mkdir -p ~/Desktop/kali/day19-k8s && cd ~/Desktop/kali/day19-k8s
cp ~/Desktop/kali/day15-docker/app.py . 2>/dev/null
cp ~/Desktop/kali/day15-docker/Dockerfile . 2>/dev/null

docker build -t day19-app:latest .
kind load docker-image day19-app:latest --name day19-cluster
```
📸 Screenshot: `02-image-loaded-into-kind.png`

**Note down:**
- Why does the image need to be explicitly `kind load`-ed into the cluster — why can't Kubernetes just use the image already sitting in your local Docker?

---

## Part B: write a Deployment, apply it, watch pods come up

```bash
cat > deployment.yaml << 'YAMLEOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: day19-app
spec:
  replicas: 3
  selector:
    matchLabels:
      app: day19-app
  template:
    metadata:
      labels:
        app: day19-app
    spec:
      containers:
      - name: day19-app
        image: day19-app:latest
        imagePullPolicy: Never
YAMLEOF

kubectl apply -f deployment.yaml
kubectl get deployments
kubectl get pods -o wide
```
📸 Screenshot: `03-deployment-applied.png`

**Note down:**
- How many pods came up? Does that match the `replicas` count in `deployment.yaml`?
- What does `imagePullPolicy: Never` do, and why is it necessary here specifically (hint: where did the image actually come from)?

---

## Part C: kill a pod, watch Kubernetes self-heal

```bash
kubectl get pods -o wide
POD_NAME=$(kubectl get pods -l app=day19-app -o jsonpath='{.items[0].metadata.name}')
kubectl delete pod "$POD_NAME"

sleep 3
kubectl get pods -o wide
```
📸 Screenshot: `04-self-healing.png`

**Note down:**
- After deleting one pod, did the replica count return to the original number automatically? What created the new pod, and why?
- Compare this to Day 15: if you `docker rm`'d a plain container, would anything bring it back on its own?

---

## Part D: check logs, then clean up

```bash
kubectl logs "$POD_NAME" 2>/dev/null || kubectl logs -l app=day19-app --tail=5

kubectl delete -f deployment.yaml
kubectl get pods
kind delete cluster --name day19-cluster
docker ps | grep day19-cluster
```
📸 Screenshot: `05-k8s-cleanup.png`

**Note down:**
- Did `kubectl delete -f deployment.yaml` remove all the pods at once, the same way one `docker compose down` removed Day 16's containers?
- Did `kind delete cluster` also remove the underlying Docker container(s) that represented the "node" from Step 0?

---

## When you're done

Send me:
1. The 5 screenshots (or paste the raw terminal text)
2. Your answers to the "note down" questions above
3. Anything that errored, looked weird, or didn't match what you expected

I'll turn this into the final `README.md` and help you write `notes.txt`.
