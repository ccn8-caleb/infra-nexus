variable "name" {
  description = "Name of the cluster, and the prefix of its IAM roles (`<name>-eks-cluster`, `<name>-eks-node`) and node group (`<name>-nodes`)."
  type        = string
}

variable "subnet_ids" {
  description = "Subnets of the control plane's network interfaces and the nodes. EKS requires subnets in at least two availability zones."
  type        = list(string)
  validation {
    condition     = length(var.subnet_ids) >= 2
    error_message = "EKS needs subnets in at least two availability zones."
  }
}

variable "kubernetes_version" {
  description = "Kubernetes version. Null takes EKS's default for new clusters."
  type        = string
  default     = null
}

variable "endpoint_public_access" {
  description = "Reach the API server from the internet (true) or only from inside the VPC (false)."
  type        = bool
  default     = true
}

variable "admin_principal_arns" {
  description = "IAM users or roles to make cluster admins, besides whoever creates the cluster (who always is)."
  type        = list(string)
  default     = []
}

variable "node_instance_type" {
  description = "Instance type of the nodes."
  type        = string
  default     = "t3.medium"
}

variable "node_ami_type" {
  description = "AMI type of the nodes."
  type        = string
  default     = "AL2023_x86_64_STANDARD"
}

variable "node_count" {
  description = "Size of the node group: desired, min and max nodes."
  type        = object({ desired = number, min = number, max = number })
  default     = { desired = 1, min = 1, max = 1 }
  validation {
    condition     = var.node_count.min >= 0 && var.node_count.min <= var.node_count.desired && var.node_count.desired <= var.node_count.max && var.node_count.max >= 1
    error_message = "node_count needs 0 <= min <= desired <= max, and max of at least 1."
  }
}

variable "pod_identity_agent" {
  description = "Install the EKS Pod Identity agent add-on, so pods can get IAM roles through aws_eks_pod_identity_association."
  type        = bool
  default     = true
}
