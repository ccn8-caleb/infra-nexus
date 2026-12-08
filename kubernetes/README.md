# Kubernetes

Reference Kubernetes configuration, checked on a throwaway [kind](https://kind.sigs.k8s.io/)
cluster in CI on every push and pull request. The clusters it targets in the clouds come from
this repository's Terraform ([`modules/aws/eks`](../modules/aws/eks/README.md), and AKS in
[`environments/bh-e2e/azure`](../environments/bh-e2e/README.md)).

| Path | What it is |
| --- | --- |
| [`apps/podinfo`](apps/podinfo/) | The reference workload: [podinfo](https://github.com/stefanprodan/podinfo), a small web service with health endpoints, as a Kustomize directory |
| [`tests/`](tests/) | Smoke tests: one Job per file, which `make kind-test` runs after the rollouts and which must complete |
| [`kind/cluster.yaml`](kind/cluster.yaml) | The test cluster: one control plane, one worker, Kubernetes 1.35, node image pinned by digest |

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
| `make k8s-check` (part of `make check`) | kubectl, kubeconform, bh | Every image pinned by digest; every app's rendered manifests and every test valid against the Kubernetes 1.35 API schemas (`bh k8s validate`: `kubeconform -strict`) |
| `make kind-test` | Docker, kind, kubectl, bh | Creates the kind cluster (or reuses it), applies every app, waits for its rollouts (`bh k8s rollout-wait`), and runs every smoke test (`bh k8s job-run`: fails as soon as a Job fails, with the failed pods' exit codes and logs) |
| `make kind-down` | Docker, kind | Deletes the cluster |

The kind targets keep their kubeconfig in `.kind/kubeconfig` (ignored by git), so they never
change `~/.kube/config` or its current context. To look at the cluster yourself:

```sh
export KUBECONFIG=$PWD/.kind/kubeconfig
kubectl -n podinfo get pods
```

## Adding an app

`apps/<name>/` with a `kustomization.yaml` whose namespace is `<name>`: the Makefile finds apps
by that file and waits for the deployments in that namespace. Pin every image by digest, give
the namespace a Pod Security level, and add a smoke test under `tests/` that reaches the app
through its Service.
