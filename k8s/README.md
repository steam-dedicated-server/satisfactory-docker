# Kubernetes deployment

Production-ready manifests for running one Satisfactory dedicated server
on a single Kubernetes node.

## Prerequisites

- A node with at least **4 vCPU / 16 GB RAM / 40 GB free disk** (UE5 game)
- Public IPv4 reachable from the internet (the Deployment uses `hostNetwork: true`)
- `kubectl` configured against the target cluster
- Optional: `kustomize` (or just use `kubectl apply -k`)

## Bundle contents

| File | Purpose |
|---|---|
| [`pvc.yaml`](pvc.yaml) | 25 Gi persistent volume for game files + saves + backups |
| [`install-job.yaml`](install-job.yaml) | One-shot Job that runs `steamcmd app_update` |
| [`deployment.yaml`](deployment.yaml) | The actual game server (replicas: 1, Recreate) |
| [`backup-cronjob.yaml`](backup-cronjob.yaml) | Daily 04:00 UTC `tar.gz` of `FactoryGame/Saved/` |
| [`secret.example.yaml`](secret.example.yaml) | Template for the per-server config Secret |
| [`kustomization.yaml`](kustomization.yaml) | Glue for `kubectl apply -k k8s/` |

## Deploy

```bash
# 1. Create the namespace (kept out of the kustomize bundle so the
#    same manifests work with whatever namespace policy you prefer).
kubectl create namespace satisfactory

# 2. Render and apply the Secret with your branch / ports / max players.
#    secret.yaml is git-ignored — don't commit it.
cp k8s/secret.example.yaml k8s/secret.yaml
$EDITOR k8s/secret.yaml
kubectl -n satisfactory apply -f k8s/secret.yaml

# 3. Apply the rest of the bundle (PVC, install Job, Deployment, CronJob).
kubectl -n satisfactory apply -k k8s/

# 4. Watch the install Job finish before the Deployment becomes ready.
kubectl -n satisfactory logs -f job/satisfactory-install
kubectl -n satisfactory get pods -w
```

The Deployment uses `hostNetwork: true`, so the game port (7777/udp+tcp)
and reliable port (7778/tcp) come straight off the node's IP. Open those
on any firewall in front of the node.

## Day 2

```bash
# Tail server logs
kubectl -n satisfactory logs -f deploy/satisfactory-server

# Trigger a manual update (re-runs the same install Job)
kubectl -n satisfactory delete job satisfactory-install --ignore-not-found
kubectl -n satisfactory apply -f k8s/install-job.yaml

# Trigger a manual backup outside the daily schedule
kubectl -n satisfactory create job --from=cronjob/satisfactory-backup \
  satisfactory-backup-manual

# Drop into a shell on the running pod
kubectl -n satisfactory exec -it deploy/satisfactory-server -- bash
```

## Switching to the experimental branch

Edit the Secret and bounce the Deployment + install Job:

```bash
kubectl -n satisfactory patch secret satisfactory-config \
  -p '{"stringData":{"BRANCH":"experimental"}}'

# Re-run the install so steamcmd downloads the experimental depot
kubectl -n satisfactory delete job satisfactory-install --ignore-not-found
kubectl -n satisfactory apply -f k8s/install-job.yaml

# Once the install Job is Complete, restart the server pod
kubectl -n satisfactory rollout restart deploy/satisfactory-server
```

## Customising for multiple realms

Each realm needs its own PVC + Deployment + Job + ports + Secret. Common
pattern: copy this bundle per realm, edit the resource names and
`hostPort` numbers (e.g. 7779/7780 for a second server), and pin each
Deployment to a specific node via `nodeSelector: { satisfactory: <name> }`.
Note: each Satisfactory server wants 12–16 GB RAM, so plan node capacity
accordingly.

## Teardown

```bash
kubectl -n satisfactory delete -k k8s/
kubectl -n satisfactory delete secret satisfactory-config
kubectl delete namespace satisfactory
```

The PVC will go away with the namespace — including your save data.
Run `sat backup` (via the CronJob or `kubectl create job --from=...`)
first and copy the tarball off the volume if you want to keep it.
