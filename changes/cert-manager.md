### Added

- **`kubernetes/infrastructure`: cert-manager and HTTPS on the public Gateway.** Flux installs
  [cert-manager](https://cert-manager.io/) v1.21.3 from its Helm chart (pinned by digest, images
  pinned, Gateway API support on). The Gateway gets an HTTPS listener on port 443 with a
  certificate cert-manager renews, from each cluster's own CA until there's a public hostname.
  `letsencrypt-staging` and `letsencrypt` ClusterIssuers (HTTP-01 through the Gateway) are ready
  on EKS and AKS for when there is one: `kubernetes/README.md` shows the patch.

### Changed

- **`kubernetes/infrastructure/configs`: plain HTTP redirects to HTTPS** (301) on every cluster,
  and podinfo's `HTTPRoute` moves to the HTTPS listener. **Breaking:** anything calling the
  Gateway over `http://` now gets a redirect to `https://`, with a certificate from the cluster's
  CA that clients outside the cluster don't trust yet.
