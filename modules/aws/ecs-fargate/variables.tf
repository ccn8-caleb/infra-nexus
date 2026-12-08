variable "name" {
  description = "Name of the cluster, and the prefix of the execution role, security group and log group (`/<name>/ecs`)."
  type        = string
}

variable "vpc_id" {
  description = "VPC of the tasks' security group."
  type        = string
}

variable "subnet_ids" {
  description = "Subnets the tasks run in."
  type        = list(string)
  validation {
    condition     = length(var.subnet_ids) > 0
    error_message = "subnet_ids needs at least one subnet."
  }
}

variable "assign_public_ip" {
  description = "Give tasks a public IP, so public subnets without a NAT gateway can still pull images. Turn off in private subnets."
  type        = bool
  default     = true
}

variable "family" {
  description = "Task definition family, and the name of its one container. The deploy tool registers new revisions of it."
  type        = string
}

variable "image" {
  description = "Image of the starting task definition, used until the first deploy."
  type        = string
  default     = "public.ecr.aws/nginx/nginx:stable-alpine"
}

variable "container_port" {
  description = "Port the container listens on."
  type        = number
  default     = 80
}

variable "cpu" {
  description = "Task CPU units (256 = 0.25 vCPU). Must be a Fargate combination with memory."
  type        = string
  default     = "256"
}

variable "memory" {
  description = "Task memory in MiB."
  type        = string
  default     = "512"
}

variable "services" {
  description = "Services to run the family in, by name, with their starting task count. For canary deploys, an app and its pre-environment: { app = { desired_count = 1 }, app-pre = { desired_count = 0 } }."
  type        = map(object({ desired_count = number }))
  validation {
    condition     = length(var.services) > 0 && alltrue([for s in values(var.services) : s.desired_count >= 0])
    error_message = "services needs at least one service, and desired counts can't be negative."
  }
}

variable "log_retention_days" {
  description = "Days to keep the tasks' logs."
  type        = number
  default     = 7
}
