# The kind cluster's secrets, written on OpenBao's first start, after the
# module's init.hcl. Not secret: kind is a test cluster.
initialize "seed" {
  request "podinfo" {
    operation = "update"
    path      = "secret/data/infra-nexus-podinfo"
    data = {
      data = {
        PODINFO_UI_MESSAGE = "Hello from the kind cluster's OpenBao, through external-secrets"
      }
    }
  }
}
