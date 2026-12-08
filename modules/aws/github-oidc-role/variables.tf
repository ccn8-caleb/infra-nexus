variable "role_name" {
  description = "Name of the IAM role."
  type        = string
}

variable "subjects" {
  description = "GitHub OIDC token subjects allowed to assume the role, such as repo:OWNER/REPO:environment:NAME or repo:OWNER/REPO:ref:refs/heads/master. Matched exactly."
  type        = list(string)
  validation {
    condition     = length(var.subjects) > 0 && alltrue([for s in var.subjects : can(regex("^repo:[^/:*]+/[^/:*]+:.+$", s)) && !strcontains(s, "*")])
    error_message = "subjects needs at least one subject of the form repo:OWNER/REPO:..., without wildcards."
  }
}

variable "managed_policy_arns" {
  description = "Managed policies to attach to the role. Attach inline policies to the role_name output instead."
  type        = list(string)
  default     = []
}

variable "extra_trusted_arns" {
  description = "Other AWS principals (users or roles) that may assume the role with sts:AssumeRole."
  type        = list(string)
  default     = []
}

variable "max_session_duration" {
  description = "Longest session, in seconds (3600 to 43200)."
  type        = number
  default     = 3600
  validation {
    condition     = var.max_session_duration >= 3600 && var.max_session_duration <= 43200
    error_message = "max_session_duration must be between 3600 and 43200 seconds."
  }
}

variable "create_oidc_provider" {
  description = "Create the account's GitHub OIDC provider. Set false when the account already has one for token.actions.githubusercontent.com."
  type        = bool
  default     = true
}
