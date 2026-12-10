# What OpenBao sets up on its first start, as its root token, which it then
# revokes (openbao.org/docs/configuration/self-init). Runs once, on empty
# storage: a change here reaches a running server only if its data is
# deleted (the PVC), with everything in it.
#
# No secrets are written here: a new KV mount takes a moment before it
# takes writes, self-init can't retry, and a request that fails leaves
# OpenBao refusing to unseal for good. Secrets are written as secrets-admin
# (the kind cluster's seed Job).

# The apps' secrets: KV version 2 at secret/, one secret per app,
# infra-nexus-<app>, whose fields are the app's settings.
initialize "secrets" {
  request "mount-kv" {
    operation = "update"
    path      = "sys/mounts/secret"
    data = {
      type    = "kv"
      options = { version = "2" }
    }
  }
}

# Signing in with a Kubernetes service account token, which OpenBao checks
# by asking the cluster (TokenReview, with its own account's token).
initialize "kubernetes-auth" {
  request "enable" {
    operation = "update"
    path      = "sys/auth/kubernetes"
    data      = { type = "kubernetes" }
  }
  request "config" {
    operation = "update"
    path      = "auth/kubernetes/config"
    data      = { kubernetes_host = "https://kubernetes.default.svc" }
  }
}

# external-secrets reads the apps' secrets, and looks up its own token (to
# check the store), and nothing else: no default policy. It signs in with
# tokens for the audience openbao only, so a token made for anything else
# can't sign in.
initialize "external-secrets" {
  request "policy" {
    operation = "update"
    path      = "sys/policies/acl/external-secrets"
    data = {
      policy = <<-EOT
        path "secret/data/infra-nexus-*" {
          capabilities = ["read"]
        }
        path "auth/token/lookup-self" {
          capabilities = ["read"]
        }
      EOT
    }
  }
  request "role" {
    operation = "update"
    path      = "auth/kubernetes/role/external-secrets"
    data = {
      bound_service_account_names      = ["external-secrets"]
      bound_service_account_namespaces = ["external-secrets"]
      audience                         = "openbao"
      token_policies                   = ["external-secrets"]
      token_no_default_policy          = true
      token_ttl                        = "10m"
      token_max_ttl                    = "1h"
    }
  }
}

# People write the apps' secrets as the secrets-admin service account
# (serviceaccounts.yaml): those secrets and their history, and nothing
# else. The default policy lets the CLI look up its own token and the
# mount's KV version.
initialize "secrets-admin" {
  request "policy" {
    operation = "update"
    path      = "sys/policies/acl/secrets-admin"
    data = {
      policy = <<-EOT
        path "secret/data/infra-nexus-*" {
          capabilities = ["create", "read", "update", "delete"]
        }
        path "secret/metadata/infra-nexus-*" {
          capabilities = ["read", "list", "delete"]
        }
        path "secret/metadata/" {
          capabilities = ["list"]
        }
      EOT
    }
  }
  request "role" {
    operation = "update"
    path      = "auth/kubernetes/role/secrets-admin"
    data = {
      bound_service_account_names      = ["secrets-admin"]
      bound_service_account_namespaces = ["openbao"]
      audience                         = "openbao"
      token_policies                   = ["secrets-admin"]
      token_ttl                        = "1h"
      token_max_ttl                    = "1h"
    }
  }
}
