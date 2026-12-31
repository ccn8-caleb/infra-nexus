### Fixed

- **`environments/bh-e2e/azure`: Container Apps start from an image in Microsoft's registry,**
  `mcr.microsoft.com/k8se/quickstart`, until the first deploy. The one from ECR Public could hit that
  registry's rate limit, which failed `terraform apply`.
