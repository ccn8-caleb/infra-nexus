### Added

- **`kubernetes/infrastructure`: Envoy Gateway and a public Gateway.** Flux installs
  [Envoy Gateway](https://gateway.envoyproxy.io/) v1.10.1 from its Helm chart (pinned by digest,
  CRDs replaced on every upgrade), then a Gateway API `Gateway` with an HTTP listener on port 80
  behind a public load balancer: a Network Load Balancer on EKS, the Standard Load Balancer on
  AKS. Only namespaces labelled `infra-nexus/gateway: public` can route through it.
- **`kubernetes/apps/base/podinfo`: exposed through the Gateway** with an `HTTPRoute`, smoke-tested
  through the Envoy proxies on kind.

### Changed

- **`kubernetes/clusters/<cluster>`: infrastructure first.** Flux installs the controllers, then
  their configuration, then the apps (`infrastructure.yaml`, `apps.yaml` depends on it), and
  `flux-system` now includes helm-controller. A cluster already running Flux picks it all up from
  the release that brings it.
