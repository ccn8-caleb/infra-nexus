variable "name" {
  description = "Name of the VPC, and the prefix of its subnets' and route table's Name tags."
  type        = string
}

variable "cidr_block" {
  description = "The VPC's address range."
  type        = string
  default     = "10.42.0.0/16"
  validation {
    condition     = can(cidrhost(var.cidr_block, 0))
    error_message = "cidr_block must be a CIDR range, such as 10.42.0.0/16."
  }
}

variable "az_count" {
  description = "How many availability zones get a public subnet, taken in order from the region's available zones. EKS needs at least 2."
  type        = number
  default     = 2
  validation {
    condition     = var.az_count >= 1 && floor(var.az_count) == var.az_count
    error_message = "az_count must be a whole number, at least 1."
  }
}

variable "subnet_newbits" {
  description = "Bits added to the VPC's prefix for each subnet: 8 turns a /16 into /24 subnets."
  type        = number
  default     = 8
}

variable "subnet_tags" {
  description = "Extra tags on the subnets only, such as kubernetes.io/role/elb = 1 for EKS load balancers. Tags for every resource belong in the provider's default_tags."
  type        = map(string)
  default     = {}
}
