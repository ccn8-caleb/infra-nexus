### Added

- **`make kind-module-test`: each module tested on its own.** On a new kind cluster, Flux
  installs the module and only the modules it needs (its `dependsOn`, followed through), and each
  must get Ready, so a module that only works because another is installed fails. `MODULE=none`
  rolls out every app's base with no module. CI runs one job per module, listed from the kind
  cluster's `modules.yaml` (`make kind-module-list`). The tests found that cert-manager waited
  for Envoy Gateway, which its module didn't say: Gateway API support is now its `gateway-api`
  component, which EKS and AKS add.
