output "vpc_id" {
  description = "The VPC's ID."
  value       = aws_vpc.this.id
}

output "subnet_ids" {
  description = "The public subnets' IDs, one per availability zone, in the order of azs."
  value       = aws_subnet.public[*].id
}

output "azs" {
  description = "The availability zones the subnets are in."
  value       = local.azs
}
