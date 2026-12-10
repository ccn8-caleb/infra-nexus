# Kubernetes

Reference Kubernetes configuration, checked on a throwaway [kind](https://kind.sigs.k8s.io/)
cluster in CI on every push and pull request. The clusters it targets in the clouds come from
this repository's Terraform ([`modules/aws/eks`](../modules/aws/eks/README.md), and AKS in
[`environments/bh-e2e/azure`](../environments/bh-e2e/README.md)).

| Path | What it is |
| --- | --- |
| [`apps/base/podinfo`](apps/base/podinfo/) | The reference workload: [podinfo](https://github.com/stefanprodan/podinfo), a small web service with health endpoints, as a Kustomize base |
| [`apps/kind`](apps/kind/), [`apps/eks`](apps/eks/), [`apps/aks`](apps/aks/) | One overlay per cluster, each with every app: what gets applied there |
| [`components/managed-cluster`](components/managed-cluster/) | Settings the EKS and AKS overlays share, as a Kustomize Component |
| [`tests/`](tests/) | Smoke tests: one Job per file, which `make kind-test` runs after the rollouts and which must complete |
| [`kind/cluster.yaml`](kind/cluster.yaml) | The test cluster: one control plane, one worker, Kubernetes 1.35, node image pinned by digest |

## Bases and overlays

The layout follows [Flux's reference repository](https://github.com/fluxcd/flux2-kustomize-helm-example):
each app's base, `apps/base/<name>/`, is what every cluster runs, and `apps/<cluster>/` is the
overlay applied to one cluster, listing every app and holding only what differs there. A GitOps
tool can then point each cluster at its own directory.

| Overlay | Applied to | What differs |
| --- | --- | --- |
| `apps/kind` | the kind test cluster ([`kind/cluster.yaml`](kind/cluster.yaml)) | nothing: the bases as they are, two replicas on the one worker |
| `apps/eks` | EKS ([`modules/aws/eks`](../modules/aws/eks/README.md)) | the managed-cluster Component |
| `apps/aks` | AKS ([`environments/bh-e2e/azure`](../environments/bh-e2e/README.md)) | the managed-cluster Component |

The **managed-cluster** Component patches every Deployment in the overlays that use it:

- **Three replicas, spread across availability zones** (`topology.kubernetes.io/zone`), next to
  the base's spread across nodes, so losing a zone leaves each app up. `ScheduleAnyway`: when the
  zones can't be balanced (a one-node test cluster, a full zone) a replica still starts.
  The constraint selects any app's pods and `matchLabelKeys` narrows it to the pod's own
  ReplicaSet, so the one patch works for any app and a rolling update's old pods don't skew
  where the new ones go.
- **Linux nodes only** (`kubernetes.io/os: linux`): a managed cluster can have Windows node pools,
  and the images are Linux ones.

Settings that really differ between the clouds, such as load balancer annotations and workload
identity, arrive with the add-ons.

`make kind-test` rolls out the EKS and AKS overlays on the kind cluster too, and smoke-tests
them, rather than only dry-running them: a server-side dry run validates a Deployment but not the
pods it will create, and an early version of the Component passed one while its pods were
rejected.

## What the workload shows

- **Restricted Pod Security.** The `podinfo` namespace enforces the
  [restricted](https://kubernetes.io/docs/concepts/security/pod-security-standards/#restricted)
  standard. The pods run as a numeric non-root user with a read-only root filesystem, no
  capabilities, no privilege escalation and the runtime's default seccomp profile. A pod
  without those settings is rejected.
- **Images pinned by digest**, so a tag that moves upstream can't change what runs. `make check`
  fails on any image without one (`bh k8s image-lint --require-digest`).
- **Rollouts that can't drop capacity:** `maxUnavailable: 0`, readiness and liveness probes on
  the app's health endpoints, and a progress deadline, so a stuck rollout fails instead of
  hanging.
- **Disruption and spread:** a PodDisruptionBudget keeps one replica up through node drains, and
  a topology spread constraint spreads replicas across nodes when there are several.
- **Requests on CPU and memory, a limit on memory only**, so the app can use idle CPU but
  can't take a node's memory.
- **No service account token** in the pods, since the app doesn't call the Kubernetes API.

## Checks

| Command | Needs | Checks |
| --- | --- | --- |
| `make k8s-check` (part of `make check`) | kubectl, kubeconform, bh | Every image pinned by digest; every base's and overlay's rendered manifests and every test valid against the Kubernetes 1.35 API schemas (`bh k8s validate`: `kubeconform -strict`) |
| `make kind-test` | Docker, kind, kubectl, bh | Creates the kind cluster (or reuses it), then for each overlay in turn (EKS's, AKS's, kind's last) applies it, waits for its rollouts (`bh k8s rollout-wait`) and runs every smoke test (`bh k8s job-run`: fails as soon as a Job fails, with the failed pods' exit codes and logs) |
| `make kind-down` | Docker, kind | Deletes the cluster |

The kind targets keep their kubeconfig in `.kind/kubeconfig` (ignored by git), so they never
change `~/.kube/config` or its current context. To look at the cluster yourself:

```sh
export KUBECONFIG=$PWD/.kind/kubeconfig
kubectl -n podinfo get pods
```

## Adding an app

`apps/base/<name>/` with a `kustomization.yaml` whose namespace is `<name>`, added to the
`resources` of every overlay (`apps/kind`, `apps/eks`, `apps/aks`). Pin every image by digest,
give the namespace a Pod Security level, and add a smoke test under `tests/` that reaches the app
through its Service. Whatever differs on one cluster goes in that cluster's overlay; whatever
several share goes in a Component under `components/`.
